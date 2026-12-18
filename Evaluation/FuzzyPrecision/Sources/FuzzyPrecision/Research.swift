import Darwin
import Foundation
import SmartContactsCore

enum ResearchPolicy: String, CaseIterable, Codable {
    case current, capAtOne, uniqueDistanceTwoToken, normalizedSimilarity, optimalStringAlignment, conservativeAmbiguity

    var needsOSA: Bool {
        self == .optimalStringAlignment || self == .conservativeAmbiguity
    }
}

private func isLatinToken(_ text: some StringProtocol) -> Bool {
    text.range(of: #"\A(?:[\p{L}&&\p{sc=Latin}][\p{M}&&\p{scx=Latin}]*)+\z"#,
               options: .regularExpression) != nil
}

// Optimal String Alignment (restricted Damerau-Levenshtein). Three rows
// permit an adjacent transposition while keeping memory linear in token length.
func osaDistance(_ left: [Character], _ right: [Character]) -> Int {
    var beforePrevious = Array(repeating: 0, count: right.count + 1)
    var previous = Array(0...right.count)
    var current = previous
    for (i, character) in left.enumerated() {
        current[0] = i + 1
        for (j, other) in right.enumerated() {
            var value = min(previous[j + 1] + 1, current[j] + 1, previous[j] + (character == other ? 0 : 1))
            if i > 0, j > 0, character == right[j - 1], left[i - 1] == other {
                value = min(value, beforePrevious[j - 1] + 1)
            }
            current[j + 1] = value
        }
        swap(&beforePrevious, &previous)
        swap(&previous, &current)
    }
    return previous[right.count]
}

// Independent full-matrix OSA oracle for evaluation-only self-checks.
// Exhaustive short words cover overlapping swaps and matrix boundary cases.
private func validateOSA() {
    func reference(_ lhs: [Character], _ rhs: [Character]) -> Int {
        var table = Array(repeating: Array(repeating: 0, count: rhs.count + 1), count: lhs.count + 1)
        for i in 0...lhs.count { table[i][0] = i }
        for j in 0...rhs.count { table[0][j] = j }
        for (i, a) in lhs.enumerated() {
            for (j, b) in rhs.enumerated() {
                table[i + 1][j + 1] = min(table[i][j + 1] + 1, table[i + 1][j] + 1,
                                         table[i][j] + (a == b ? 0 : 1))
                if i > 0, j > 0, a == rhs[j - 1], lhs[i - 1] == b {
                    table[i + 1][j + 1] = min(table[i + 1][j + 1], table[i - 1][j - 1] + 1)
                }
            }
        }
        return table[lhs.count][rhs.count]
    }
    let alphabet: [Character] = ["a", "b", "ø"]
    var words: [[Character]] = [[]]
    var level = words
    for _ in 1...4 {
        level = level.flatMap { prefix in alphabet.map { prefix + [$0] } }
        words.append(contentsOf: level)
    }
    for lhs in words {
        for rhs in words {
            precondition(osaDistance(lhs, rhs) == reference(lhs, rhs), "OSA reference mismatch")
        }
    }
    precondition(osaDistance(Array("shamra"), Array("sharma")) == 1)
    precondition(osaDistance(Array("ca"), Array("abc")) == 3) // OSA is restricted.
}

private struct PreparedEntry {
    let contact: ContactRecord
    let normalizedName: String
    let tokens: [(text: String, characters: [Character])]

    init(_ contact: ContactRecord) {
        self.contact = contact
        normalizedName = NameNormalizer.normalize(contact.displayName)
        tokens = normalizedName.split(separator: " ").filter { isLatinToken($0) }.map {
            (String($0), Array($0))
        }
    }
}

struct ResearchSnapshot {
    let index: ContactSearchIndex
    private let entries: [PreparedEntry]

    init(contacts: [ContactRecord], prepareOSA: Bool) {
        index = ContactSearchIndex(contacts: contacts)
        entries = prepareOSA ? contacts.map(PreparedEntry.init) : []
    }

    func search(_ query: String, policy: ResearchPolicy) -> [Hit] {
        if policy.needsOSA {
            return apply(policy, query: query, hits: osaHits(query))
        }
        return apply(policy, query: query, hits: FuzzyMatcher.search(query, in: index).map(Hit.init))
    }

    func allResults(_ query: String, policies: [ResearchPolicy]) -> [ResearchPolicy: [Hit]] {
        let levenshtein = policies.contains { !$0.needsOSA }
            ? FuzzyMatcher.search(query, in: index).map(Hit.init) : []
        let osa = policies.contains(where: \.needsOSA) ? osaHits(query) : []
        return Dictionary(uniqueKeysWithValues: policies.map {
            ($0, apply($0, query: query, hits: $0.needsOSA ? osa : levenshtein))
        })
    }

    private func osaHits(_ query: String) -> [Hit] {
        let normalized = NameNormalizer.normalize(query)
        let characters = Array(normalized)
        guard characters.count >= 5, isLatinToken(normalized) else { return [] }
        let budget = characters.count < 8 ? 1 : 2
        let covered = Set(index.search(query).map(\.contact.id))
        var best: [String: (hit: Hit, name: String)] = [:]

        func precedes(_ left: (hit: Hit, name: String), _ right: (hit: Hit, name: String)) -> Bool {
            let lhs = (left.hit.distance, left.name, left.hit.id, left.hit.token)
            let rhs = (right.hit.distance, right.name, right.hit.id, right.hit.token)
            if lhs != rhs { return lhs < rhs }
            return left.hit.displayName.utf8.lexicographicallyPrecedes(right.hit.displayName.utf8)
        }

        for entry in entries where !covered.contains(entry.contact.id) {
            for token in entry.tokens where abs(token.characters.count - characters.count) <= budget {
                let distance = osaDistance(characters, token.characters)
                guard distance > 0, distance <= budget else { continue }
                let hit = Hit(id: entry.contact.id, displayName: entry.contact.displayName, token: token.text, distance: distance)
                let candidate = (hit: hit, name: entry.normalizedName)
                if let previous = best[hit.id], !precedes(candidate, previous) { continue }
                best[hit.id] = candidate
            }
        }
        return best.values.sorted(by: precedes).map(\.hit)
    }

    private func apply(_ policy: ResearchPolicy, query: String, hits: [Hit]) -> [Hit] {
        switch policy {
        case .current:
            return hits
        case .capAtOne:
            return Policy.capAtOne.apply(to: hits)
        case .uniqueDistanceTwoToken:
            return Policy.uniqueDistanceTwoToken.apply(to: hits)
        case .optimalStringAlignment:
            return hits
        case .normalizedSimilarity, .conservativeAmbiguity:
            let length = NameNormalizer.normalize(query).count
            // Similarity = 1 - distance / max(queryLength, tokenLength).
            // Exact integer comparison avoids floating-point boundary rounding.
            let eligible = hits.filter { 5 * $0.distance <= max(length, $0.token.count) }
            // Stable ordering for exact similarity ties preserves matcher ranking.
            let ranked = eligible.enumerated().sorted {
                let a = $0.element
                let b = $1.element
                let lhs = a.distance * max(length, b.token.count)
                let rhs = b.distance * max(length, a.token.count)
                return lhs == rhs ? $0.offset < $1.offset : lhs < rhs
            }.map(\.element)
            if policy == .conservativeAmbiguity {
                // Abstain on short ambiguous spellings or a two-edit-only
                // cluster; retain distinct IDs sharing the same matched token.
                let distinctTokens = Set(ranked.map(\.token)).count
                if length <= 7, distinctTokens > 1 { return [] }
                if ranked.allSatisfy({ $0.distance == 2 }), distinctTokens > 1 { return [] }
            }
            return ranked
        }
    }
}

private struct ResearchJudgment: Encodable {
    let fixture: Fixture.Query
    let normalizedQuery: String
    let exactPartialIDs: [String]
    let hits: [String: [Hit]]
    let falsePositiveIDs: [String: [String]]
    let falseNegativeIDs: [String: [String]]
}

private struct ResearchMetrics: Encodable {
    let queries: Int
    let answerableQueries: Int
    let noMatchQueries: Int
    let counts: Counts
    let precision: Double?
    let recall: Double?
    let falsePositiveRate: Double?
    let top1Accuracy: Double?
    let precisionAt5: Double?
    let recallAt5: Double?
    let noMatchRejectionRate: Double?
    let averageCandidates: Double?

    init(rows: [ResearchJudgment], policy: ResearchPolicy, contactCount: Int) {
        var counts = Counts()
        var firstHits = 0
        var answerable = 0
        var abstentions = 0
        var precisionAt5 = Average()
        var recallAt5 = Average()
        for row in rows {
            let expected = Set(row.fixture.expectedIDs)
            let hits = row.hits[policy.rawValue]!
            let trueHits = hits.filter { expected.contains($0.id) }.count
            let falseHits = hits.count - trueHits
            counts.add(Counts(tp: trueHits, fp: falseHits, fn: expected.count - trueHits,
                              tn: contactCount - expected.count - falseHits))
            let firstFive = hits.prefix(5).filter { expected.contains($0.id) }.count
            // Standard P@5 uses five slots, even when a matcher returns fewer.
            precisionAt5.add(Double(firstFive) / 5)
            if expected.isEmpty {
                if hits.isEmpty { abstentions += 1 }
            } else {
                answerable += 1
                if let first = hits.first, expected.contains(first.id) { firstHits += 1 }
                recallAt5.add(ratio(firstFive, expected.count))
            }
        }
        queries = rows.count
        answerableQueries = answerable
        noMatchQueries = rows.count - answerable
        self.counts = counts
        precision = counts.precision
        recall = counts.recall
        falsePositiveRate = counts.falsePositiveRate
        top1Accuracy = ratio(firstHits, answerable)
        self.precisionAt5 = precisionAt5.value
        self.recallAt5 = recallAt5.value
        noMatchRejectionRate = ratio(abstentions, rows.count - answerable)
        averageCandidates = ratio(counts.tp + counts.fp, rows.count)
    }
}

private struct ResearchReport: Encodable {
    let contactCount: Int
    let queryCount: Int
    let eligible: [String: ResearchMetrics]
    let gated: [String: ResearchMetrics]
    let unsupportedScript: [String: ResearchMetrics]
    let evaluations: [ResearchJudgment]
}

private func loadFixture(_ path: String) throws -> Fixture {
    try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
}

private func writeJSON(_ value: some Encodable, to path: String) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(value).write(to: URL(fileURLWithPath: path), options: .atomic)
}

func runResearch(arguments: [String]) throws {
    guard arguments.count >= 2 else {
        fatalError("Usage: FuzzyPrecision research <fixture> <report> [policy ...]")
    }
    let fixture = try loadFixture(arguments[0])
    let policies = arguments.count == 2 ? ResearchPolicy.allCases : arguments.dropFirst(2).map {
        guard let policy = ResearchPolicy(rawValue: $0) else { fatalError("Unknown policy: \($0)") }
        return policy
    }
    precondition(Set(policies).count == policies.count)
    let contacts = fixture.contacts.map { ContactRecord(id: $0.id, displayName: $0.displayName) }
    let allIDs = Set(contacts.map(\.id))
    precondition(allIDs.count == contacts.count)
    precondition(Set(fixture.queries.map(\.id)).count == fixture.queries.count)
    if policies.contains(where: \.needsOSA) { validateOSA() }
    let snapshot = ResearchSnapshot(contacts: contacts, prepareOSA: policies.contains(where: \.needsOSA))
    let rows = fixture.queries.map { query in
        let expected = Set(query.expectedIDs)
        let negatives = Set(query.hardNegativeIDs)
        precondition(expected.count == query.expectedIDs.count && negatives.count == query.hardNegativeIDs.count)
        precondition(expected.isSubset(of: allIDs) && negatives.isSubset(of: allIDs))
        precondition(expected.isDisjoint(with: negatives))
        precondition(query.scope == .eligible || expected.isEmpty)
        let normalized = NameNormalizer.normalize(query.query)
        let exactPartial = Set(snapshot.index.search(query.query).map(\.contact.id))
        let results = snapshot.allResults(query.query, policies: policies)
        var hits: [String: [Hit]] = [:]
        var falsePositives: [String: [String]] = [:]
        var falseNegatives: [String: [String]] = [:]
        for policy in policies {
            let matches = results[policy]!
            let identifiers = Set(matches.map(\.id))
            precondition(identifiers.count == matches.count && identifiers.isSubset(of: allIDs))
            precondition(identifiers.isDisjoint(with: exactPartial))
            precondition(query.scope == .eligible || matches.isEmpty)
            for match in matches where !policy.needsOSA {
                precondition(referenceDistance(normalized, match.token) == match.distance)
            }
            hits[policy.rawValue] = matches
            falsePositives[policy.rawValue] = identifiers.subtracting(expected).sorted()
            falseNegatives[policy.rawValue] = expected.subtracting(identifiers).sorted()
        }
        return ResearchJudgment(fixture: query, normalizedQuery: normalized,
                                exactPartialIDs: exactPartial.sorted(), hits: hits,
                                falsePositiveIDs: falsePositives, falseNegativeIDs: falseNegatives)
    }

    func metrics(scope: Scope) -> [String: ResearchMetrics] {
        let selected = rows.filter { $0.fixture.scope == scope }
        return Dictionary(uniqueKeysWithValues: policies.map {
            ($0.rawValue, ResearchMetrics(rows: selected, policy: $0, contactCount: contacts.count))
        })
    }
    let report = ResearchReport(contactCount: contacts.count, queryCount: rows.count,
                                eligible: metrics(scope: .eligible), gated: metrics(scope: .gated),
                                unsupportedScript: metrics(scope: .unsupportedScript), evaluations: rows)
    try writeJSON(report, to: arguments[1])
    print("Research: \(rows.count) queries, \(contacts.count) contacts, \(policies.count) policies")
}

private struct BenchmarkReport: Encodable {
    let policy: ResearchPolicy
    let contacts: Int
    let queries: [String]
    let warmupRounds: Int
    let measuredRounds: Int
    let samples: Int
    let medianMilliseconds: Double
    let p95Milliseconds: Double
    let averageCandidates: Double
    let maximumCandidates: Int
    let preparationMilliseconds: Double
    let peakRSSMiB: Double
    let peakRSSIncreaseMiB: Double
}

private func peakRSS() -> Double {
    var usage = rusage()
    precondition(getrusage(RUSAGE_SELF, &usage) == 0)
    return Double(usage.ru_maxrss) / (1024 * 1024)
}

private func milliseconds(_ duration: Duration) -> Double {
    let components = duration.components
    return Double(components.seconds) * 1000 + Double(components.attoseconds) / 1e15
}

func runBenchmark(arguments: [String]) throws {
    guard arguments.count == 4, let size = Int(arguments[1]), size > 0,
          let policy = ResearchPolicy(rawValue: arguments[2]) else {
        fatalError("Usage: FuzzyPrecision benchmark <development-fixture> <count> <policy> <report>")
    }
    let fixture = try loadFixture(arguments[0])
    let names = fixture.contacts.map { $0.displayName.split(separator: " ") }
    let first = Array(Set(names.compactMap { $0.first.map(String.init) })).sorted()
    let last = Array(Set(names.compactMap { $0.last.map(String.init) })).sorted()
    // Preserve a prefix of all curated entries and fill larger snapshots with
    // deterministic combinations of existing synthetic first and last names.
    var state: UInt64 = 1901
    func random(_ bound: Int) -> Int {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Int((state >> 32) % UInt64(bound))
    }
    let contacts = (0..<size).map { offset -> ContactRecord in
        let name = offset < fixture.contacts.count ? fixture.contacts[offset].displayName
            : "\(first[random(first.count)]) \(last[random(last.count)])"
        return ContactRecord(id: "bench-\(offset)", displayName: name)
    }
    let queries = ["Dharmendra", "Sacheen", "Maneesh", "Pranaq", "Neha", "Florizenne",
                   "Chaterjee", "Chandrakanta", "Prakaso", "Gurprit", "Aishwaryo", "Prakash"]
    let clock = ContinuousClock()
    let before = peakRSS()
    let start = clock.now
    let snapshot = ResearchSnapshot(contacts: contacts, prepareOSA: policy.needsOSA)
    let preparation = milliseconds(start.duration(to: clock.now))
    let warmups = 2
    let repetitions = 5
    var times: [Double] = []
    var counts: [Int] = []
    for round in 0..<(warmups + repetitions) {
        for query in queries {
            let start = clock.now
            let matches = snapshot.search(query, policy: policy)
            let elapsed = milliseconds(start.duration(to: clock.now))
            if round >= warmups {
                times.append(elapsed)
                counts.append(matches.count)
            }
        }
    }
    times.sort()
    let middle = times.count / 2
    let median = (times[middle - 1] + times[middle]) / 2
    let p95 = times[Int(ceil(0.95 * Double(times.count))) - 1]
    let peak = peakRSS()
    let report = BenchmarkReport(policy: policy, contacts: size, queries: queries, warmupRounds: warmups,
                                 measuredRounds: repetitions, samples: times.count, medianMilliseconds: median,
                                 p95Milliseconds: p95, averageCandidates: Double(counts.reduce(0, +)) / Double(counts.count),
                                 maximumCandidates: counts.max()!, preparationMilliseconds: preparation,
                                 peakRSSMiB: peak, peakRSSIncreaseMiB: max(0, peak - before))
    try writeJSON(report, to: arguments[3])
    print("\(policy.rawValue) / \(size): median \(median) ms, p95 \(p95) ms, RSS \(peak) MiB")
}

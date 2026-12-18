import Darwin
import Foundation
import SmartContactsCore

enum ResearchPolicy: String, CaseIterable, Codable {
    case current, capAtOne, uniqueDistanceTwoToken, normalizedSimilarity, optimalStringAlignment, conservativeAmbiguity, preferredPlusAdditional

    var needsOSA: Bool {
        self == .optimalStringAlignment || self == .conservativeAmbiguity || self == .preferredPlusAdditional
    }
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
            let expected = reference(lhs, rhs)
            for budget in 0...4 {
                precondition(OptimalStringAlignment.distance(String(lhs), String(rhs), maximumDistance: budget)
                             == (expected <= budget ? expected : nil), "OSA reference mismatch")
            }
        }
    }
    precondition(OptimalStringAlignment.distance("shamra", "sharma", maximumDistance: 1) == 1)
    precondition(OptimalStringAlignment.distance("ca", "abc", maximumDistance: 3) == 3) // OSA is restricted.
}

struct ResearchSnapshot {
    let index: ContactSearchIndex

    init(contacts: [ContactRecord], prepareFuzzyTokens: Bool) {
        index = ContactSearchIndex(contacts: contacts, prepareFuzzyTokens: prepareFuzzyTokens)
    }

    private func osaResults(_ result: OSACandidateSet, policy: ResearchPolicy) -> [Hit] {
        let candidates: [OSAMatch]
        switch policy {
        case .optimalStringAlignment:
            candidates = result.candidates
        case .conservativeAmbiguity:
            candidates = OSAAmbiguityAssessment.assess(result).preferred
        case .preferredPlusAdditional:
            candidates = OSAAmbiguityAssessment.assess(result).combined
        default:
            preconditionFailure("Levenshtein policy passed to OSA result conversion")
        }
        return candidates.map {
            Hit(id: $0.contact.id, displayName: $0.contact.displayName,
                token: $0.matchedToken, distance: $0.osaEditDistance)
        }
    }

    func search(_ query: String, policy: ResearchPolicy) -> [Hit] {
        if policy.needsOSA {
            return osaResults(OSAMatcher.search(query, in: index), policy: policy)
        }
        return applyLevenshtein(policy, query: query, hits: FuzzyMatcher.search(query, in: index).map(Hit.init))
    }

    func allResults(_ query: String, policies: [ResearchPolicy]) -> [ResearchPolicy: [Hit]] {
        let levenshtein = policies.contains { !$0.needsOSA }
            ? FuzzyMatcher.search(query, in: index).map(Hit.init) : []
        let osa = policies.contains(where: \.needsOSA) ? OSAMatcher.search(query, in: index) : nil
        return Dictionary(uniqueKeysWithValues: policies.map { policy in
            if policy.needsOSA, let osa {
                return (policy, osaResults(osa, policy: policy))
            }
            return (policy, applyLevenshtein(policy, query: query, hits: levenshtein))
        })
    }

    private func applyLevenshtein(_ policy: ResearchPolicy, query: String, hits: [Hit]) -> [Hit] {
        switch policy {
        case .current:
            return hits
        case .capAtOne:
            return Policy.capAtOne.apply(to: hits)
        case .uniqueDistanceTwoToken:
            return Policy.uniqueDistanceTwoToken.apply(to: hits)
        case .normalizedSimilarity:
            let length = NameNormalizer.normalize(query).count
            let eligible = hits.filter { 5 * $0.distance <= max(length, $0.token.count) }
            return eligible.enumerated().sorted {
                let a = $0.element
                let b = $1.element
                let lhs = a.distance * max(length, b.token.count)
                let rhs = b.distance * max(length, a.token.count)
                return lhs == rhs ? $0.offset < $1.offset : lhs < rhs
            }.map(\.element)
        case .optimalStringAlignment, .conservativeAmbiguity, .preferredPlusAdditional:
            preconditionFailure("OSA policy passed to Levenshtein result conversion")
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

struct ResearchMetrics: Encodable {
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

    fileprivate init(rows: [ResearchJudgment], policy: ResearchPolicy, contactCount: Int) {
        self.init(rankings: rows.map {
            (expected: Set($0.fixture.expectedIDs), returned: $0.hits[policy.rawValue]!.map(\.id))
        }, contactCount: contactCount)
    }

    init(rankings: [(expected: Set<String>, returned: [String])], contactCount: Int) {
        var counts = Counts()
        var firstHits = 0
        var answerable = 0
        var abstentions = 0
        var precisionAt5 = Average()
        var recallAt5 = Average()
        for row in rankings {
            let expected = row.expected
            let hits = row.returned
            let trueHits = hits.filter { expected.contains($0) }.count
            let falseHits = hits.count - trueHits
            counts.add(Counts(tp: trueHits, fp: falseHits, fn: expected.count - trueHits,
                              tn: contactCount - expected.count - falseHits))
            let firstFive = hits.prefix(5).filter { expected.contains($0) }.count
            // Standard P@5 uses five slots, even when a matcher returns fewer.
            precisionAt5.add(Double(firstFive) / 5)
            if expected.isEmpty {
                if hits.isEmpty { abstentions += 1 }
            } else {
                answerable += 1
                if let first = hits.first, expected.contains(first) { firstHits += 1 }
                recallAt5.add(ratio(firstFive, expected.count))
            }
        }
        queries = rankings.count
        answerableQueries = answerable
        noMatchQueries = rankings.count - answerable
        self.counts = counts
        precision = counts.precision
        recall = counts.recall
        falsePositiveRate = counts.falsePositiveRate
        top1Accuracy = ratio(firstHits, answerable)
        self.precisionAt5 = precisionAt5.value
        self.recallAt5 = recallAt5.value
        noMatchRejectionRate = ratio(abstentions, rankings.count - answerable)
        averageCandidates = ratio(counts.tp + counts.fp, rankings.count)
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

func loadFixture(_ path: String) throws -> Fixture {
    try JSONDecoder().decode(Fixture.self, from: Data(contentsOf: URL(fileURLWithPath: path)))
}

func writeJSON(_ value: some Encodable, to path: String) throws {
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(value).write(to: URL(fileURLWithPath: path), options: .atomic)
}

func runResearch(arguments: [String]) throws {
    guard arguments.count >= 2 else {
        fatalError("Usage: FuzzyPrecision research <fixture> <report> [policy ...]")
    }
    let fixture = try loadFixture(arguments[0])
    let policies = arguments.count == 2 ? ResearchPolicy.allCases.filter { $0 != .preferredPlusAdditional } : arguments.dropFirst(2).map {
        guard let policy = ResearchPolicy(rawValue: $0) else { fatalError("Unknown policy: \($0)") }
        return policy
    }
    precondition(Set(policies).count == policies.count)
    let contacts = fixture.contacts.map { ContactRecord(id: $0.id, displayName: $0.displayName) }
    let allIDs = Set(contacts.map(\.id))
    precondition(allIDs.count == contacts.count)
    precondition(Set(fixture.queries.map(\.id)).count == fixture.queries.count)
    if policies.contains(where: \.needsOSA) {
        validateOSA()
    }
    let snapshot = ResearchSnapshot(contacts: contacts, prepareFuzzyTokens: policies.contains(where: \.needsOSA))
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
        if let osa = results[.optimalStringAlignment], let preferred = results[.conservativeAmbiguity],
           let combined = results[.preferredPlusAdditional] {
            precondition(Set(osa.map(\.id)) == Set(combined.map(\.id)), "Combined candidate identities differ from raw OSA")
            precondition(Array(combined.prefix(preferred.count)).map(\.id) == preferred.map(\.id),
                         "Preferred candidates must be first in the combined results")
        }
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
    let preparationStrategy: String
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

func peakRSS() -> Double {
    var usage = rusage()
    precondition(getrusage(RUSAGE_SELF, &usage) == 0)
    return Double(usage.ru_maxrss) / (1024 * 1024)
}

func milliseconds(_ duration: Duration) -> Double {
    let components = duration.components
    return Double(components.seconds) * 1000 + Double(components.attoseconds) / 1e15
}

func syntheticBenchmarkContacts(_ fixture: Fixture, size: Int) -> [ContactRecord] {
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
    return (0..<size).map { offset -> ContactRecord in
        let name = offset < fixture.contacts.count ? fixture.contacts[offset].displayName
            : "\(first[random(first.count)]) \(last[random(last.count)])"
        return ContactRecord(id: "bench-\(offset)", displayName: name)
    }
}

func runBenchmark(arguments: [String]) throws {
    guard (4...5).contains(arguments.count), let size = Int(arguments[1]), size > 0,
          let policy = ResearchPolicy(rawValue: arguments[2]) else {
        fatalError("Usage: FuzzyPrecision benchmark <development-fixture> <count> <policy> <report> [plain|prepared]")
    }
    let preparationStrategy = arguments.count == 5 ? arguments[4] : (policy.needsOSA ? "prepared" : "plain")
    precondition(["plain", "prepared"].contains(preparationStrategy))
    let fixture = try loadFixture(arguments[0])
    let contacts = syntheticBenchmarkContacts(fixture, size: size)
    let queries = ["Dharmendra", "Sacheen", "Maneesh", "Pranaq", "Neha", "Florizenne",
                   "Chaterjee", "Chandrakanta", "Prakaso", "Gurprit", "Aishwaryo", "Prakash"]
    let clock = ContinuousClock()
    let before = peakRSS()
    let start = clock.now
    let snapshot = ResearchSnapshot(contacts: contacts, prepareFuzzyTokens: preparationStrategy == "prepared")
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
    let report = BenchmarkReport(policy: policy, preparationStrategy: preparationStrategy, contacts: size, queries: queries, warmupRounds: warmups,
                                 measuredRounds: repetitions, samples: times.count, medianMilliseconds: median,
                                 p95Milliseconds: p95, averageCandidates: Double(counts.reduce(0, +)) / Double(counts.count),
                                 maximumCandidates: counts.max()!, preparationMilliseconds: preparation,
                                 peakRSSMiB: peak, peakRSSIncreaseMiB: max(0, peak - before))
    try writeJSON(report, to: arguments[3])
    print("\(policy.rawValue) / \(preparationStrategy) / \(size): median \(median) ms, p95 \(p95) ms, RSS \(peak) MiB")
}

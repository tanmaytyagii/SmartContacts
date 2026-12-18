import Foundation
import SmartContactsCore

private struct ScriptFixture: Decodable {
    struct Query: Codable {
        let id: String
        let query: String
        let scope: Scope
        let direction: String
        let kind: String
        let expectedIDs: [String]
        let crossExpectedIDs: [String]
        let hardNegativeIDs: [String]
        let intent: String
    }
    let contacts: [Fixture.Contact]
    let queries: [Query]
}

private enum ScriptPolicy: String, CaseIterable, Codable {
    case exact, existing, native, proposed, combined
}

private struct ScriptEdit: Encodable, Equatable {
    let token: String
    let distance: Int
}

private struct ScriptKey: Encodable, Equatable {
    let token: String
    let key: String
}

private struct ScriptTokenEvidence: Encodable, Equatable {
    let queryToken: String
    let contactToken: String
    let queryScript: String
    let contactScript: String
    let latinKey: String
    let adjustments: [String]

    init(_ evidence: TransliterationEvidence) {
        self.init(queryToken: evidence.queryToken, contactToken: evidence.contactToken,
                  queryScript: evidence.queryScript.rawValue, contactScript: evidence.contactScript.rawValue,
                  latinKey: evidence.latinKey, adjustments: evidence.adjustments.map(\.rawValue))
    }

    init(queryToken: String, contactToken: String, queryScript: String, contactScript: String,
         latinKey: String, adjustments: [String]) {
        self.queryToken = queryToken
        self.contactToken = contactToken
        self.queryScript = queryScript
        self.contactScript = contactScript
        self.latinKey = latinKey
        self.adjustments = adjustments
    }
}

private struct ScriptCrossEvidence: Encodable, Equatable {
    let matchedTokens: [String]
    let evidence: [ScriptTokenEvidence]
}

private struct ScriptHit: Encodable, Equatable {
    let id: String
    let displayName: String
    var exact: Int?
    var osa: ScriptEdit?
    var phonetic: ScriptKey?
    var native: ScriptCrossEvidence?
    var transliteration: ScriptCrossEvidence?
}

// Stable stage-by-stage union for evaluation only. Retains every evidence field.
private func union(_ stages: [[ScriptHit]]) -> [ScriptHit] {
    var results: [ScriptHit] = []
    var positions: [String: Int] = [:]
    for stage in stages {
        for hit in stage {
            if let i = positions[hit.id] {
                if let evidence = hit.exact { results[i].exact = evidence }
                if let evidence = hit.osa { results[i].osa = evidence }
                if let evidence = hit.phonetic { results[i].phonetic = evidence }
                if let evidence = hit.native { results[i].native = evidence }
                if let evidence = hit.transliteration { results[i].transliteration = evidence }
            } else {
                positions[hit.id] = results.count
                results.append(hit)
            }
        }
    }
    return results
}

private func exactHits(_ query: String, index: ContactSearchIndex) -> [ScriptHit] {
    index.search(query).map {
        ScriptHit(id: $0.contact.id, displayName: $0.contact.displayName, exact: $0.matchType.rawValue)
    }
}

private func existingHits(_ query: String, index: ContactSearchIndex) -> [ScriptHit] {
    let osa = OSAMatcher.search(query, in: index).candidates.map {
        ScriptHit(id: $0.contact.id, displayName: $0.contact.displayName,
                  osa: ScriptEdit(token: $0.matchedToken, distance: $0.osaEditDistance))
    }
    let phonetic = PhoneticMatcher.search(query, in: index).map {
        ScriptHit(id: $0.contact.id, displayName: $0.contact.displayName,
                  phonetic: ScriptKey(token: $0.matchedToken, key: $0.phoneticKey))
    }
    return union([osa, phonetic])
}

private func proposedHits(_ query: String, index: ContactSearchIndex) -> [ScriptHit] {
    TransliterationMatcher.search(query, in: index).map {
        ScriptHit(id: $0.contact.id, displayName: $0.contact.displayName,
                  transliteration: ScriptCrossEvidence(matchedTokens: $0.matchedTokens,
                                                       evidence: $0.evidence.map(ScriptTokenEvidence.init)))
    }
}

// Evaluation-only native baseline and optional cache prototype.
private enum TokenAlgorithm {
    case native, proposed
}

private struct EvaluationToken {
    let normalized: String
    let script: TransliterationScript
    let literalKey: String
    let keys: [String: [String]]

    static func make(_ token: String, algorithm: TokenAlgorithm) -> Self? {
        if algorithm == .proposed {
            guard let result = TransliterationEngine.keys(for: token) else { return nil }
            return Self(normalized: result.normalizedToken, script: result.script, literalKey: result.literalKey,
                keys: Dictionary(uniqueKeysWithValues: result.keys.map { ($0.value, $0.adjustments.map(\.rawValue)) }))
        }
        // All evaluation token callers supply an already normalized token.
        let normalized = token
        guard !normalized.isEmpty else { return nil }
        if isLatin(normalized) {
            return Self(normalized: normalized, script: .latin, literalKey: normalized, keys: [normalized: []])
        }
        guard normalized.unicodeScalars.allSatisfy({
            (0x0900...0x097F).contains($0.value) || $0.value == 0x200C || $0.value == 0x200D
        }), let transformed = normalized.applyingTransform(StringTransform("Devanagari-Latin"), reverse: false) else { return nil }
        let key = NameNormalizer.normalize(transformed)
        guard isLatin(key) else { return nil }
        return Self(normalized: normalized, script: .devanagari, literalKey: key, keys: [key: []])
    }

    private static func isLatin(_ value: String) -> Bool {
        value.range(of: #"\A(?:[\p{L}&&\p{sc=Latin}][\p{M}&&\p{scx=Latin}]*)+\z"#,
                    options: .regularExpression) != nil
    }
}

private struct CrossLookup {
    private struct Entry {
        let contact: ContactRecord
        let normalizedName: String
        let tokens: [String]
        let prepared: [EvaluationToken?]?
    }

    private struct Ranked {
        let contact: ContactRecord
        let name: String
        let start: Int
        let cross: ScriptCrossEvidence
        var order: (Int, String, String, Int) {
            (cross.evidence.reduce(0) { $0 + $1.adjustments.count }, name, contact.id, start)
        }

        func precedes(_ other: Self) -> Bool {
            if order != other.order { return order < other.order }
            return contact.displayName.utf8.lexicographicallyPrecedes(other.contact.displayName.utf8)
        }
    }

    private let entries: [Entry]
    private let algorithm: TokenAlgorithm

    init(contacts: [ContactRecord], algorithm: TokenAlgorithm, cache: Bool) {
        self.algorithm = algorithm
        entries = contacts.map {
            let name = NameNormalizer.normalize($0.displayName)
            let tokens = name.split(separator: " ").map(String.init)
            return Entry(contact: $0, normalizedName: name, tokens: tokens,
                         prepared: cache ? tokens.map { EvaluationToken.make($0, algorithm: algorithm) } : nil)
        }
    }

    func search(_ query: String, index: ContactSearchIndex) -> [ScriptHit] {
        let words = NameNormalizer.normalize(query).split(separator: " ").map(String.init)
        let queryTokens = words.compactMap { EvaluationToken.make($0, algorithm: algorithm) }
        guard !words.isEmpty, queryTokens.count == words.count else { return [] }
        let covered = Set(index.search(query).map(\.contact.id))
        let ranked = entries.compactMap { entry -> Ranked? in
            guard !covered.contains(entry.contact.id), entry.tokens.count >= words.count else { return nil }
            let tokens = entry.prepared ?? entry.tokens.map { EvaluationToken.make($0, algorithm: algorithm) }
            var best: Ranked?
            for start in 0...(tokens.count - words.count) {
                var evidence: [ScriptTokenEvidence] = []
                var valid = true
                for (offset, q) in queryTokens.enumerated() {
                    guard let c = tokens[start+offset] else { valid = false; break }
                    if q.script == c.script {
                        if q.normalized != c.normalized { valid = false; break }
                        continue
                    }
                    let dev = q.script == .devanagari ? q : c
                    let latin = q.script == .latin ? q : c
                    guard let adjustments = dev.keys[latin.literalKey] else { valid = false; break }
                    evidence.append(ScriptTokenEvidence(queryToken: q.normalized, contactToken: c.normalized,
                        queryScript: q.script.rawValue, contactScript: c.script.rawValue,
                        latinKey: latin.literalKey, adjustments: adjustments))
                }
                guard valid, !evidence.isEmpty else { continue }
                let cross = ScriptCrossEvidence(matchedTokens: Array(entry.tokens[start..<(start+words.count)]), evidence: evidence)
                let candidate = Ranked(contact: entry.contact, name: entry.normalizedName, start: start, cross: cross)
                if let previous = best, !candidate.precedes(previous) { continue }
                best = candidate
            }
            return best
        }.sorted { $0.precedes($1) }
        var seen = Set<String>()
        return ranked.compactMap { hit in
            guard seen.insert(hit.contact.id).inserted else { return nil }
            return ScriptHit(id: hit.contact.id, displayName: hit.contact.displayName,
                             native: algorithm == .native ? hit.cross : nil,
                             transliteration: algorithm == .proposed ? hit.cross : nil)
        }
    }
}

private struct CrossCollisions: Encodable {
    let latinDistinctTokens: Int
    let devanagariDistinctTokens: Int
    let totalCrossPairs: Int
    let sharedKeyPairs: Int
    let sharedKeyPairRate: Double?
    let ambiguousLatinTokens: [String: [String]]
    let ambiguousDevanagariTokens: [String: [String]]

    init(tokens: Set<String>, algorithm: TokenAlgorithm) {
        let eligible = tokens.sorted().compactMap { EvaluationToken.make($0, algorithm: algorithm) }
        let latin = eligible.filter { $0.script == .latin }
        let dev = eligible.filter { $0.script == .devanagari }
        var devByKey: [String: Set<String>] = [:]
        for token in dev {
            for key in token.keys.keys { devByKey[key, default: []].insert(token.normalized) }
        }
        var latinMatches: [String: Set<String>] = [:]
        var devMatches: [String: Set<String>] = [:]
        for token in latin {
            for other in devByKey[token.literalKey] ?? [] {
                latinMatches[token.normalized, default: []].insert(other)
                devMatches[other, default: []].insert(token.normalized)
            }
        }
        latinDistinctTokens = latin.count
        devanagariDistinctTokens = dev.count
        totalCrossPairs = latin.count * dev.count
        sharedKeyPairs = latinMatches.values.reduce(0) { $0 + $1.count }
        sharedKeyPairRate = ratio(sharedKeyPairs, totalCrossPairs)
        ambiguousLatinTokens = latinMatches.filter { $0.value.count > 1 }.mapValues { $0.sorted() }
        ambiguousDevanagariTokens = devMatches.filter { $0.value.count > 1 }.mapValues { $0.sorted() }
    }
}

private struct ScriptJudgment: Encodable {
    let fixture: ScriptFixture.Query
    let hits: [String: [ScriptHit]]
    let falsePositiveIDs: [String: [String]]
    let falseNegativeIDs: [String: [String]]
    let additionalRelevantIDs: [String]
    let additionalFalsePositiveIDs: [String]
}

private struct DirectionReport: Encodable {
    let fullIntent: [String: ResearchMetrics]
    let crossIntent: [String: ResearchMetrics]
    let additionalRelevant: Int
    let additionalFalsePositive: Int
}

private struct ScriptReport: Encodable {
    let contactCount: Int
    let queryCount: Int
    let directions: [String: DirectionReport]
    let collisions: [String: CrossCollisions]
    let evaluations: [ScriptJudgment]
}

func runTransliterationResearch(arguments: [String]) throws {
    guard arguments.count == 2 else { fatalError("Usage: FuzzyPrecision transliteration <fixture> <report>") }
    let fixture = try JSONDecoder().decode(ScriptFixture.self,
        from: Data(contentsOf: URL(fileURLWithPath: arguments[0])))
    let contacts = fixture.contacts.map { ContactRecord(id: $0.id, displayName: $0.displayName) }
    let allIDs = Set(contacts.map(\.id))
    precondition(allIDs.count == contacts.count && Set(fixture.queries.map(\.id)).count == fixture.queries.count)
    let index = ContactSearchIndex(contacts: contacts)
    let native = CrossLookup(contacts: contacts, algorithm: .native, cache: true)
    let cached = CrossLookup(contacts: contacts, algorithm: .proposed, cache: true)
    let rows = fixture.queries.map { query in
        let expected = Set(query.expectedIDs)
        let cross = Set(query.crossExpectedIDs)
        let negative = Set(query.hardNegativeIDs)
        precondition(expected.count == query.expectedIDs.count && cross.count == query.crossExpectedIDs.count)
        precondition(expected.isSubset(of: allIDs) && cross.isSubset(of: expected) && negative.isSubset(of: allIDs))
        precondition(expected.isDisjoint(with: negative))
        let a = exactHits(query.query, index: index)
        let b = existingHits(query.query, index: index)
        let c = native.search(query.query, index: index)
        let d = proposedHits(query.query, index: index)
        let reference = cached.search(query.query, index: index)
        precondition(reference == d, "Prepared cross-script prototype differs for \(query.id)")
        let e = union([a, b, d])
        let previous = Set(a.map(\.id)).union(b.map(\.id))
        let direct = Set(a.map(\.id))
        precondition(direct.isDisjoint(with: cross), "Cross-intended label already covered by direct stage: \(query.id)")
        precondition(Set(c.map(\.id)).isDisjoint(with: direct) && Set(d.map(\.id)).isDisjoint(with: direct))
        let extra = Set(e.map(\.id)).subtracting(previous)
        precondition(Set(e.map(\.id)) == previous.union(d.map(\.id)))
        let policies: [ScriptPolicy: [ScriptHit]] = [.exact: a, .existing: b, .native: c, .proposed: d, .combined: e]
        var hits: [String: [ScriptHit]] = [:]
        var fp: [String: [String]] = [:]
        var fn: [String: [String]] = [:]
        for policy in ScriptPolicy.allCases {
            let values = policies[policy]!
            let ids = Set(values.map(\.id))
            precondition(ids.count == values.count && ids.isSubset(of: allIDs))
            if query.scope != .eligible, policy == .native || policy == .proposed {
                precondition(ids.isEmpty)
            }
            hits[policy.rawValue] = values
            fp[policy.rawValue] = ids.subtracting(expected).sorted()
            fn[policy.rawValue] = expected.subtracting(ids).sorted()
        }
        return ScriptJudgment(fixture: query, hits: hits, falsePositiveIDs: fp, falseNegativeIDs: fn,
                              additionalRelevantIDs: extra.intersection(expected).sorted(),
                              additionalFalsePositiveIDs: extra.subtracting(expected).sorted())
    }
    func directionReport(_ selected: [ScriptJudgment]) -> DirectionReport {
        func metrics(cross: Bool) -> [String: ResearchMetrics] {
            Dictionary(uniqueKeysWithValues: ScriptPolicy.allCases.map { policy in
                let rankings = selected.map {
                    (expected: Set(cross ? $0.fixture.crossExpectedIDs : $0.fixture.expectedIDs),
                     returned: $0.hits[policy.rawValue]!.map(\.id))
                }
                return (policy.rawValue, ResearchMetrics(rankings: rankings, contactCount: contacts.count))
            })
        }
        return DirectionReport(fullIntent: metrics(cross: false), crossIntent: metrics(cross: true),
            additionalRelevant: selected.reduce(0) { $0 + $1.additionalRelevantIDs.count },
            additionalFalsePositive: selected.reduce(0) { $0 + $1.additionalFalsePositiveIDs.count })
    }
    var directions = Dictionary(grouping: rows, by: { $0.fixture.direction }).mapValues(directionReport)
    directions["allEligible"] = directionReport(rows.filter { $0.fixture.scope == .eligible })
    let tokens = Set(contacts.flatMap { NameNormalizer.normalize($0.displayName).split(separator: " ").map(String.init) })
    let report = ScriptReport(contactCount: contacts.count, queryCount: rows.count, directions: directions,
        collisions: ["native": CrossCollisions(tokens: tokens, algorithm: .native),
                     "proposed": CrossCollisions(tokens: tokens, algorithm: .proposed)], evaluations: rows)
    try writeJSON(report, to: arguments[1])
    print("Transliteration research: \(rows.count) queries over \(contacts.count) contacts.")
}

private enum ScriptBenchmarkMode: String, Codable {
    case exact, existing, native, proposed, cached, combined, nativeEncoding, proposedEncoding
}

private struct ScriptBenchmarkReport: Encodable {
    let mode: ScriptBenchmarkMode
    let contacts: Int
    let queries: [String]
    let warmupRounds: Int
    let measuredRounds: Int
    let samples: Int
    let medianMilliseconds: Double
    let p95Milliseconds: Double
    let averageCandidates: Double?
    let maximumCandidates: Int?
    let preparationMilliseconds: Double
    let peakRSSMiB: Double
    let peakRSSIncreaseMiB: Double
    let encodingTokens: Int?
    let medianMicrosecondsPerToken: Double?
    let encodedTokens: Int?
}

func runTransliterationBenchmark(arguments: [String]) throws {
    guard arguments.count == 4, let size = Int(arguments[1]), size > 0,
          let mode = ScriptBenchmarkMode(rawValue: arguments[2]) else {
        fatalError("Usage: FuzzyPrecision transliterationBenchmark <development-fixture> <count> <mode> <report>")
    }
    let fixture = try loadFixture(arguments[0])
    let contacts = syntheticBenchmarkContacts(fixture, size: size)
    let queries = ["Dharmendra", "राहुल", "Amit", "पूजा", "Shivam", "कृष्ण", "Kumar",
                   "क़मर", "Rahul Sharma", "शिवम कुमार", "Ram", "अर्चनो"]
    let encoding = mode == .nativeEncoding || mode == .proposedEncoding
    let before = peakRSS()
    let clock = ContinuousClock()
    let start = clock.now
    let index = ContactSearchIndex(contacts: contacts)
    let lookup: CrossLookup?
    switch mode {
    case .native: lookup = CrossLookup(contacts: contacts, algorithm: .native, cache: false)
    case .cached: lookup = CrossLookup(contacts: contacts, algorithm: .proposed, cache: true)
    default: lookup = nil
    }
    let tokens = encoding ? contacts.flatMap {
        NameNormalizer.normalize($0.displayName).split(separator: " ").map(String.init)
    } : []
    let preparation = milliseconds(start.duration(to: clock.now))
    let warmups = 2
    let repetitions = 5
    var times: [Double] = []
    var counts: [Int] = []
    for round in 0..<(warmups+repetitions) {
        if encoding {
            let start = clock.now
            let algorithm: TokenAlgorithm = mode == .nativeEncoding ? .native : .proposed
            let count = autoreleasepool {
                tokens.compactMap { EvaluationToken.make($0, algorithm: algorithm) }.count
            }
            let elapsed = milliseconds(start.duration(to: clock.now))
            if round >= warmups { times.append(elapsed); counts.append(count) }
            continue
        }
        for query in queries {
            let start = clock.now
            // Drain Foundation's transient autoreleased objects per query,
            // including the drain in latency for every benchmark mode.
            let count = autoreleasepool {
                let hits: [ScriptHit]
                switch mode {
                case .exact: hits = exactHits(query, index: index)
                case .existing: hits = existingHits(query, index: index)
                case .native, .cached: hits = lookup!.search(query, index: index)
                case .proposed: hits = proposedHits(query, index: index)
                case .combined: hits = union([exactHits(query, index: index), existingHits(query, index: index), proposedHits(query, index: index)])
                case .nativeEncoding, .proposedEncoding: preconditionFailure("Corpus encoding measured separately")
                }
                return hits.count
            }
            let elapsed = milliseconds(start.duration(to: clock.now))
            if round >= warmups { times.append(elapsed); counts.append(count) }
        }
    }
    let peak = peakRSS()
    // Validate cache equivalence after timing and the peak memory sample.
    if mode == .cached {
        for query in queries {
            precondition(lookup!.search(query, index: index) == proposedHits(query, index: index))
        }
    }
    times.sort()
    let median = (times[(times.count-1)/2] + times[times.count/2]) / 2
    let p95 = times[Int(ceil(0.95 * Double(times.count))) - 1]
    let report = ScriptBenchmarkReport(mode: mode, contacts: size, queries: encoding ? [] : queries,
        warmupRounds: warmups, measuredRounds: repetitions, samples: times.count,
        medianMilliseconds: median, p95Milliseconds: p95,
        averageCandidates: encoding ? nil : ratio(counts.reduce(0, +), counts.count),
        maximumCandidates: encoding ? nil : counts.max(), preparationMilliseconds: preparation,
        peakRSSMiB: peak, peakRSSIncreaseMiB: max(0, peak-before),
        encodingTokens: encoding ? tokens.count : nil,
        medianMicrosecondsPerToken: encoding ? median*1000/Double(tokens.count) : nil,
        encodedTokens: encoding ? counts.first : nil)
    try writeJSON(report, to: arguments[3])
    print("\(mode.rawValue) / \(size): median \(median) ms, p95 \(p95) ms, RSS \(peak) MiB")
}

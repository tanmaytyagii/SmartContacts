import Foundation
import SmartContactsCore

// Traditional American Soundex, evaluation-only. ASCII eligibility is
// intentional; the fixture's eligible tokens are ASCII.
private enum Soundex {
    static func encode(_ token: String) -> String? {
        let normalized = NameNormalizer.normalize(token)
        let letters = Array(normalized.utf8)
        guard letters.count >= 4, letters.allSatisfy({ (97...122).contains($0) }) else { return nil }
        func code(_ letter: UInt8) -> UInt8 {
            switch letter {
            case 98, 102, 112, 118: return 49 // b f p v
            case 99, 103, 106, 107, 113, 115, 120, 122: return 50 // c g j k q s x z
            case 100, 116: return 51
            case 108: return 52
            case 109, 110: return 53
            case 114: return 54
            default: return 0
            }
        }
        var output = [letters[0] - 32]
        var previous = code(letters[0])
        for letter in letters.dropFirst() {
            if letter == 104 || letter == 119 { continue } // h and w do not reset
            let current = code(letter)
            if current != 0, current != previous {
                output.append(current)
                if output.count == 4 { break }
            }
            previous = current
        }
        while output.count < 4 { output.append(48) }
        return String(decoding: output, as: UTF8.self)
    }
}

enum PhoneticPolicy: String, CaseIterable, Codable {
    case levenshtein, osa, soundex, phonetic, combined
}

private struct EditEvidence: Encodable {
    let token: String
    let distance: Int
}

private struct KeyEvidence: Encodable {
    let token: String
    let key: String
}

private struct PhoneticHit: Encodable {
    let id: String
    let displayName: String
    var levenshtein: EditEvidence?
    var osa: EditEvidence?
    var soundex: KeyEvidence?
    var phonetic: KeyEvidence?
}

// Cached token-key prototype, isolated from the production index and matcher.
// The lookup uses the public encoder and exact/partial API, with the same
// ordering and ID suppression as the production phonetic matcher.
private struct KeyLookup {
    struct Candidate {
        let contact: ContactRecord
        let normalizedName: String
        let token: String
        let key: String

        func precedes(_ other: Self) -> Bool {
            let order = (normalizedName, contact.id, token)
            let rhs = (other.normalizedName, other.contact.id, other.token)
            if order != rhs { return order < rhs }
            return contact.displayName.utf8.lexicographicallyPrecedes(other.contact.displayName.utf8)
        }
    }

    let buckets: [String: [Candidate]]

    init(contacts: [ContactRecord], encode: (String) -> String?) {
        var buckets: [String: [Candidate]] = [:]
        for contact in contacts {
            let name = NameNormalizer.normalize(contact.displayName)
            for token in name.split(separator: " ").map(String.init) {
                guard let key = encode(token) else { continue }
                buckets[key, default: []].append(Candidate(contact: contact, normalizedName: name, token: token, key: key))
            }
        }
        self.buckets = buckets.mapValues { $0.sorted { $0.precedes($1) } }
    }

    func search(_ query: String, index: ContactSearchIndex, encode: (String) -> String?) -> [Candidate] {
        guard let key = encode(query), let candidates = buckets[key] else { return [] }
        let covered = Set(index.search(query).map(\.contact.id))
        var seen = Set<String>()
        return candidates.filter { !covered.contains($0.contact.id) && seen.insert($0.contact.id).inserted }
    }
}

private func levenshteinHits(_ query: String, index: ContactSearchIndex) -> [PhoneticHit] {
    FuzzyMatcher.search(query, in: index).map {
        PhoneticHit(id: $0.contact.id, displayName: $0.contact.displayName,
                    levenshtein: EditEvidence(token: $0.matchedToken, distance: $0.editDistance))
    }
}

private func osaHits(_ query: String, index: ContactSearchIndex) -> [PhoneticHit] {
    OSAMatcher.search(query, in: index).candidates.map {
        PhoneticHit(id: $0.contact.id, displayName: $0.contact.displayName,
                    osa: EditEvidence(token: $0.matchedToken, distance: $0.osaEditDistance))
    }
}

private func phoneticHits(_ query: String, index: ContactSearchIndex) -> [PhoneticHit] {
    PhoneticMatcher.search(query, in: index).map {
        PhoneticHit(id: $0.contact.id, displayName: $0.contact.displayName,
                    phonetic: KeyEvidence(token: $0.matchedToken, key: $0.phoneticKey))
    }
}

private func cachedHits(_ query: String, index: ContactSearchIndex, lookup: KeyLookup) -> [PhoneticHit] {
    lookup.search(query, index: index, encode: PhoneticEncoder.encode).map {
        PhoneticHit(id: $0.contact.id, displayName: $0.contact.displayName,
                    phonetic: KeyEvidence(token: $0.token, key: $0.key))
    }
}

private func soundexHits(_ query: String, index: ContactSearchIndex, lookup: KeyLookup) -> [PhoneticHit] {
    lookup.search(query, index: index, encode: Soundex.encode).map {
        PhoneticHit(id: $0.contact.id, displayName: $0.contact.displayName,
                    soundex: KeyEvidence(token: $0.token, key: $0.key))
    }
}

// Offline evaluation only. Stable union in OSA order, followed by unseen
// phonetic IDs. Overlapping IDs retain both sources of matching evidence.
private func combinedHits(osa: [PhoneticHit], phonetic: [PhoneticHit]) -> [PhoneticHit] {
    var result = osa
    var positions = Dictionary(uniqueKeysWithValues: osa.enumerated().map { ($0.element.id, $0.offset) })
    for hit in phonetic {
        if let position = positions[hit.id] {
            result[position].phonetic = hit.phonetic
        } else {
            positions[hit.id] = result.count
            result.append(hit)
        }
    }
    return result
}

private struct CollisionStats: Encodable {
    let distinctTokens: Int
    let encodedDistinctTokens: Int
    let distinctKeys: Int
    let collidingPairs: Int
    let collisionPairRate: Double?
    let tokensInCollisionBuckets: Int
    let collisionBucketTokenRate: Double?
    let collisionBuckets: [String: [String]]

    init(tokens: Set<String>, encode: (String) -> String?) {
        var groups: [String: [String]] = [:]
        for token in tokens.sorted() {
            if let key = encode(token) { groups[key, default: []].append(token) }
        }
        distinctTokens = tokens.count
        encodedDistinctTokens = groups.values.reduce(0) { $0 + $1.count }
        distinctKeys = groups.count
        collisionBuckets = groups.filter { $0.value.count > 1 }
        collidingPairs = collisionBuckets.values.reduce(0) { $0 + $1.count * ($1.count - 1) / 2 }
        tokensInCollisionBuckets = collisionBuckets.values.reduce(0) { $0 + $1.count }
        collisionPairRate = ratio(collidingPairs, encodedDistinctTokens * (encodedDistinctTokens - 1) / 2)
        collisionBucketTokenRate = ratio(tokensInCollisionBuckets, encodedDistinctTokens)
    }
}

private struct PhoneticJudgment: Encodable {
    let fixture: Fixture.Query
    let hits: [String: [PhoneticHit]]
    let falsePositiveIDs: [String: [String]]
    let falseNegativeIDs: [String: [String]]
    let additionalRelevantIDs: [String]
    let additionalFalsePositiveIDs: [String]
}

private struct PhoneticReport: Encodable {
    let contactCount: Int
    let queryCount: Int
    let eligible: [String: ResearchMetrics]
    let gated: [String: ResearchMetrics]
    let unsupportedScript: [String: ResearchMetrics]
    let collisionStats: [String: CollisionStats]
    let additionalRelevantBeyondOSA: Int
    let additionalFalsePositiveBeyondOSA: Int
    let evaluations: [PhoneticJudgment]
}

func runPhoneticResearch(arguments: [String]) throws {
    guard arguments.count == 2 else {
        fatalError("Usage: FuzzyPrecision phonetic <fixture> <report>")
    }
    // Known standard Soundex controls also exercise h/w and vowel separation.
    precondition(Soundex.encode("Ashcraft") == "A261")
    precondition(Soundex.encode("Pfister") == "P236")
    precondition(Soundex.encode("Washington") == "W252")
    let fixture = try loadFixture(arguments[0])
    let contacts = fixture.contacts.map { ContactRecord(id: $0.id, displayName: $0.displayName) }
    let allIDs = Set(contacts.map(\.id))
    precondition(allIDs.count == contacts.count)
    precondition(Set(fixture.queries.map(\.id)).count == fixture.queries.count)
    let index = ContactSearchIndex(contacts: contacts)
    let soundex = KeyLookup(contacts: contacts, encode: Soundex.encode)
    let phoneticCache = KeyLookup(contacts: contacts, encode: PhoneticEncoder.encode)
    let rows = fixture.queries.map { query in
        let expected = Set(query.expectedIDs)
        let hardNegative = Set(query.hardNegativeIDs)
        precondition(expected.count == query.expectedIDs.count && hardNegative.count == query.hardNegativeIDs.count)
        precondition(expected.isSubset(of: allIDs) && hardNegative.isSubset(of: allIDs))
        precondition(expected.isDisjoint(with: hardNegative))
        let covered = Set(index.search(query.query).map(\.contact.id))
        precondition(expected.isDisjoint(with: covered), "Fuzzy-stage label already covered")
        let a = levenshteinHits(query.query, index: index)
        let b = osaHits(query.query, index: index)
        let c = soundexHits(query.query, index: index, lookup: soundex)
        let d = phoneticHits(query.query, index: index)
        let cached = cachedHits(query.query, index: index, lookup: phoneticCache)
        precondition(cached.map(\.id) == d.map(\.id))
        precondition(cached.map { $0.phonetic?.token } == d.map { $0.phonetic?.token })
        precondition(cached.map { $0.displayName } == d.map { $0.displayName })
        let e = combinedHits(osa: b, phonetic: d)
        let all: [PhoneticPolicy: [PhoneticHit]] = [.levenshtein: a, .osa: b, .soundex: c, .phonetic: d, .combined: e]
        let extra = Set(e.map(\.id)).subtracting(b.map(\.id))
        precondition(Set(e.map(\.id)) == Set(b.map(\.id)).union(d.map(\.id)))
        var hits: [String: [PhoneticHit]] = [:]
        var falsePositives: [String: [String]] = [:]
        var falseNegatives: [String: [String]] = [:]
        for policy in PhoneticPolicy.allCases {
            let values = all[policy]!
            let ids = Set(values.map(\.id))
            precondition(ids.count == values.count && ids.isSubset(of: allIDs) && ids.isDisjoint(with: covered))
            precondition(query.scope == .eligible || ids.isEmpty)
            hits[policy.rawValue] = values
            falsePositives[policy.rawValue] = ids.subtracting(expected).sorted()
            falseNegatives[policy.rawValue] = expected.subtracting(ids).sorted()
        }
        return PhoneticJudgment(fixture: query, hits: hits, falsePositiveIDs: falsePositives,
                               falseNegativeIDs: falseNegatives, additionalRelevantIDs: extra.intersection(expected).sorted(),
                               additionalFalsePositiveIDs: extra.subtracting(expected).sorted())
    }

    func metrics(_ scope: Scope) -> [String: ResearchMetrics] {
        let selected = rows.filter { $0.fixture.scope == scope }
        return Dictionary(uniqueKeysWithValues: PhoneticPolicy.allCases.map { policy in
            let rankings = selected.map {
                (expected: Set($0.fixture.expectedIDs), returned: $0.hits[policy.rawValue]!.map(\.id))
            }
            return (policy.rawValue, ResearchMetrics(rankings: rankings, contactCount: contacts.count))
        })
    }
    let tokens = Set(contacts.flatMap { NameNormalizer.normalize($0.displayName).split(separator: " ").map(String.init) })
    let report = PhoneticReport(contactCount: contacts.count, queryCount: rows.count,
                               eligible: metrics(.eligible), gated: metrics(.gated),
                               unsupportedScript: metrics(.unsupportedScript),
                               collisionStats: ["soundex": CollisionStats(tokens: tokens, encode: Soundex.encode),
                                                "phonetic": CollisionStats(tokens: tokens, encode: PhoneticEncoder.encode)],
                               additionalRelevantBeyondOSA: rows.reduce(0) { $0 + $1.additionalRelevantIDs.count },
                               additionalFalsePositiveBeyondOSA: rows.reduce(0) { $0 + $1.additionalFalsePositiveIDs.count },
                               evaluations: rows)
    try writeJSON(report, to: arguments[1])
    print("Phonetic research: \(rows.count) queries over \(contacts.count) contacts.")
}

private enum PhoneticBenchmarkMode: String, Codable {
    case levenshtein, osa, soundex, phonetic, cachedPhonetic, combined, encoding
}

private struct PhoneticBenchmarkReport: Encodable {
    let mode: PhoneticBenchmarkMode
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

func runPhoneticBenchmark(arguments: [String]) throws {
    guard arguments.count == 4, let size = Int(arguments[1]), size > 0,
          let mode = PhoneticBenchmarkMode(rawValue: arguments[2]) else {
        fatalError("Usage: FuzzyPrecision phoneticBenchmark <development-fixture> <count> <mode> <report>")
    }
    let fixture = try loadFixture(arguments[0])
    let contacts = syntheticBenchmarkContacts(fixture, size: size)
    let queries = ["Pooja", "Puja", "Gita", "Shiwam", "Wikram", "Tanmai", "Winapani",
                   "Kapur", "Geetaa", "Kharan", "Zorvian", "Aarti"]
    let clock = ContinuousClock()
    let before = peakRSS()
    let start = clock.now
    let index = ContactSearchIndex(contacts: contacts)
    let lookup: KeyLookup?
    switch mode {
    case .cachedPhonetic: lookup = KeyLookup(contacts: contacts, encode: PhoneticEncoder.encode)
    case .soundex: lookup = KeyLookup(contacts: contacts, encode: Soundex.encode)
    default: lookup = nil
    }
    let tokens = mode == .encoding
        ? contacts.flatMap { NameNormalizer.normalize($0.displayName).split(separator: " ").map(String.init) } : []
    let preparation = milliseconds(start.duration(to: clock.now))
    let warmups = 2, repetitions = 5
    var times: [Double] = []
    var counts: [Int] = []
    for round in 0..<(warmups + repetitions) {
        if mode == .encoding {
            let start = clock.now
            let keys = tokens.compactMap(PhoneticEncoder.encode)
            let elapsed = milliseconds(start.duration(to: clock.now))
            if round >= warmups { times.append(elapsed); counts.append(keys.count) }
            continue
        }
        for query in queries {
            let start = clock.now
            let hits: [PhoneticHit]
            switch mode {
            case .levenshtein: hits = levenshteinHits(query, index: index)
            case .osa: hits = osaHits(query, index: index)
            case .soundex: hits = soundexHits(query, index: index, lookup: lookup!)
            case .phonetic: hits = phoneticHits(query, index: index)
            case .cachedPhonetic: hits = cachedHits(query, index: index, lookup: lookup!)
            case .combined: hits = combinedHits(osa: osaHits(query, index: index), phonetic: phoneticHits(query, index: index))
            case .encoding: preconditionFailure("Encoding is measured per corpus")
            }
            let elapsed = milliseconds(start.duration(to: clock.now))
            if round >= warmups { times.append(elapsed); counts.append(hits.count) }
        }
    }
    // Verify the cached implementation's identity, token and ordering
    // equivalence after timing and RSS measurement, to avoid contamination.
    let peak = peakRSS()
    if mode == .cachedPhonetic {
        for query in queries {
            let cached = cachedHits(query, index: index, lookup: lookup!)
            let actual = phoneticHits(query, index: index)
            precondition(cached.map(\.id) == actual.map(\.id))
            precondition(cached.map { $0.phonetic?.token } == actual.map { $0.phonetic?.token })
        }
    }
    times.sort()
    let median = (times[(times.count-1)/2] + times[times.count/2]) / 2
    let p95 = times[Int(ceil(0.95 * Double(times.count))) - 1]
    let isEncoding = mode == .encoding
    let report = PhoneticBenchmarkReport(mode: mode, contacts: size, queries: isEncoding ? [] : queries,
        warmupRounds: warmups, measuredRounds: repetitions, samples: times.count,
        medianMilliseconds: median, p95Milliseconds: p95,
        averageCandidates: isEncoding ? nil : ratio(counts.reduce(0, +), counts.count),
        maximumCandidates: isEncoding ? nil : counts.max(), preparationMilliseconds: preparation,
        peakRSSMiB: peak, peakRSSIncreaseMiB: max(0, peak-before),
        encodingTokens: isEncoding ? tokens.count : nil,
        medianMicrosecondsPerToken: isEncoding ? median * 1000 / Double(tokens.count) : nil,
        encodedTokens: isEncoding ? counts.first : nil)
    try writeJSON(report, to: arguments[3])
    print("\(mode.rawValue) / \(size): median \(median) ms, p95 \(p95) ms, RSS \(peak) MiB")
}

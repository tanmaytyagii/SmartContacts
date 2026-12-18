import Foundation
import SmartContactsCore

private struct UnifiedMetrics: Encodable {
    let metrics: ResearchMetrics
    let meanReciprocalRank: Double?

    init(rows: [UnifiedJudgment], policy: String, contactCount: Int) {
        let rankings = rows.map { (expected: Set($0.fixture.expectedIDs), returned: $0.rankings[policy]!) }
        metrics = ResearchMetrics(rankings: rankings, contactCount: contactCount)
        var reciprocalRank = Average()
        for row in rankings where !row.expected.isEmpty {
            reciprocalRank.add(row.returned.firstIndex(where: row.expected.contains).map { 1 / Double($0 + 1) } ?? 0)
        }
        meanReciprocalRank = reciprocalRank.value
    }
}

private struct RankedHit: Encodable {
    let id: String
    let displayName: String
    let reason: String
    let exactPartial: String?
    let osaToken: String?
    let osaDistance: Int?
    let osaSimilarity: Double?
    let osaPreference: String?
    let phoneticToken: String?
    let phoneticKey: String?
    let transliterationTokens: [String]?
    let transliterationAdjustments: Int?

    init(_ result: UnifiedSearchResult) {
        id = result.id
        displayName = result.contact.displayName
        reason = String(describing: result.reason)
        let evidence = result.evidence
        exactPartial = evidence.exactPartial.map { String(describing: $0.matchType) }
        osaToken = evidence.osa?.match.matchedToken
        osaDistance = evidence.osa?.match.osaEditDistance
        osaSimilarity = evidence.osa?.match.normalizedSimilarity
        osaPreference = evidence.osa?.preference.rawValue
        phoneticToken = evidence.phonetic?.matchedToken
        phoneticKey = evidence.phonetic?.phoneticKey
        transliterationTokens = evidence.transliteration?.matchedTokens
        transliterationAdjustments = evidence.transliteration.map { $0.evidence.reduce(0) { $0 + $1.adjustments.count } }
    }
}

private struct UnifiedJudgment: Encodable {
    let fixture: Fixture.Query
    let rankings: [String: [String]]
    let additionalIDs: [String]
    let rankedEvidence: [RankedHit]
    let falsePositiveIDs: [String]
    let falseNegativeIDs: [String]
    let osaOnlyIDs: [String]
}

private struct UnifiedReport: Encodable {
    let contactCount: Int
    let queryCount: Int
    let overall: [String: UnifiedMetrics]
    let eligible: [String: UnifiedMetrics]
    let categories: [String: [String: UnifiedMetrics]]
    let additionalRelevantPairs: Int
    let osaExtraPairs: Int
    let evaluations: [UnifiedJudgment]
}

private func category(_ candidate: UnifiedSearchCandidate) -> Int {
    if let direct = candidate.evidence.exactPartial { return direct.matchType.rawValue }
    if candidate.evidence.transliteration != nil { return 4 }
    if candidate.evidence.osa != nil { return 5 }
    return 6
}

func runUnifiedResearch(arguments: [String]) throws {
    guard arguments.count == 2 else { fatalError("Usage: FuzzyPrecision unified <fixture> <report>") }
    let fixture = try loadFixture(arguments[0])
    let contacts = fixture.contacts.map { ContactRecord(id: $0.id, displayName: $0.displayName) }
    let ids = Set(contacts.map(\.id))
    precondition(ids.count == contacts.count)
    precondition(Set(fixture.queries.map(\.id)).count == fixture.queries.count)
    let index = ContactSearchIndex(contacts: contacts)
    let rows = fixture.queries.map { query -> UnifiedJudgment in
        let expected = Set(query.expectedIDs)
        let negatives = Set(query.hardNegativeIDs)
        precondition(expected.isSubset(of: ids) && negatives.isSubset(of: ids) && expected.isDisjoint(with: negatives))
        let direct = index.search(query.query)
        let osa = OSAMatcher.search(query.query, in: index)
        let assessment = OSAAmbiguityAssessment.assess(osa)
        let preferred = Set(assessment.preferred.map(\.contact.id))
        let phonetic = PhoneticMatcher.search(query.query, in: index)
        let translit = TransliterationMatcher.search(query.query, in: index)
        let lev = Set(FuzzyMatcher.search(query.query, in: index).map(\.contact.id))
        let osaIDs = Set(osa.candidates.map(\.contact.id))
        precondition(lev.isSubset(of: osaIDs), "Levenshtein membership lost: \(query.id)")
        let a = direct.map(\.contact.id)
        var seen: Set<String> = []
        let b = (a + osa.candidates.map(\.contact.id) + phonetic.map(\.contact.id) + translit.map(\.contact.id))
            .filter { seen.insert($0).inserted }
        let raw = SearchEngine.retrieve(query.query, in: index)
        precondition(raw.candidates.map(\.id) == b, "Stage union differs: \(query.id)")
        let byID = Dictionary(uniqueKeysWithValues: raw.candidates.map { ($0.id, $0.evidence) })
        for item in direct { precondition(byID[item.contact.id]?.exactPartial == item) }
        for item in osa.candidates {
            precondition(byID[item.contact.id]?.osa?.match == item)
            precondition(byID[item.contact.id]?.osa?.preference == (preferred.contains(item.contact.id) ? .preferred : .additional))
        }
        for item in phonetic { precondition(byID[item.contact.id]?.phonetic == item) }
        for item in translit { precondition(byID[item.contact.id]?.transliteration == item) }
        let c = raw.candidates.enumerated().sorted {
            (category($0.element), $0.offset) < (category($1.element), $1.offset)
        }.map { $0.element.id }
        let response = SearchRanker.rank(raw)
        let combined = response.combined
        let d = combined.map(\.id)
        let primary = response.primary.map(\.id)
        let additional = response.additional.map(\.id)
        precondition(Set(c) == seen && Set(d) == seen && d.count == seen.count && seen.isSubset(of: ids))
        precondition(Set(primary).isDisjoint(with: Set(additional)))
        return UnifiedJudgment(fixture: query, rankings: ["A": a, "B": b, "C": c, "D": d, "primary": primary],
                               additionalIDs: additional, rankedEvidence: combined.map(RankedHit.init),
                               falsePositiveIDs: seen.subtracting(expected).sorted(),
                               falseNegativeIDs: expected.subtracting(seen).sorted(), osaOnlyIDs: osaIDs.subtracting(lev).sorted())
    }
    func metrics(_ rows: [UnifiedJudgment]) -> [String: UnifiedMetrics] {
        Dictionary(uniqueKeysWithValues: ["A", "B", "C", "D", "primary"].map {
            ($0, UnifiedMetrics(rows: rows, policy: $0, contactCount: contacts.count))
        })
    }
    let report = UnifiedReport(
        contactCount: contacts.count, queryCount: rows.count, overall: metrics(rows),
        eligible: metrics(rows.filter { $0.fixture.scope == .eligible }),
        categories: Dictionary(grouping: rows, by: { $0.fixture.kind }).mapValues(metrics),
        additionalRelevantPairs: rows.reduce(0) { $0 + Set($1.additionalIDs).intersection($1.fixture.expectedIDs).count },
        osaExtraPairs: rows.reduce(0) { $0 + $1.osaOnlyIDs.count }, evaluations: rows)
    try writeJSON(report, to: arguments[1])
    print("Unified evaluation: \(rows.count) queries over \(contacts.count) contacts; standalone union and Levenshtein subset verified.")
}

private struct UnifiedBenchmarkReport: Encodable {
    let mode: String
    let contacts: Int
    let queries: [String]
    let warmupRounds: Int
    let measuredRounds: Int
    let samples: Int
    let preparationMilliseconds: Double
    let rankInputPreparationMilliseconds: Double
    let medianMilliseconds: Double
    let p95Milliseconds: Double
    let measuredRoundMediansMilliseconds: [Double]
    let averageCandidates: Double
    let maximumCandidates: Int
    let peakRSSMiB: Double
    let peakRSSIncreaseMiB: Double
}

func runUnifiedBenchmark(arguments: [String]) throws {
    guard arguments.count == 4, let size = Int(arguments[1]), size > 0,
          ["unified", "retrieve", "rank", "exact", "osa", "phonetic", "transliteration", "preparedUnified"].contains(arguments[2]) else {
        fatalError("Usage: FuzzyPrecision unifiedBenchmark <fixture> <count> <mode> <report>")
    }
    let fixture = try loadFixture(arguments[0])
    let contacts = syntheticBenchmarkContacts(fixture, size: size)
    let mode = arguments[2]
    let queries = ["Madhur Naskar", "Yashpal", "Tanir", "harani", "Mrunl", "Praag",
                   "Roohani", "Samar", "नन्दन", "Chinmay खन्ना", "Ramex", "Zorvethan"]
    let clock = ContinuousClock()
    let before = peakRSS()
    let snapshotStart = clock.now
    let index = ContactSearchIndex(contacts: contacts, prepareFuzzyTokens: mode == "preparedUnified")
    let preparation = milliseconds(snapshotStart.duration(to: clock.now))
    let rankInputStart = clock.now
    let rankInputs = mode == "rank" ? queries.map { SearchEngine.retrieve($0, in: index) } : []
    let rankInputPreparation = mode == "rank" ? milliseconds(rankInputStart.duration(to: clock.now)) : 0
    let warmups = 2
    let repetitions = 5
    var times: [Double] = []
    var counts: [Int] = []
    var roundMedians: [Double] = []
    func median(_ values: [Double]) -> Double {
        let sorted = values.sorted()
        return (sorted[(sorted.count - 1) / 2] + sorted[sorted.count / 2]) / 2
    }
    for round in 0..<(warmups + repetitions) {
        var roundTimes: [Double] = []
        for (offset, query) in queries.enumerated() {
            let start = clock.now
            let count = autoreleasepool {
                switch mode {
                case "unified", "preparedUnified": return SearchEngine.search(query, in: index).combined.count
                case "retrieve": return SearchEngine.retrieve(query, in: index).candidates.count
                case "rank": return SearchRanker.rank(rankInputs[offset]).combined.count
                case "exact": return index.search(query).count
                case "osa":
                    let result = OSAAmbiguityAssessment.assess(OSAMatcher.search(query, in: index))
                    return result.preferred.count + result.additional.count
                case "phonetic": return PhoneticMatcher.search(query, in: index).count
                case "transliteration": return TransliterationMatcher.search(query, in: index).count
                default: preconditionFailure("Unknown mode")
                }
            }
            let elapsed = milliseconds(start.duration(to: clock.now))
            if round >= warmups {
                roundTimes.append(elapsed)
                times.append(elapsed)
                counts.append(count)
            }
        }
        if !roundTimes.isEmpty { roundMedians.append(median(roundTimes)) }
    }
    let peak = peakRSS()
    let report = UnifiedBenchmarkReport(
        mode: mode, contacts: size, queries: queries, warmupRounds: warmups, measuredRounds: repetitions,
        samples: times.count, preparationMilliseconds: preparation, rankInputPreparationMilliseconds: rankInputPreparation,
        medianMilliseconds: median(times), p95Milliseconds: times.sorted()[Int(ceil(0.95 * Double(times.count))) - 1],
        measuredRoundMediansMilliseconds: roundMedians,
        averageCandidates: Double(counts.reduce(0, +)) / Double(counts.count),
        maximumCandidates: counts.max()!, peakRSSMiB: peak, peakRSSIncreaseMiB: max(0, peak - before))
    try writeJSON(report, to: arguments[3])
    print("\(mode) / \(size): median \(report.medianMilliseconds) ms, p95 \(report.p95Milliseconds) ms, RSS \(peak) MiB")
}

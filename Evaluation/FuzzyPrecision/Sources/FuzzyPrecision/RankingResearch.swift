import Foundation
import SmartContactsCore

private enum RankingPolicy: String, CaseIterable {
    case baseline, neutral, editStructure, promoteStructure, conservativeStructure, precisionStructure

    var usesStructure: Bool { self != .baseline && self != .neutral }
    var promotesStructure: Bool { self == .promoteStructure || self == .precisionStructure }
    var conservativePrimary: Bool { self == .conservativeStructure || self == .precisionStructure }
}

private struct ExperimentalSignal: Equatable {
    let reason: SearchRankReason
    var coverage = 0
    var adjustments = 0
    var distance = 0
    var lengthDifference = 0
    var similarity = 0.0
    var additionalOSA = 0
    var structure = 1
    var category: Int

    init(reason: SearchRankReason) {
        self.reason = reason
        category = reason.rawValue * 2
    }

    var key: (Int, Int, Int, Int, Int, Int) {
        (category, coverage, adjustments, distance, structure, lengthDifference)
    }

    func precedes(_ other: Self) -> Bool {
        if key != other.key { return key < other.key }
        if similarity != other.similarity { return similarity > other.similarity }
        if additionalOSA != other.additionalOSA { return additionalOSA < other.additionalOSA }
        return reason.rawValue < other.reason.rawValue
    }
}

private struct ExperimentalHit {
    let candidate: UnifiedSearchCandidate
    let contact: ContactRecord
    let spelling: String
    let signal: ExperimentalSignal

    func precedes(_ other: Self) -> Bool {
        if signal != other.signal {
            if signal.precedes(other.signal) { return true }
            if other.signal.precedes(signal) { return false }
        }
        let lhs = (NameNormalizer.normalize(contact.displayName), contact.id)
        let rhs = (NameNormalizer.normalize(other.contact.displayName), other.contact.id)
        if lhs != rhs { return lhs < rhs }
        return contact.displayName.utf8.lexicographicallyPrecedes(other.contact.displayName.utf8)
    }
}

// Classify only an already established distance-one OSA alignment. This
// evidence does not create candidates or calculate another edit distance.
private func structuredEdit(query: String, osa: OSAMatch) -> String? {
    guard osa.osaEditDistance == 1 else { return nil }
    let q = Array(query)
    let token = Array(osa.matchedToken)
    if q.count == token.count {
        let differences = q.indices.filter { q[$0] != token[$0] }
        if differences.count == 2, differences[1] == differences[0] + 1,
           q[differences[0]] == token[differences[1]], q[differences[1]] == token[differences[0]] {
            return "adjacentSwap"
        }
    } else if q.count == token.count + 1 {
        if q.dropLast().elementsEqual(token) { return "extraTrailingCharacter" }
        for i in q.indices.dropFirst() where q[i] == q[i - 1] {
            if (q[..<i] + q[(i + 1)...]).elementsEqual(token) {
                return "extraRepeatedCharacter"
            }
        }
    }
    return nil
}

private func evaluate(_ candidate: UnifiedSearchCandidate, query: String, policy: RankingPolicy) -> ExperimentalHit {
    let evidence = candidate.evidence
    let contact: ContactRecord
    let spelling: String
    var signal: ExperimentalSignal

    func approximate(_ reason: SearchRankReason, osa: UnifiedOSAEvidence) -> ExperimentalSignal {
        var result = ExperimentalSignal(reason: reason)
        result.coverage = NameNormalizer.normalize(osa.match.contact.displayName) == osa.match.matchedToken ? 0 : 1
        result.distance = osa.match.osaEditDistance
        result.additionalOSA = osa.preference == .additional ? 1 : 0
        if policy == .baseline {
            result.lengthDifference = abs(osa.match.matchedToken.count - query.count)
            result.similarity = osa.match.normalizedSimilarity
        } else if policy.usesStructure, structuredEdit(query: query, osa: osa.match) != nil {
            result.structure = 0
            if policy.promotesStructure { result.category = 7 }
        }
        return result
    }

    if let direct = evidence.exactPartial {
        contact = direct.contact
        spelling = NameNormalizer.normalize(contact.displayName)
        switch direct.matchType {
        case .exactFullName: signal = ExperimentalSignal(reason: .exactFullName)
        case .exactToken: signal = ExperimentalSignal(reason: .exactToken)
        case .tokenPrefix:
            signal = ExperimentalSignal(reason: .tokenPrefix)
            signal.coverage = spelling.starts(with: query) ? 0 : 1
        case .substring: signal = ExperimentalSignal(reason: .substring)
        }
    } else if let cross = evidence.transliteration {
        contact = cross.contact
        spelling = cross.matchedTokens.joined(separator: " ")
        signal = ExperimentalSignal(reason: NameNormalizer.normalize(contact.displayName) == spelling ? .transliterationFullName : .transliterationTokenWindow)
        signal.adjustments = cross.evidence.reduce(0) { $0 + $1.adjustments.count }
    } else if let phonetic = evidence.phonetic {
        spelling = phonetic.matchedToken
        if let osa = evidence.osa, osa.match.matchedToken == spelling {
            contact = osa.match.contact
            signal = approximate(.phoneticAndOSA, osa: osa)
        } else {
            contact = phonetic.contact
            signal = ExperimentalSignal(reason: .phonetic)
            signal.coverage = NameNormalizer.normalize(contact.displayName) == spelling ? 0 : 1
        }
    } else if let osa = evidence.osa {
        contact = osa.match.contact
        spelling = osa.match.matchedToken
        signal = approximate(osa.preference == .preferred ? .osaPreferred : .osaAdditional, osa: osa)
    } else {
        preconditionFailure("Candidate without evidence")
    }
    return ExperimentalHit(candidate: candidate, contact: contact, spelling: spelling, signal: signal)
}

private struct PolicyResult: Encodable {
    let combined: [String]
    let primary: [String]
    let additional: [String]
}

private func presentation(_ ordered: [ExperimentalHit], query: String, policy: RankingPolicy) -> PolicyResult {
    guard let first = ordered.first else { return PolicyResult(combined: [], primary: [], additional: []) }
    let strongest = ordered.prefix { $0.signal == first.signal }
    let evidence = first.candidate.evidence
    let sameSpelling = Set(strongest.map(\.spelling)).count == 1
    let canPresent: Bool
    switch first.signal.reason {
    case .exactFullName, .exactToken: canPresent = true
    case .tokenPrefix, .substring:
        let minimum = first.signal.reason == .tokenPrefix ? 3 : 4
        let competingEdit = policy.conservativePrimary && ordered.contains {
            guard let osa = $0.candidate.evidence.osa else { return false }
            return structuredEdit(query: query, osa: osa.match) != nil
        }
        canPresent = query.count >= minimum && !competingEdit
    case .transliterationFullName, .transliterationTokenWindow, .phoneticAndOSA:
        canPresent = sameSpelling
    case .phonetic:
        let otherKeySpelling = policy.conservativePrimary && ordered.contains {
            guard let a = evidence.phonetic, let b = $0.candidate.evidence.phonetic else { return false }
            return a.phoneticKey == b.phoneticKey && a.matchedToken != b.matchedToken
        }
        canPresent = sameSpelling && !otherKeySpelling
    case .osaPreferred:
        let competing = policy.conservativePrimary && ordered.contains {
            guard let a = evidence.osa, let b = $0.candidate.evidence.osa else { return false }
            return a.match.osaEditDistance == b.match.osaEditDistance && a.match.matchedToken != b.match.matchedToken
        }
        let partial = policy.conservativePrimary && policy.promotesStructure && ordered.contains {
            $0.signal.reason == .tokenPrefix || $0.signal.reason == .substring
        }
        canPresent = sameSpelling && !competing && !partial
    case .osaAdditional: canPresent = false
    }
    let count = canPresent ? strongest.count : 0
    return PolicyResult(combined: ordered.map(\.candidate.id), primary: ordered.prefix(count).map(\.candidate.id),
                        additional: ordered.dropFirst(count).map(\.candidate.id))
}

private struct CandidateAudit: Encodable {
    let id: String
    let sourceDisplayName: String
    let directType: String?
    let directName: String?
    let osaToken: String?
    let osaName: String?
    let osaDistance: Int?
    let osaSimilarity: Double?
    let queryRelativeSimilarity: Double?
    let levenshteinDistance: Int?
    let osaPreference: String?
    let editStructure: String?
    let phoneticToken: String?
    let phoneticName: String?
    let phoneticKey: String?
    let transliterationName: String?
    let crossEvidence: [String]?

    init(_ candidate: UnifiedSearchCandidate, query: String) {
        id = candidate.id
        sourceDisplayName = candidate.contact.displayName
        let e = candidate.evidence
        directType = e.exactPartial.map { String(describing: $0.matchType) }
        directName = e.exactPartial?.contact.displayName
        osaToken = e.osa?.match.matchedToken
        osaName = e.osa?.match.contact.displayName
        osaDistance = e.osa?.match.osaEditDistance
        osaSimilarity = e.osa?.match.normalizedSimilarity
        queryRelativeSimilarity = e.osa.map { 1 - Double($0.match.osaEditDistance) / Double(query.count) }
        levenshteinDistance = e.osa.map { referenceDistance(query, $0.match.matchedToken) }
        osaPreference = e.osa?.preference.rawValue
        editStructure = e.osa.flatMap { structuredEdit(query: query, osa: $0.match) }
        phoneticToken = e.phonetic?.matchedToken
        phoneticName = e.phonetic?.contact.displayName
        phoneticKey = e.phonetic?.phoneticKey
        transliterationName = e.transliteration?.contact.displayName
        crossEvidence = e.transliteration?.evidence.map {
            "\($0.queryToken) → \($0.contactToken), \($0.queryScript)/\($0.contactScript), key \($0.latinKey), adjustments \($0.adjustments)"
        }
    }
}

private struct RankingRow: Encodable {
    let fixture: Fixture.Query
    let rawIDs: [String]
    let evidence: [CandidateAudit]
    let policies: [String: PolicyResult]
    let falsePositiveIDs: [String]
    let falseNegativeIDs: [String]
}

private struct RankMetrics: Encodable {
    let combined: ResearchMetrics
    let primary: ResearchMetrics
    let mrr: Double?
    let primaryMRR: Double?
    let improved: Int
    let worsened: Int
    let top1Gained: Int
    let top1Lost: Int
    let additionalRelevantPairs: Int

    init(rows: [RankingRow], policy: RankingPolicy, contacts: Int) {
        let combinedRows = rows.map { (expected: Set($0.fixture.expectedIDs), returned: $0.policies[policy.rawValue]!.combined) }
        let primaryRows = rows.map { (expected: Set($0.fixture.expectedIDs), returned: $0.policies[policy.rawValue]!.primary) }
        combined = ResearchMetrics(rankings: combinedRows, contactCount: contacts)
        primary = ResearchMetrics(rankings: primaryRows, contactCount: contacts)
        var average = Average()
        var primaryAverage = Average()
        var better = 0, worse = 0, gained = 0, lost = 0, additional = 0
        for row in rows where !row.fixture.expectedIDs.isEmpty {
            let relevant = Set(row.fixture.expectedIDs)
            let baseline = row.policies[RankingPolicy.baseline.rawValue]!
            let result = row.policies[policy.rawValue]!
            let start = baseline.combined.firstIndex(where: relevant.contains) ?? Int.max
            let end = result.combined.firstIndex(where: relevant.contains) ?? Int.max
            let first = result.primary.firstIndex(where: relevant.contains) ?? Int.max
            if end < start { better += 1 }
            if end > start { worse += 1 }
            if end == 0 && start != 0 { gained += 1 }
            if end != 0 && start == 0 { lost += 1 }
            average.add(end == Int.max ? 0 : 1 / Double(end + 1))
            primaryAverage.add(first == Int.max ? 0 : 1 / Double(first + 1))
            additional += Set(result.additional).intersection(relevant).count
        }
        mrr = average.value
        primaryMRR = primaryAverage.value
        improved = better
        worsened = worse
        top1Gained = gained
        top1Lost = lost
        additionalRelevantPairs = additional
    }
}

private struct RankingReport: Encodable {
    let contactCount: Int
    let queryCount: Int
    let overall: [String: RankMetrics]
    let categories: [String: [String: RankMetrics]]
    let eligible: [String: RankMetrics]
    let evaluations: [RankingRow]
}

func runRankingResearch(arguments: [String]) throws {
    guard arguments.count == 3, let productionPolicy = RankingPolicy(rawValue: arguments[2]) else {
        fatalError("Usage: FuzzyPrecision ranking <fixture> <report> <expectedProductionPolicy>")
    }
    let fixture = try loadFixture(arguments[0])
    let records = fixture.contacts.map { ContactRecord(id: $0.id, displayName: $0.displayName) }
    let index = ContactSearchIndex(contacts: records)
    let ids = Set(records.map(\.id))
    precondition(ids.count == records.count)
    let rows = fixture.queries.map { query -> RankingRow in
        let candidates = SearchEngine.retrieve(query.query, in: index)
        let raw = candidates.candidates.map(\.id)
        let expected = Set(query.expectedIDs)
        precondition(expected.isSubset(of: ids) && Set(query.hardNegativeIDs).isDisjoint(with: expected))
        let policyResults = Dictionary(uniqueKeysWithValues: RankingPolicy.allCases.map { policy in
            let ordered = candidates.candidates.map { evaluate($0, query: candidates.normalizedQuery, policy: policy) }.sorted { $0.precedes($1) }
            let result = presentation(ordered, query: candidates.normalizedQuery, policy: policy)
            precondition(Set(result.combined) == Set(raw) && result.combined.count == raw.count)
            precondition(result.primary + result.additional == result.combined)
            return (policy.rawValue, result)
        })
        let production = SearchRanker.rank(candidates)
        let expectedPolicy = policyResults[productionPolicy.rawValue]!
        precondition(production.combined.map(\.id) == expectedPolicy.combined &&
                     production.primary.map(\.id) == expectedPolicy.primary, "Production mismatch \(query.id)")
        return RankingRow(fixture: query, rawIDs: raw,
                          evidence: candidates.candidates.map { CandidateAudit($0, query: candidates.normalizedQuery) },
                          policies: policyResults, falsePositiveIDs: Set(raw).subtracting(expected).sorted(),
                          falseNegativeIDs: expected.subtracting(raw).sorted())
    }
    func metrics(_ group: [RankingRow]) -> [String: RankMetrics] {
        Dictionary(uniqueKeysWithValues: RankingPolicy.allCases.map {
            ($0.rawValue, RankMetrics(rows: group, policy: $0, contacts: records.count))
        })
    }
    let report = RankingReport(contactCount: records.count, queryCount: rows.count, overall: metrics(rows),
                               categories: Dictionary(grouping: rows, by: { $0.fixture.kind }).mapValues(metrics),
                               eligible: metrics(rows.filter { $0.fixture.scope == .eligible }), evaluations: rows)
    try writeJSON(report, to: arguments[1])
    print("Ranking experiments: \(rows.count) queries, \(records.count) contacts; production comparison passed.")
}

import Foundation
import SmartContactsCore

enum Scope: String, Codable {
    case eligible, gated, unsupportedScript
}

struct Fixture: Decodable {
    struct Contact: Codable {
        let id: String
        let displayName: String
    }

    struct Query: Codable {
        let id: String
        let query: String
        let scope: Scope
        let kind: String
        let expectedIDs: [String]
        let hardNegativeIDs: [String]
        let intent: String
    }

    let contacts: [Contact]
    let queries: [Query]
}

struct Hit: Encodable {
    let id: String
    let displayName: String
    let token: String
    let distance: Int

    init(id: String, displayName: String, token: String, distance: Int) {
        self.id = id
        self.displayName = displayName
        self.token = token
        self.distance = distance
    }

    init(_ result: FuzzyMatch) {
        id = result.contact.id
        displayName = result.contact.displayName
        token = result.matchedToken
        distance = result.editDistance
    }
}

private struct Judgment: Encodable {
    let fixture: Fixture.Query
    let normalizedQuery: String
    let negativeIDs: [String]
    let hardNegativeTokenDistances: [String: Int]
    let hits: [Hit]
    let missedIDs: [String]
    let missedTokenDistances: [String: Int]
    let missedIDsCoveredByExactPartial: [String]
}

enum Policy: String, CaseIterable {
    case current, capAtOne, uniqueDistanceTwoToken

    func apply(to hits: [Hit]) -> [Hit] {
        switch self {
        case .current:
            return hits
        case .capAtOne:
            return hits.filter { $0.distance == 1 }
        case .uniqueDistanceTwoToken:
            if hits.first?.distance == 1 { return hits.filter { $0.distance == 1 } }
            return Set(hits.map(\.token)).count == 1 ? hits : []
        }
    }
}

struct Counts: Encodable {
    var tp = 0
    var fp = 0
    var fn = 0
    var tn = 0

    var precision: Double? { ratio(tp, tp + fp) }
    var recall: Double? { ratio(tp, tp + fn) }
    var falsePositiveRate: Double? { ratio(fp, fp + tn) }

    mutating func add(_ other: Self) {
        tp += other.tp
        fp += other.fp
        fn += other.fn
        tn += other.tn
    }
}

func ratio(_ numerator: Int, _ denominator: Int) -> Double? {
    denominator > 0 ? Double(numerator) / Double(denominator) : nil
}

struct Average {
    var sum = 0.0
    var count = 0

    mutating func add(_ value: Double?) {
        guard let value else { return }
        sum += value
        count += 1
    }

    var value: Double? { count > 0 ? sum / Double(count) : nil }
}

private struct Metrics: Encodable {
    let queries: Int
    let answerableQueries: Int
    let noMatchQueries: Int
    let counts: Counts
    let precision: Double?
    let recall: Double?
    let falsePositiveRate: Double?
    let macroPrecision: Double?
    let macroRecall: Double?
    let macroFalsePositiveRate: Double?
    let macroPrecisionQueries: Int
    let top1Correct: Int
    let top1Accuracy: Double?
    let top1OrCorrectAbstentionAccuracy: Double?
    let correctAbstentions: Int
    let noMatchRejectionRate: Double?
    let averageCandidates: Double?

    init(_ judgments: [Judgment], policy: Policy) {
        var total = Counts()
        var precisionByQuery = Average()
        var recallByQuery = Average()
        var fprByQuery = Average()
        var answerable = 0
        var correctFirst = 0
        var abstentions = 0
        for judgment in judgments {
            let hits = policy.apply(to: judgment.hits)
            let expected = Set(judgment.fixture.expectedIDs)
            let trueHits = hits.filter { expected.contains($0.id) }.count
            let falseHits = hits.count - trueHits
            let row = Counts(tp: trueHits, fp: falseHits, fn: expected.count - trueHits,
                             tn: judgment.negativeIDs.count - falseHits)
            total.add(row)
            precisionByQuery.add(row.precision)
            recallByQuery.add(row.recall)
            fprByQuery.add(row.falsePositiveRate)
            if expected.isEmpty {
                if hits.isEmpty { abstentions += 1 }
            } else {
                answerable += 1
                if let first = hits.first, expected.contains(first.id) { correctFirst += 1 }
            }
        }
        queries = judgments.count
        answerableQueries = answerable
        noMatchQueries = judgments.count - answerable
        counts = total
        precision = total.precision
        recall = total.recall
        falsePositiveRate = total.falsePositiveRate
        macroPrecision = precisionByQuery.value
        macroRecall = recallByQuery.value
        macroFalsePositiveRate = fprByQuery.value
        macroPrecisionQueries = precisionByQuery.count
        top1Correct = correctFirst
        top1Accuracy = ratio(correctFirst, answerable)
        top1OrCorrectAbstentionAccuracy = ratio(correctFirst + abstentions, judgments.count)
        correctAbstentions = abstentions
        noMatchRejectionRate = ratio(abstentions, judgments.count - answerable)
        averageCandidates = ratio(total.tp + total.fp, judgments.count)
    }
}

// Independent, unbounded reference calculation for reporting and result checks.
func referenceDistance(_ lhs: String, _ rhs: String) -> Int {
    let right = Array(rhs)
    var previous = Array(0...right.count)
    for (offset, character) in lhs.enumerated() {
        var current = [offset + 1]
        for (column, other) in right.enumerated() {
            current.append(min(
                previous[column + 1] + 1,
                current[column] + 1,
                previous[column] + (character == other ? 0 : 1)
            ))
        }
        previous = current
    }
    return previous[right.count]
}

private struct FalsePositive: Encodable {
    let queryID: String
    let query: String
    let normalizedQueryLength: Int
    let matchedTokenLength: Int
    let hit: Hit
    let whyAccepted: String
    let thresholdAssessment: String
}

private struct Report: Encodable {
    let contactCount: Int
    let contacts: [Fixture.Contact]
    let evaluations: [Judgment]
    let eligiblePolicies: [String: Metrics]
    let workflowCurrent: Metrics
    let gatedCurrent: Metrics
    let unsupportedScriptCurrent: Metrics
    let falsePositives: [FalsePositive]
}

private func evaluate(_ fixture: Fixture) -> Report {
    let contacts = fixture.contacts.map { ContactRecord(id: $0.id, displayName: $0.displayName) }
    let ids = Set(contacts.map(\.id))
    precondition(ids.count == contacts.count, "Repeated contact ID in the fixture")
    precondition(Set(fixture.queries.map(\.id)).count == fixture.queries.count, "Repeated query ID")
    let normalizedNames = Dictionary(uniqueKeysWithValues: contacts.map {
        ($0.id, NameNormalizer.normalize($0.displayName))
    })
    let index = ContactSearchIndex(contacts: contacts)
    let evaluations = fixture.queries.map { query in
        let expected = Set(query.expectedIDs)
        let hardNegatives = Set(query.hardNegativeIDs)
        precondition(expected.count == query.expectedIDs.count && hardNegatives.count == query.hardNegativeIDs.count)
        precondition(expected.isSubset(of: ids) && hardNegatives.isSubset(of: ids))
        precondition(expected.isDisjoint(with: hardNegatives))
        precondition(query.scope == .eligible || expected.isEmpty)
        let normalized = NameNormalizer.normalize(query.query)
        let hits = FuzzyMatcher.search(query.query, in: index).map(Hit.init)
        let hitIDs = Set(hits.map(\.id))
        precondition(hitIDs.count == hits.count && hitIDs.isSubset(of: ids))
        let exactPartialIDs = Set(index.search(query.query).map(\.contact.id))
        precondition(hitIDs.isDisjoint(with: exactPartialIDs), "Overlapping fuzzy and exact/partial results")
        for hit in hits {
            precondition(referenceDistance(normalized, hit.token) == hit.distance,
                         "Reported distance disagrees with reference for \(query.id) and \(hit.id)")
        }
        func closestTokenDistances(for identifiers: some Sequence<String>) -> [String: Int] {
            identifiers.reduce(into: [:]) { distances, id in
                distances[id] = normalizedNames[id]?.split(separator: " ")
                    .map { referenceDistance(normalized, String($0)) }.min()
            }
        }
        let missed = expected.subtracting(hitIDs)
        return Judgment(
            fixture: query, normalizedQuery: normalized, negativeIDs: ids.subtracting(expected).sorted(),
            hardNegativeTokenDistances: closestTokenDistances(for: query.hardNegativeIDs),
            hits: hits, missedIDs: missed.sorted(), missedTokenDistances: closestTokenDistances(for: missed),
            missedIDsCoveredByExactPartial: missed.intersection(exactPartialIDs).sorted()
        )
    }

    let eligible = evaluations.filter { $0.fixture.scope == .eligible }
    let falsePositives = evaluations.flatMap { row in
        let negatives = Set(row.negativeIDs)
        return row.hits.filter { negatives.contains($0.id) }.map { hit in
            let limit = row.normalizedQuery.count < 8 ? 1 : 2
            return FalsePositive(
                queryID: row.fixture.id, query: row.fixture.query,
                normalizedQueryLength: row.normalizedQuery.count, matchedTokenLength: hit.token.count, hit: hit,
                whyAccepted: "Whole token \(hit.token) was within the \(limit)-edit budget and the identifier passed the exact/partial exclusion.",
                thresholdAssessment: hit.distance == 2
                    ? "Distance 2 is too permissive for this pair. A cap of 1 would filter it."
                    : "Distance 1 is too permissive for this pair. Capping at one edit would still admit it."
            )
        }
    }
    return Report(
        contactCount: contacts.count, contacts: fixture.contacts, evaluations: evaluations,
        eligiblePolicies: Dictionary(uniqueKeysWithValues: Policy.allCases.map { ($0.rawValue, Metrics(eligible, policy: $0)) }),
        workflowCurrent: Metrics(evaluations.filter { $0.fixture.scope != .unsupportedScript }, policy: .current),
        gatedCurrent: Metrics(evaluations.filter { $0.fixture.scope == .gated }, policy: .current),
        unsupportedScriptCurrent: Metrics(evaluations.filter { $0.fixture.scope == .unsupportedScript }, policy: .current),
        falsePositives: falsePositives
    )
}

private func auditText(_ positives: [FalsePositive]) -> String {
    var lines = ["SmartContacts fuzzy precision — complete false-positive audit",
                 "\(positives.count) false positives from the current implementation.",
                 "Grouped by normalized query character count and reported edit distance.",
                 ""]
    for length in Set(positives.map(\.normalizedQueryLength)).sorted() {
        let atLength = positives.filter { $0.normalizedQueryLength == length }
        for distance in Set(atLength.map(\.hit.distance)).sorted() {
            let group = atLength.filter { $0.hit.distance == distance }
            lines.append("Query length \(length), distance \(distance) — \(group.count) pairs")
            for item in group {
                lines.append("- \(item.queryID) \(item.query.debugDescription) → \(item.hit.displayName) (\(item.hit.id)), token length \(item.matchedTokenLength)")
                lines.append("  \(item.whyAccepted) \(item.thresholdAssessment)")
            }
            lines.append("")
        }
    }
    return lines.joined(separator: "\n") + "\n"
}

let arguments = CommandLine.arguments
if arguments.dropFirst().first == "research" {
    try runResearch(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "benchmark" {
    try runBenchmark(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "phonetic" {
    try runPhoneticResearch(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "phoneticBenchmark" {
    try runPhoneticBenchmark(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "transliteration" {
    try runTransliterationResearch(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "ranking" {
    try runRankingResearch(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "unified" {
    try runUnifiedResearch(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "unifiedBenchmark" {
    try runUnifiedBenchmark(arguments: Array(arguments.dropFirst(2)))
} else if arguments.dropFirst().first == "transliterationBenchmark" {
    try runTransliterationBenchmark(arguments: Array(arguments.dropFirst(2)))
} else {
    guard arguments.count == 4 else {
        fatalError("Usage: FuzzyPrecision <fixtures.json> <report.json> <false-positives.txt>")
    }
    let fixtureData = try Data(contentsOf: URL(fileURLWithPath: arguments[1]))
    let fixture = try JSONDecoder().decode(Fixture.self, from: fixtureData)
    let report = evaluate(fixture)
    let encoder = JSONEncoder()
    encoder.outputFormatting = [.prettyPrinted, .sortedKeys, .withoutEscapingSlashes]
    try encoder.encode(report).write(to: URL(fileURLWithPath: arguments[2]), options: .atomic)
    try auditText(report.falsePositives).write(toFile: arguments[3], atomically: true, encoding: .utf8)
    print("Evaluated \(report.evaluations.count) queries over \(report.contactCount) contacts.")
}

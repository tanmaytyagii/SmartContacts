import Foundation

/// Finds short edit-distance matches among the normalized tokens in a snapshot.
public enum FuzzyMatcher {
    public static func search(_ query: String, in index: ContactSearchIndex) -> [FuzzyMatch] {
        let normalizedQuery = NameNormalizer.normalize(query)
        let queryCharacters = Array(normalizedQuery)
        guard queryCharacters.count >= 5, isLatinToken(normalizedQuery) else { return [] }
        let limit = queryCharacters.count < 8 ? 1 : 2

        var coveredIDs = Set<String>()
        var bestByID: [String: Candidate] = [:]
        for entry in index.entries {
            let id = entry.contact.id
            guard !coveredIDs.contains(id) else { continue }
            if ExactPartialMatcher.matchType(for: entry.normalizedName, query: normalizedQuery) != nil {
                coveredIDs.insert(id)
                bestByID.removeValue(forKey: id)
                continue
            }

            for token in entry.normalizedName.split(separator: " ") {
                guard abs(token.count - queryCharacters.count) <= limit,
                      isLatinToken(token),
                      let distance = boundedDistance(queryCharacters, Array(token), limit: limit),
                      distance > 0 else { continue }
                let match = FuzzyMatch(contact: entry.contact, matchedToken: String(token), editDistance: distance)
                let candidate = Candidate(match: match, normalizedName: entry.normalizedName)
                if let previous = bestByID[id], !candidate.precedes(previous) { continue }
                bestByID[id] = candidate
            }
        }
        return bestByID.values.sorted { $0.precedes($1) }.map(\.match)
    }

    private static func isLatinToken(_ text: some StringProtocol) -> Bool {
        text.range(
            of: #"\A(?:[\p{L}&&\p{sc=Latin}][\p{M}&&\p{scx=Latin}]*)+\z"#,
            options: .regularExpression
        ) != nil
    }

    // The caller has already checked that the lengths differ by at most the limit.
    private static func boundedDistance(_ query: [Character], _ token: [Character], limit: Int) -> Int? {
        let outside = limit + 1
        var previous = Array(repeating: outside, count: token.count + 1)
        var current = previous
        for column in 0...min(limit, token.count) {
            previous[column] = column
        }

        for (index, character) in query.enumerated() {
            let row = index + 1
            let first = max(1, row - limit)
            let last = min(token.count, row + limit)
            current[0] = row <= limit ? row : outside
            if first > 1 { current[first - 1] = outside }
            if last < token.count { current[last + 1] = outside }

            var minimum = current[0]
            for column in first...last {
                let substitution = previous[column - 1] + (character == token[column - 1] ? 0 : 1)
                let value = min(previous[column] + 1, current[column - 1] + 1, substitution)
                current[column] = value
                minimum = min(minimum, value)
            }
            guard minimum <= limit else { return nil }
            swap(&previous, &current)
        }

        let distance = previous[token.count]
        return distance <= limit ? distance : nil
    }

    private struct Candidate {
        let match: FuzzyMatch
        let normalizedName: String

        var order: (Int, String, String, String) {
            (match.editDistance, normalizedName, match.contact.id, match.matchedToken)
        }

        func precedes(_ other: Self) -> Bool {
            if order != other.order { return order < other.order }
            return match.contact.displayName.utf8.lexicographicallyPrecedes(other.match.contact.displayName.utf8)
        }
    }
}

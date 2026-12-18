import Foundation

/// Shared token eligibility, coverage, candidate identity and ordering for
/// the two edit-distance matchers.
enum FuzzyCandidateSearch {
    struct Token: Sendable {
        let text: String
        let characters: [Character]
    }

    struct Candidate {
        let contact: ContactRecord
        let normalizedName: String
        let token: String
        let distance: Int

        private var order: (Int, String, String, String) {
            (distance, normalizedName, contact.id, token)
        }

        func precedes(_ other: Self) -> Bool {
            if order != other.order { return order < other.order }
            return contact.displayName.utf8.lexicographicallyPrecedes(other.contact.displayName.utf8)
        }
    }

    private static func isLatinToken(_ text: some StringProtocol) -> Bool {
        text.range(
            of: #"\A(?:[\p{L}&&\p{sc=Latin}][\p{M}&&\p{scx=Latin}]*)+\z"#,
            options: .regularExpression
        ) != nil
    }

    static func prepareTokens(_ normalizedName: String) -> [Token] {
        normalizedName.split(separator: " ").compactMap { token in
            guard isLatinToken(token) else { return nil }
            return Token(text: String(token), characters: Array(token))
        }
    }

    static func search(
        _ normalizedQuery: String,
        in index: ContactSearchIndex,
        distance: ([Character], [Character], Int) -> Int?
    ) -> [Candidate] {
        let queryCharacters = Array(normalizedQuery)
        guard queryCharacters.count >= 5, isLatinToken(normalizedQuery) else { return [] }
        let limit = queryCharacters.count < 8 ? 1 : 2

        var coveredIDs = Set<String>()
        var bestByID: [String: Candidate] = [:]

        func consider(_ text: some StringProtocol, _ characters: [Character], entry: ContactSearchIndex.Entry) {
            guard let edits = distance(queryCharacters, characters, limit), edits > 0 else { return }
            let candidate = Candidate(contact: entry.contact, normalizedName: entry.normalizedName,
                                      token: String(text), distance: edits)
            if let previous = bestByID[entry.contact.id], !candidate.precedes(previous) { return }
            bestByID[entry.contact.id] = candidate
        }

        for (offset, entry) in index.entries.enumerated() {
            let id = entry.contact.id
            guard !coveredIDs.contains(id) else { continue }
            if ExactPartialMatcher.matchType(for: entry.normalizedName, query: normalizedQuery) != nil {
                coveredIDs.insert(id)
                bestByID.removeValue(forKey: id)
                continue
            }

            if let tokens = index.preparedFuzzyTokens?[offset] {
                for token in tokens where abs(token.characters.count - queryCharacters.count) <= limit {
                    consider(token.text, token.characters, entry: entry)
                }
            } else {
                for token in entry.normalizedName.split(separator: " ") {
                    guard abs(token.count - queryCharacters.count) <= limit, isLatinToken(token) else { continue }
                    consider(token, Array(token), entry: entry)
                }
            }
        }
        return bestByID.values.sorted { $0.precedes($1) }
    }
}

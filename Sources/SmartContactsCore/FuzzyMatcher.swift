/// Finds short edit-distance matches among the normalized tokens in a snapshot.
public enum FuzzyMatcher {
    public static func search(_ query: String, in index: ContactSearchIndex) -> [FuzzyMatch] {
        let normalizedQuery = NameNormalizer.normalize(query)
        return FuzzyCandidateSearch.search(normalizedQuery, in: index, distance: boundedDistance).map {
            FuzzyMatch(contact: $0.contact, matchedToken: $0.token, editDistance: $0.distance)
        }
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
}

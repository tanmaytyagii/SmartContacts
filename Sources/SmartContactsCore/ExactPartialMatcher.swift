/// Ranks exact and partial matches among records supplied by the caller.
public enum ExactPartialMatcher {
    /// Returns the strongest match per identifier, in descending match priority.
    public static func search(_ query: String, in contacts: [ContactRecord]) -> [SearchResult] {
        searchPrepared(query, in: contacts.lazy.map(ContactSearchIndex.Entry.init))
    }

    static func searchPrepared(
        _ query: String,
        in entries: some Sequence<ContactSearchIndex.Entry>
    ) -> [SearchResult] {
        searchNormalized(NameNormalizer.normalize(query), in: entries)
    }

    static func searchNormalized(
        _ normalizedQuery: String,
        in entries: some Sequence<ContactSearchIndex.Entry>
    ) -> [SearchResult] {
        guard !normalizedQuery.isEmpty else { return [] }

        let matches = entries.compactMap { entry -> RankedMatch? in
            guard let matchType = matchType(for: entry.normalizedName, query: normalizedQuery) else {
                return nil
            }
            return RankedMatch(
                normalizedName: entry.normalizedName,
                result: SearchResult(contact: entry.contact, matchType: matchType)
            )
        }.sorted { $0.precedes($1) }

        var returnedIDs = Set<String>()
        return matches.compactMap { match in
            returnedIDs.insert(match.result.contact.id).inserted ? match.result : nil
        }
    }

    static func matchType(for name: String, query: String) -> MatchType? {
        if name == query { return .exactFullName }

        let tokens = name.split(separator: " ")
        if tokens.contains(query[...]) { return .exactToken }
        if name.starts(with: query) || tokens.contains(where: { $0.starts(with: query) }) {
            return .tokenPrefix
        }
        return name.firstRange(of: query) == nil ? nil : .substring
    }

    private struct RankedMatch {
        let normalizedName: String
        let result: SearchResult

        var order: (Int, String, String) {
            (result.matchType.rawValue, normalizedName, result.contact.id)
        }

        func precedes(_ other: Self) -> Bool {
            if order != other.order { return order < other.order }

            // Identical keys and IDs can still arrive with different display spellings.
            return result.contact.displayName.utf8.lexicographicallyPrecedes(other.result.contact.displayName.utf8)
        }
    }
}

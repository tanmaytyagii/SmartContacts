/// Phonetic-key evidence for one normalized contact-name token.
public struct PhoneticMatch: Equatable, Sendable {
    public let contact: ContactRecord
    public let matchedToken: String
    /// The identical key produced by the eligible query and matched token.
    public let phoneticKey: String
}

/// Opt-in token-level phonetic retrieval from an immutable contact snapshot.
public enum PhoneticMatcher {
    public static func search(_ query: String, in index: ContactSearchIndex) -> [PhoneticMatch] {
        searchNormalized(NameNormalizer.normalize(query), in: index)
    }

    static func searchNormalized(_ normalizedQuery: String, in index: ContactSearchIndex,
                                 excluding knownCoveredIDs: Set<String>? = nil) -> [PhoneticMatch] {
        guard let queryKey = PhoneticEncoder.encodeNormalized(normalizedQuery) else { return [] }

        // Coverage by any record suppresses this identifier. Fuzzy and OSA
        // evidence remains independent from the phonetic retrieval stage.
        let coveredIDs = knownCoveredIDs ?? Set(index.entries.lazy.filter {
            ExactPartialMatcher.matchType(for: $0.normalizedName, query: normalizedQuery) != nil
        }.map { $0.contact.id })

        let matches = index.entries.compactMap { entry -> RankedMatch? in
            guard !coveredIDs.contains(entry.contact.id),
                  let token = entry.normalizedName.split(separator: " ").filter({
                      PhoneticEncoder.encodeNormalized($0) == queryKey
                  }).min() else { return nil }
            return RankedMatch(
                match: PhoneticMatch(contact: entry.contact, matchedToken: String(token),
                                     phoneticKey: queryKey),
                normalizedName: entry.normalizedName
            )
        }.sorted { $0.precedes($1) }

        var returnedIDs = Set<String>()
        return matches.compactMap { candidate in
            returnedIDs.insert(candidate.match.contact.id).inserted ? candidate.match : nil
        }
    }

    private struct RankedMatch {
        let match: PhoneticMatch
        let normalizedName: String

        func precedes(_ other: Self) -> Bool {
            let order = (normalizedName, match.contact.id, match.matchedToken)
            let otherOrder = (other.normalizedName, other.match.contact.id, other.match.matchedToken)
            if order != otherOrder { return order < otherOrder }
            return match.contact.displayName.utf8.lexicographicallyPrecedes(other.match.contact.displayName.utf8)
        }
    }
}

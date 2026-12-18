/// A candidate generated using Optimal String Alignment distance.
public struct OSAMatch: Equatable, Sendable {
    public let contact: ContactRecord
    public let matchedToken: String
    public let osaEditDistance: Int

    /// Mathematical similarity of the normalized query and matched token:
    /// 1 - OSA distance / max(query length, token length). The value is
    /// a mathematical distance-derived score, independent of match probability.
    public let normalizedSimilarity: Double

    let normalizationLength: Int

    init(candidate: FuzzyCandidateSearch.Candidate, queryLength: Int) {
        contact = candidate.contact
        matchedToken = candidate.token
        osaEditDistance = candidate.distance
        normalizationLength = max(queryLength, matchedToken.count)
        normalizedSimilarity = 1 - Double(osaEditDistance) / Double(normalizationLength)
    }
}

/// All deduplicated OSA-eligible candidates for one normalized query.
public struct OSACandidateSet: Equatable, Sendable {
    public let normalizedQueryLength: Int
    public let candidates: [OSAMatch]

    init(normalizedQueryLength: Int, candidates: [OSAMatch]) {
        self.normalizedQueryLength = normalizedQueryLength
        self.candidates = candidates
    }
}

/// Opt-in OSA matching over the same immutable snapshot as FuzzyMatcher.
public enum OSAMatcher {
    public static func search(_ query: String, in index: ContactSearchIndex) -> OSACandidateSet {
        searchNormalized(NameNormalizer.normalize(query), in: index)
    }

    static func searchNormalized(_ normalizedQuery: String, in index: ContactSearchIndex,
                                 excluding coveredIDs: Set<String>? = nil) -> OSACandidateSet {
        let length = normalizedQuery.count
        let candidates = FuzzyCandidateSearch.search(normalizedQuery, in: index, excluding: coveredIDs,
                                                      distance: OptimalStringAlignment.distance)
        return OSACandidateSet(normalizedQueryLength: length, candidates: candidates.map {
            OSAMatch(candidate: $0, queryLength: length)
        })
    }
}

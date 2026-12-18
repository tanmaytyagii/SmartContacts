/// Coordinates the existing search stages over one immutable snapshot.
public enum SearchEngine {
    public static func search(_ query: String, in index: ContactSearchIndex) -> UnifiedSearchResponse {
        SearchRanker.rank(retrieve(query, in: index))
    }

    /// Preserves the raw candidate union in stage order for ranking or review.
    public static func retrieve(_ query: String, in index: ContactSearchIndex) -> UnifiedSearchCandidates {
        let normalized = NameNormalizer.normalize(query)
        guard !normalized.isEmpty else {
            return UnifiedSearchCandidates(normalizedQuery: normalized, candidates: [])
        }

        let direct = ExactPartialMatcher.searchNormalized(normalized, in: index.entries)
        let covered = Set(direct.map(\.contact.id))
        // OSA includes the same edit operations as Levenshtein plus adjacent
        // transpositions, with the same token eligibility and distance budgets.
        let osa = OSAMatcher.searchNormalized(normalized, in: index, excluding: covered)
        let preferredIDs = Set(OSAAmbiguityAssessment.assess(osa).preferred.map(\.contact.id))
        let phonetic = PhoneticMatcher.searchNormalized(normalized, in: index, excluding: covered)
        let transliteration = TransliterationMatcher.searchNormalized(normalized, in: index, excluding: covered)

        var candidates: [UnifiedSearchCandidate] = []
        var positions: [String: Int] = [:]

        func merge(_ contact: ContactRecord, evidence update: (inout UnifiedSearchEvidence) -> Void) {
            if let position = positions[contact.id] {
                update(&candidates[position].evidence)
            } else {
                var evidence = UnifiedSearchEvidence()
                update(&evidence)
                positions[contact.id] = candidates.count
                candidates.append(UnifiedSearchCandidate(contact: contact, evidence: evidence))
            }
        }

        for match in direct {
            merge(match.contact) { $0.exactPartial = match }
        }
        for match in osa.candidates {
            let preference: OSACandidatePreference = preferredIDs.contains(match.contact.id) ? .preferred : .additional
            merge(match.contact) { $0.osa = UnifiedOSAEvidence(match: match, preference: preference) }
        }
        for match in phonetic {
            merge(match.contact) { $0.phonetic = match }
        }
        for match in transliteration {
            merge(match.contact) { $0.transliteration = match }
        }
        return UnifiedSearchCandidates(normalizedQuery: normalized, candidates: candidates)
    }
}

/// Evidence for one cross-script aligned token pair.
public struct TransliterationEvidence: Equatable, Sendable {
    public let queryToken: String
    public let contactToken: String
    public let queryScript: TransliterationScript
    public let contactScript: TransliterationScript
    public let latinKey: String
    /// Adjustments to the Devanagari token's written key.
    public let adjustments: [TransliterationAdjustment]
}

public struct TransliterationMatch: Equatable, Sendable {
    public let contact: ContactRecord
    public let matchedTokens: [String]
    public let evidence: [TransliterationEvidence]
}

/// Opt-in cross-script retrieval over contiguous whole-name token windows.
public enum TransliterationMatcher {
    public static func search(_ query: String, in index: ContactSearchIndex) -> [TransliterationMatch] {
        searchNormalized(NameNormalizer.normalize(query), in: index)
    }

    static func searchNormalized(_ normalizedQuery: String, in index: ContactSearchIndex,
                                 excluding knownCoveredIDs: Set<String>? = nil) -> [TransliterationMatch] {
        let words = normalizedQuery.split(separator: " ").map(String.init)
        let queryTokens = words.compactMap { TransliterationEngine.keys(normalizedToken: $0) }
        guard !words.isEmpty, queryTokens.count == words.count else { return [] }

        // Direct coverage by any record suppresses the stable ID. Other
        // retrieval stages, including fuzzy and phonetic, remain independent.
        let coveredIDs = knownCoveredIDs ?? Set(index.entries.lazy.filter {
            ExactPartialMatcher.matchType(for: $0.normalizedName, query: normalizedQuery) != nil
        }.map { $0.contact.id })

        let matches = index.entries.compactMap { entry -> RankedMatch? in
            guard !coveredIDs.contains(entry.contact.id) else { return nil }
            let tokens = entry.normalizedName.split(separator: " ").map(String.init)
            guard tokens.count >= queryTokens.count else { return nil }
            let prepared = tokens.map { TransliterationEngine.keys(normalizedToken: $0) }
            var best: RankedMatch?
            for start in 0...(tokens.count - queryTokens.count) {
                guard let evidence = alignedEvidence(queryTokens, contact: prepared, start: start) else { continue }
                let candidate = RankedMatch(
                    match: TransliterationMatch(contact: entry.contact,
                        matchedTokens: Array(tokens[start..<(start + queryTokens.count)]), evidence: evidence),
                    normalizedName: entry.normalizedName,
                    start: start
                )
                if let previous = best, !candidate.precedes(previous) { continue }
                best = candidate
            }
            return best
        }.sorted { $0.precedes($1) }

        var returnedIDs = Set<String>()
        return matches.compactMap { candidate in
            returnedIDs.insert(candidate.match.contact.id).inserted ? candidate.match : nil
        }
    }

    private static func alignedEvidence(
        _ query: [TransliterationToken],
        contact: [TransliterationToken?],
        start: Int
    ) -> [TransliterationEvidence]? {
        var evidence: [TransliterationEvidence] = []
        for (offset, q) in query.enumerated() {
            guard let c = contact[start + offset] else { return nil }
            if q.script == c.script {
                guard q.normalizedToken == c.normalizedToken else { return nil }
                continue
            }

            let devanagari = q.script == .devanagari ? q : c
            let latin = q.script == .latin ? q : c
            guard let key = devanagari.keys.first(where: { $0.value == latin.literalKey }) else { return nil }
            evidence.append(TransliterationEvidence(queryToken: q.normalizedToken, contactToken: c.normalizedToken,
                queryScript: q.script, contactScript: c.script, latinKey: key.value, adjustments: key.adjustments))
        }
        return evidence.isEmpty ? nil : evidence
    }

    private struct RankedMatch {
        let match: TransliterationMatch
        let normalizedName: String
        let start: Int

        private var order: (Int, String, String, Int) {
            (match.evidence.reduce(0) { $0 + $1.adjustments.count }, normalizedName, match.contact.id, start)
        }

        func precedes(_ other: Self) -> Bool {
            if order != other.order { return order < other.order }
            return match.contact.displayName.utf8.lexicographicallyPrecedes(other.match.contact.displayName.utf8)
        }
    }
}

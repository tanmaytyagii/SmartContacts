/// Deterministic evidence ordering and conservative primary presentation.
public enum SearchRanker {
    public static func rank(_ candidates: UnifiedSearchCandidates) -> UnifiedSearchResponse {
        let ordered = candidates.candidates.map {
            evaluate($0, query: candidates.normalizedQuery)
        }.sorted { $0.precedes($1) }
        guard let first = ordered.first else {
            return UnifiedSearchResponse(primary: [], additional: [])
        }

        let strongest = ordered.prefix { $0.signal == first.signal }
        let canPresent: Bool
        switch first.result.reason {
        case .exactFullName, .exactToken:
            canPresent = true
        case .tokenPrefix:
            canPresent = candidates.normalizedQuery.count >= 3
        case .substring:
            canPresent = candidates.normalizedQuery.count >= 4
        case .transliterationFullName, .transliterationTokenWindow,
             .phoneticAndOSA, .phonetic, .osaPreferred:
            canPresent = Set(strongest.map(\.matchedSpelling)).count == 1
        case .osaAdditional:
            canPresent = false
        }
        let primaryCount = canPresent ? strongest.count : 0
        return UnifiedSearchResponse(primary: ordered.prefix(primaryCount).map(\.result),
                                     additional: ordered.dropFirst(primaryCount).map(\.result))
    }

    // Lexicographic evidence, not an additive score. Only comparable
    // signals within the category are used; neutral values stay zero.
    private struct Signal: Equatable {
        let reason: SearchRankReason
        var partialCoverage = 0
        var adjustments = 0
        var similarity = 0.0
        var distance = 0
        var lengthDifference = 0
        var additionalOSA = 0

        var order: (Int, Int, Int, Int, Int, Double) {
            (reason.rawValue, partialCoverage, adjustments, distance, lengthDifference, -similarity)
        }
    }

    private struct Ranked {
        let result: UnifiedSearchResult
        let signal: Signal
        let normalizedName: String
        let matchedSpelling: String

        func precedes(_ other: Self) -> Bool {
            if signal.order != other.signal.order { return signal.order < other.signal.order }
            if signal.additionalOSA != other.signal.additionalOSA { return signal.additionalOSA < other.signal.additionalOSA }
            let lhs = (normalizedName, result.contact.id)
            let rhs = (other.normalizedName, other.result.contact.id)
            if lhs != rhs { return lhs < rhs }
            return result.contact.displayName.utf8.lexicographicallyPrecedes(other.result.contact.displayName.utf8)
        }
    }

    private static func evaluate(_ candidate: UnifiedSearchCandidate, query: String) -> Ranked {
        let evidence = candidate.evidence
        let contact: ContactRecord
        let spelling: String
        var signal: Signal

        if let direct = evidence.exactPartial {
            contact = direct.contact
            let name = NameNormalizer.normalize(contact.displayName)
            switch direct.matchType {
            case .exactFullName: signal = Signal(reason: .exactFullName)
            case .exactToken: signal = Signal(reason: .exactToken)
            case .tokenPrefix:
                signal = Signal(reason: .tokenPrefix, partialCoverage: name.starts(with: query) ? 0 : 1)
            case .substring: signal = Signal(reason: .substring)
            }
            spelling = name
        } else if let cross = evidence.transliteration {
            contact = cross.contact
            spelling = cross.matchedTokens.joined(separator: " ")
            let full = NameNormalizer.normalize(contact.displayName) == spelling
            signal = Signal(reason: full ? .transliterationFullName : .transliterationTokenWindow,
                            adjustments: cross.evidence.reduce(0) { $0 + $1.adjustments.count })
        } else if let phonetic = evidence.phonetic {
            spelling = phonetic.matchedToken
            if let osa = evidence.osa, osa.match.matchedToken == spelling {
                contact = osa.match.contact
                signal = approximateSignal(.phoneticAndOSA, osa: osa, queryLength: query.count)
            } else {
                contact = phonetic.contact
                signal = Signal(reason: .phonetic,
                                partialCoverage: NameNormalizer.normalize(contact.displayName) == spelling ? 0 : 1)
            }
        } else if let osa = evidence.osa {
            contact = osa.match.contact
            spelling = osa.match.matchedToken
            signal = approximateSignal(osa.preference == .preferred ? .osaPreferred : .osaAdditional, osa: osa, queryLength: query.count)
        } else {
            preconditionFailure("A unified candidate must contain matching evidence")
        }

        return Ranked(result: UnifiedSearchResult(contact: contact, evidence: evidence, reason: signal.reason),
                      signal: signal, normalizedName: NameNormalizer.normalize(contact.displayName),
                      matchedSpelling: spelling)
    }

    private static func approximateSignal(_ reason: SearchRankReason, osa: UnifiedOSAEvidence, queryLength: Int) -> Signal {
        Signal(reason: reason,
               partialCoverage: NameNormalizer.normalize(osa.match.contact.displayName) == osa.match.matchedToken ? 0 : 1,
               similarity: osa.match.normalizedSimilarity,
               distance: osa.match.osaEditDistance,
               lengthDifference: abs(osa.match.matchedToken.count - queryLength),
               additionalOSA: osa.preference == .additional ? 1 : 0)
    }
}

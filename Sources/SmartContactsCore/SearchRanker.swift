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
        let evidence = first.result.evidence
        let sameSpelling = Set(strongest.map(\.matchedSpelling)).count == 1
        let canPresent: Bool
        switch first.result.reason {
        case .exactFullName, .exactToken:
            canPresent = true
        case .tokenPrefix, .substring:
            let minimum = first.result.reason == .tokenPrefix ? 3 : 4
            // A partial spelling may be intentional autocomplete or an
            // accidental typing error. Keep both interpretations accessible.
            let competingEdit = ordered.contains {
                guard let osa = $0.result.evidence.osa else { return false }
                return hasStructuredEdit(osa.match, query: candidates.normalizedQuery)
            }
            canPresent = candidates.normalizedQuery.count >= minimum && !competingEdit
        case .transliterationFullName, .transliterationTokenWindow, .phoneticAndOSA:
            canPresent = sameSpelling
        case .phonetic:
            let competingSpelling = ordered.contains {
                guard let winner = evidence.phonetic, let other = $0.result.evidence.phonetic else { return false }
                return winner.phoneticKey == other.phoneticKey && winner.matchedToken != other.matchedToken
            }
            canPresent = sameSpelling && !competingSpelling
        case .osaPreferred:
            // An edit-structure tie-break changes presentation order. It
            // does not establish which equally close spelling was intended.
            let competingSpelling = ordered.contains {
                guard let winner = evidence.osa, let other = $0.result.evidence.osa else { return false }
                return winner.match.osaEditDistance == other.match.osaEditDistance &&
                    winner.match.matchedToken != other.match.matchedToken
            }
            canPresent = sameSpelling && !competingSpelling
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
        var distance = 0
        var editStructure = 1
        var additionalOSA = 0

        var order: (Int, Int, Int, Int, Int, Int) {
            (reason.rawValue, partialCoverage, adjustments, distance, editStructure, additionalOSA)
        }
    }

    private struct Ranked {
        let result: UnifiedSearchResult
        let signal: Signal
        let normalizedName: String
        let matchedSpelling: String

        func precedes(_ other: Self) -> Bool {
            if signal.order != other.signal.order { return signal.order < other.signal.order }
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
                signal = approximateSignal(.phoneticAndOSA, osa: osa, query: query)
            } else {
                contact = phonetic.contact
                signal = Signal(reason: .phonetic,
                                partialCoverage: NameNormalizer.normalize(contact.displayName) == spelling ? 0 : 1)
            }
        } else if let osa = evidence.osa {
            contact = osa.match.contact
            spelling = osa.match.matchedToken
            signal = approximateSignal(osa.preference == .preferred ? .osaPreferred : .osaAdditional, osa: osa, query: query)
        } else {
            preconditionFailure("A unified candidate must contain matching evidence")
        }

        return Ranked(result: UnifiedSearchResult(contact: contact, evidence: evidence, reason: signal.reason),
                      signal: signal, normalizedName: NameNormalizer.normalize(contact.displayName),
                      matchedSpelling: spelling)
    }

    private static func approximateSignal(_ reason: SearchRankReason, osa: UnifiedOSAEvidence, query: String) -> Signal {
        Signal(reason: reason,
               partialCoverage: NameNormalizer.normalize(osa.match.contact.displayName) == osa.match.matchedToken ? 0 : 1,
               distance: osa.match.osaEditDistance,
               editStructure: hasStructuredEdit(osa.match, query: query) ? 0 : 1,
               additionalOSA: osa.preference == .additional ? 1 : 0)
    }

    /// Classifies existing distance-one evidence. Adjacent swaps and extra
    /// trailing or repeated query characters are plausible typing errors.
    /// Generic equal-distance edits remain tied before identity ordering.
    private static func hasStructuredEdit(_ match: OSAMatch, query: String) -> Bool {
        guard match.osaEditDistance == 1 else { return false }
        let queryCharacters = Array(query)
        let token = Array(match.matchedToken)
        if queryCharacters.count == token.count {
            let differences = queryCharacters.indices.filter { queryCharacters[$0] != token[$0] }
            return differences.count == 2 && differences[1] == differences[0] + 1 &&
                queryCharacters[differences[0]] == token[differences[1]] &&
                queryCharacters[differences[1]] == token[differences[0]]
        }
        guard queryCharacters.count == token.count + 1 else { return false }
        if queryCharacters.dropLast().elementsEqual(token) { return true }
        return queryCharacters.indices.dropFirst().contains { index in
            queryCharacters[index] == queryCharacters[index - 1] &&
                queryCharacters[..<index].elementsEqual(token.prefix(index)) &&
                queryCharacters[(index + 1)...].elementsEqual(token.dropFirst(index))
        }
    }
}

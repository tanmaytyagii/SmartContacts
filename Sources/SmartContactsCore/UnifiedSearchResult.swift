/// The conservative ambiguity assessment attached to an OSA candidate.
public enum OSACandidatePreference: String, Equatable, Sendable {
    case preferred
    case additional
}

public struct UnifiedOSAEvidence: Equatable, Sendable {
    public let match: OSAMatch
    public let preference: OSACandidatePreference
}

/// Original results from independent matching stages, merged by identifier.
/// OSA provides fuzzy edit evidence; Levenshtein is available separately.
public struct UnifiedSearchEvidence: Equatable, Sendable {
    public internal(set) var exactPartial: SearchResult?
    public internal(set) var osa: UnifiedOSAEvidence?
    public internal(set) var phonetic: PhoneticMatch?
    public internal(set) var transliteration: TransliterationMatch?
}

/// An unranked candidate. Each evidence value retains its source record.
public struct UnifiedSearchCandidate: Identifiable, Equatable, Sendable {
    public let contact: ContactRecord
    public internal(set) var evidence: UnifiedSearchEvidence
    public var id: String { contact.id }
}

public struct UnifiedSearchCandidates: Equatable, Sendable {
    public let normalizedQuery: String
    public let candidates: [UnifiedSearchCandidate]
}

/// Explainable ordinal ordering, from stronger to weaker evidence categories.
public enum SearchRankReason: Int, Equatable, Sendable {
    case exactFullName
    case exactToken
    case transliterationFullName
    case transliterationTokenWindow
    case tokenPrefix
    case substring
    case phoneticAndOSA
    case phonetic
    case osaPreferred
    case osaAdditional
}

/// A ranked candidate whose display record comes from its winning evidence.
public struct UnifiedSearchResult: Identifiable, Equatable, Sendable {
    public let contact: ContactRecord
    public let evidence: UnifiedSearchEvidence
    public let reason: SearchRankReason
    public var id: String { contact.id }
}

public struct UnifiedSearchResponse: Equatable, Sendable {
    public let primary: [UnifiedSearchResult]
    public let additional: [UnifiedSearchResult]

    /// All eligible candidates, including those deferred by the primary policy.
    public var combined: [UnifiedSearchResult] { primary + additional }
}

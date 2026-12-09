/// Ordinal match priority, from strongest to weakest.
public enum MatchType: Int, Sendable {
    case exactFullName
    case exactToken
    case tokenPrefix
    case substring
}

public struct SearchResult: Equatable, Sendable {
    public let contact: ContactRecord
    public let matchType: MatchType

    public init(contact: ContactRecord, matchType: MatchType) {
        self.contact = contact
        self.matchType = matchType
    }
}

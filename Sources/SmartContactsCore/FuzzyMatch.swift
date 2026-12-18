/// A Levenshtein fuzzy match for one normalized name token.
public struct FuzzyMatch: Equatable, Sendable {
    public let contact: ContactRecord
    public let matchedToken: String
    public let editDistance: Int

    public init(contact: ContactRecord, matchedToken: String, editDistance: Int) {
        self.contact = contact
        self.matchedToken = matchedToken
        self.editDistance = editDistance
    }
}

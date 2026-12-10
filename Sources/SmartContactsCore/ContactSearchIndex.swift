/// An immutable in-memory snapshot for searching the same contacts repeatedly.
public struct ContactSearchIndex: Sendable {
    private let entries: [Entry]

    public init(contacts: [ContactRecord]) {
        entries = contacts.map(Entry.init)
    }

    /// Returns the strongest match per identifier using the original records.
    public func search(_ query: String) -> [SearchResult] {
        ExactPartialMatcher.searchPrepared(query, in: entries)
    }

    struct Entry: Sendable {
        let contact: ContactRecord
        let normalizedName: String

        init(_ contact: ContactRecord) {
            self.contact = contact
            normalizedName = NameNormalizer.normalize(contact.displayName)
        }
    }
}

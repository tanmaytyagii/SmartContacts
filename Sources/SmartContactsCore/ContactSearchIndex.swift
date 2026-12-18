/// An immutable in-memory snapshot for searching the same contacts repeatedly.
public struct ContactSearchIndex: Sendable {
    let entries: [Entry]
    let preparedFuzzyTokens: [[FuzzyCandidateSearch.Token]]?

    public init(contacts: [ContactRecord]) {
        self.init(contacts: contacts, prepareFuzzyTokens: false)
    }

    /// Optionally prepares Latin tokens and Character arrays once for both
    /// fuzzy algorithms. Exact/partial search and contact identity are unchanged.
    public init(contacts: [ContactRecord], prepareFuzzyTokens: Bool) {
        entries = contacts.map(Entry.init)
        preparedFuzzyTokens = prepareFuzzyTokens ? entries.map {
            FuzzyCandidateSearch.prepareTokens($0.normalizedName)
        } : nil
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

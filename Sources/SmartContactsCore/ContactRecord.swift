/// An app-supplied contact identifier paired with its original display name.
public struct ContactRecord: Identifiable, Equatable, Sendable {
    /// The caller supplies an identifier that stays stable across searches.
    public let id: String
    public let displayName: String

    public init(id: String, displayName: String) {
        self.id = id
        self.displayName = displayName
    }
}

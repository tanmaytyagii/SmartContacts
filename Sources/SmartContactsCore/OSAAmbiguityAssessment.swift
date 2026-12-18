/// Classification of a complete OSA candidate set using the conservative
/// Phase 2B similarity and ambiguity rules. Both groups retain contact identity
/// and matching evidence for a future search ranker.
public struct OSAAmbiguityAssessment: Equatable, Sendable {
    public let preferred: [OSAMatch]
    public let additional: [OSAMatch]

    /// Preferred candidates first, followed by every additional candidate in
    /// its original OSA order. No candidate appears in both groups.
    public var combined: [OSAMatch] { preferred + additional }

    public static func assess(_ result: OSACandidateSet) -> Self {
        // Use the exact integer equivalent of similarity >= 0.80.
        var preferred = result.candidates.enumerated().filter {
            5 * $0.element.osaEditDistance <= $0.element.normalizationLength
        }.sorted {
            let a = $0.element
            let b = $1.element
            let lhs = a.osaEditDistance * b.normalizationLength
            let rhs = b.osaEditDistance * a.normalizationLength
            return lhs == rhs ? $0.offset < $1.offset : lhs < rhs
        }.map(\.element)

        let distinctTokens = Set(preferred.map(\.matchedToken)).count
        if distinctTokens > 1,
           result.normalizedQueryLength <= 7 || preferred.allSatisfy({ $0.osaEditDistance == 2 }) {
            preferred = []
        }

        let preferredIDs = Set(preferred.map(\.contact.id))
        let additional = result.candidates.filter { !preferredIDs.contains($0.contact.id) }
        return Self(preferred: preferred, additional: additional)
    }
}

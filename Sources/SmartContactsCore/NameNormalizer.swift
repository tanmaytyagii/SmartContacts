import Foundation

/// Derives a search key from a name supplied by the caller.
public enum NameNormalizer {
    /// Returns a normalized key. Retain the supplied name separately for display.
    public static func normalize(_ name: String) -> String {
        let decomposedName = name.precomposedStringWithCanonicalMapping
            .lowercased()
            .decomposedStringWithCanonicalMapping

        // Remove only Latin diacritic marks immediately following a Latin base.
        let foldedName = decomposedName.replacingOccurrences(
            of: #"(\p{sc=Latin})[\p{M}&&\p{Diacritic}&&\p{scx=Latin}]+"#,
            with: "$1",
            options: .regularExpression
        )

        let words = foldedName.unicodeScalars.split { scalar in
            scalar.properties.isWhitespace || CharacterSet.punctuationCharacters.contains(scalar)
        }

        return words.map(String.init)
            .joined(separator: " ")
            .precomposedStringWithCanonicalMapping
    }

    static func isLatinToken(_ text: some StringProtocol) -> Bool {
        text.range(
            of: #"\A(?:[\p{L}&&\p{sc=Latin}][\p{M}&&\p{scx=Latin}]*)+\z"#,
            options: .regularExpression
        ) != nil
    }
}

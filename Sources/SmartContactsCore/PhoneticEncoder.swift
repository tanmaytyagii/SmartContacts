/// Conservative spelling-equivalence keys for Latin-script Indian names.
///
/// A key is matching evidence for candidate retrieval. Multiple distinct
/// contact identities may share a key.
public enum PhoneticEncoder {
    private static let longVowels: [Character: Character] = [
        "a": "a", "e": "i", "i": "i", "o": "u", "u": "u"
    ]

    /// Normalizes a single token and returns its phonetic key, when eligible.
    /// Tokens and resulting keys must contain at least four Swift Characters.
    public static func encode(_ token: String) -> String? {
        encodeNormalized(NameNormalizer.normalize(token))
    }

    static func encodeNormalized(_ token: some StringProtocol) -> String? {
        let characters = Array(token)
        guard characters.count >= 4, NameNormalizer.isLatinToken(token) else { return nil }

        var key: [Character] = []
        key.reserveCapacity(characters.count)
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if let vowel = longVowels[character] {
                var end = index + 1
                while end < characters.count, characters[end] == character {
                    end += 1
                }
                key.append(end - index >= 2 ? vowel : character)
                index = end
            } else {
                key.append(character == "w" ? "v" : character)
                index += 1
            }
        }

        // The conventional terminal spellings ay and ai share a key.
        if key.count >= 2, key[key.count - 2] == "a", key.last == "y" {
            key[key.count - 1] = "i"
        }
        guard key.count >= 4 else { return nil }
        return String(key)
    }
}

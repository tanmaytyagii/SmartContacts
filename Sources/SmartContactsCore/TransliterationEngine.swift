import Foundation

public enum TransliterationScript: String, Equatable, Sendable {
    case latin
    case devanagari
}

/// Source-specific spelling adjustments used to derive a Latin search key.
public enum TransliterationAdjustment: String, Equatable, Sendable {
    case shortenedAA
    case shortenedEE
    case shortenedOO
    case omittedFinalSchwa
    case omittedMedialSchwa
}

public struct TransliterationKey: Equatable, Sendable {
    public let value: String
    public let adjustments: [TransliterationAdjustment]
}

/// Original normalized token and separate Latin search representations.
public struct TransliterationToken: Equatable, Sendable {
    public let normalizedToken: String
    public let script: TransliterationScript
    public let literalKey: String
    public let keys: [TransliterationKey]
}

/// Bounded orthographic retrieval keys for Latin and Hindi Devanagari.
///
/// The literal key retains written vowel lengths and inherent vowels.
/// Additional keys represent limited conventional Romanization spellings.
/// This is a text retrieval representation, not a pronunciation or identity
/// inference system.
public enum TransliterationEngine {
    public static func keys(for token: String) -> TransliterationToken? {
        keys(normalizedToken: NameNormalizer.normalize(token))
    }

    static func keys(normalizedToken token: String) -> TransliterationToken? {
        if NameNormalizer.isLatinToken(token) {
            return TransliterationToken(normalizedToken: token, script: .latin,
                literalKey: token, keys: [TransliterationKey(value: token, adjustments: [])])
        }
        guard !token.isEmpty, token.unicodeScalars.allSatisfy({
            (0x0900...0x097F).contains($0.value) || isJoiner($0)
        }), let units = parse(token) else { return nil }

        let final = units.last?.inherent == true && units.last?.suffix.isEmpty == true
            && units.dropLast().contains { $0.vowel != nil } ? units.count - 1 : nil

        var medial: Int?
        var earlierVowel = false
        var vowelMask = 0
        for (index, unit) in units.enumerated() {
            if index > 0, index + 1 < units.count, earlierVowel,
               unit.inherent, unit.suffix.isEmpty,
               !units[index + 1].consonant.isEmpty,
               units[index + 1].vowel != nil, !units[index + 1].inherent {
                medial = index
            }
            if let vowel = unit.vowel {
                earlierVowel = true
                vowelMask |= vowel.lengthBit
            }
        }

        let literal = render(units, mask: 0, omittedFinal: nil, omittedMedial: nil)
        var best: [String: TransliterationKey] = [:]
        // At most eight masks times two final and two medial possibilities.
        for mask in 0...7 where mask & vowelMask == mask {
            let baseAdjustments = Vowel.lengthAdjustments(mask)
            for omitFinal in final == nil ? [false] : [false, true] {
                for omitMedial in medial == nil ? [false] : [false, true] {
                    var adjustments = baseAdjustments
                    if omitFinal { adjustments.append(.omittedFinalSchwa) }
                    if omitMedial { adjustments.append(.omittedMedialSchwa) }
                    let value = render(units, mask: mask, omittedFinal: omitFinal ? final : nil,
                                       omittedMedial: omitMedial ? medial : nil)
                    if let previous = best[value], previous.adjustments.count <= adjustments.count { continue }
                    best[value] = TransliterationKey(value: value, adjustments: adjustments)
                }
            }
        }
        let keys = best.values.sorted {
            ($0.adjustments.count, $0.value) < ($1.adjustments.count, $1.value)
        }
        return TransliterationToken(normalizedToken: token, script: .devanagari, literalKey: literal, keys: keys)
    }

    private enum Vowel: String {
        case a, aa, i, ee, u, oo, ri, e, ai, o, au

        var lengthBit: Int {
            switch self {
            case .aa: return 1
            case .ee: return 2
            case .oo: return 4
            default: return 0
            }
        }

        func spelling(mask: Int) -> String {
            guard mask & lengthBit != 0 else { return rawValue }
            switch self {
            case .aa: return "a"
            case .ee: return "i"
            case .oo: return "u"
            default: return rawValue
            }
        }

        static func lengthAdjustments(_ mask: Int) -> [TransliterationAdjustment] {
            var result: [TransliterationAdjustment] = []
            if mask & 1 != 0 { result.append(.shortenedAA) }
            if mask & 2 != 0 { result.append(.shortenedEE) }
            if mask & 4 != 0 { result.append(.shortenedOO) }
            return result
        }
    }

    private struct Unit {
        let consonant: String
        let vowel: Vowel?
        let inherent: Bool
        let suffix: String
    }

    private static let consonants: [Unicode.Scalar: String] = [
        "क": "k", "ख": "kh", "ग": "g", "घ": "gh", "ङ": "n",
        "च": "ch", "छ": "chh", "ज": "j", "झ": "jh", "ञ": "n",
        "ट": "t", "ठ": "th", "ड": "d", "ढ": "dh", "ण": "n",
        "त": "t", "थ": "th", "द": "d", "ध": "dh", "न": "n",
        "प": "p", "फ": "ph", "ब": "b", "भ": "bh", "म": "m",
        "य": "y", "र": "r", "ल": "l", "व": "v", "श": "sh",
        "ष": "sh", "स": "s", "ह": "h", "ळ": "l"
    ]
    private static let nuktaConsonants: [Unicode.Scalar: String] = [
        "क": "q", "ख": "x", "ज": "z", "ड": "r", "ढ": "rh", "फ": "f"
    ]
    private static let independentVowels: [Unicode.Scalar: Vowel] = [
        "अ": .a, "आ": .aa, "इ": .i, "ई": .ee, "उ": .u, "ऊ": .oo,
        "ऋ": .ri, "ए": .e, "ऐ": .ai, "ओ": .o, "औ": .au
    ]
    private static let vowelSigns: [Unicode.Scalar: Vowel] = [
        "ा": .aa, "ि": .i, "ी": .ee, "ु": .u, "ू": .oo, "ृ": .ri,
        "े": .e, "ै": .ai, "ो": .o, "ौ": .au
    ]
    private static let labials: Set<Unicode.Scalar> = ["प", "फ", "ब", "भ", "म"]

    private static func isJoiner(_ scalar: Unicode.Scalar) -> Bool {
        scalar.value == 0x200C || scalar.value == 0x200D
    }

    private static func parse(_ token: String) -> [Unit]? {
        // Canonical decomposition makes precomposed and explicitly written
        // nukta characters follow the same parser path.
        let scalars = Array(token.decomposedStringWithCanonicalMapping.unicodeScalars)
        var units: [Unit] = []
        var index = 0
        while index < scalars.count {
            let scalar = scalars[index]
            index += 1
            var consonant = ""
            var vowel: Vowel?
            var inherent = false

            if let independent = independentVowels[scalar] {
                vowel = independent
            } else if let base = consonants[scalar] {
                consonant = base
                if index < scalars.count, scalars[index] == "़" {
                    guard let extended = nuktaConsonants[scalar] else { return nil }
                    consonant = extended
                    index += 1
                } else if scalar == "ज", index < scalars.count, scalars[index] == "्" {
                    // Conventional Hindi spelling of the ज्ञ conjunct.
                    var next = index + 1
                    if next < scalars.count, isJoiner(scalars[next]) { next += 1 }
                    if next < scalars.count, scalars[next] == "ञ" {
                        consonant = "gy"
                        index = next + 1
                    }
                }

                if index < scalars.count, scalars[index] == "्" {
                    index += 1
                    if index < scalars.count, isJoiner(scalars[index]) {
                        index += 1
                        guard index < scalars.count, consonants[scalars[index]] != nil else { return nil }
                    }
                    if index < scalars.count, consonants[scalars[index]] == nil { return nil }
                } else if index < scalars.count, let sign = vowelSigns[scalars[index]] {
                    vowel = sign
                    index += 1
                } else {
                    vowel = .a
                    inherent = true
                }
            } else {
                return nil
            }

            var suffix = ""
            if index < scalars.count, ["ं", "ँ", "ः"].contains(scalars[index]) {
                guard vowel != nil else { return nil }
                let mark = scalars[index]
                index += 1
                if mark == "ः" {
                    suffix = "h"
                } else {
                    suffix = index < scalars.count && labials.contains(scalars[index]) ? "m" : "n"
                }
            }
            units.append(Unit(consonant: consonant, vowel: vowel, inherent: inherent, suffix: suffix))
        }
        return units.isEmpty ? nil : units
    }

    private static func render(_ units: [Unit], mask: Int, omittedFinal: Int?, omittedMedial: Int?) -> String {
        var result = ""
        for (index, unit) in units.enumerated() {
            result += unit.consonant
            if index != omittedFinal, index != omittedMedial, let vowel = unit.vowel {
                result += vowel.spelling(mask: mask)
            }
            result += unit.suffix
        }
        return result
    }
}

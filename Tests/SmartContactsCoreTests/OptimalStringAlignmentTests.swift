import SmartContactsCore
import Testing

struct OptimalStringAlignmentTests {
    @Test func eachEditingOperationCostsOne() {
        #expect(OptimalStringAlignment.distance("rahul", "rahxul", maximumDistance: 1) == 1)
        #expect(OptimalStringAlignment.distance("rahul", "rhul", maximumDistance: 1) == 1)
        #expect(OptimalStringAlignment.distance("rahul", "rahil", maximumDistance: 1) == 1)
        #expect(OptimalStringAlignment.distance("raijv", "rajiv", maximumDistance: 1) == 1)
    }

    @Test func boundedDistanceHandlesMultipleEditsAndBoundaryValues() {
        #expect(OptimalStringAlignment.distance("abcdefgh", "abcxefgi", maximumDistance: 2) == 2)
        #expect(OptimalStringAlignment.distance("abcdefgh", "abcxefgi", maximumDistance: 1) == nil)
        #expect(OptimalStringAlignment.distance("abcdefgh", "abcxefij", maximumDistance: 2) == nil)
        #expect(OptimalStringAlignment.distance("abc", "abc", maximumDistance: 0) == 0)
        #expect(OptimalStringAlignment.distance("abc", "abd", maximumDistance: 0) == nil)
        #expect(OptimalStringAlignment.distance("abc", "abc", maximumDistance: -1) == nil)
        #expect(OptimalStringAlignment.distance("abc", "xyz", maximumDistance: Int.max) == 3)
    }

    @Test func emptyInputsAndLengthDifferenceRespectTheBudget() {
        #expect(OptimalStringAlignment.distance("", "", maximumDistance: 0) == 0)
        #expect(OptimalStringAlignment.distance("", "ab", maximumDistance: 2) == 2)
        #expect(OptimalStringAlignment.distance("ab", "", maximumDistance: 1) == nil)
        #expect(OptimalStringAlignment.distance("a", "abcd", maximumDistance: 2) == nil)
    }

    @Test func characterProcessingPreservesGraphemesAndCanonicalEquivalence() {
        #expect(OptimalStringAlignment.distance("øł", "łø", maximumDistance: 1) == 1)
        #expect(OptimalStringAlignment.distance("é", "e\u{0301}", maximumDistance: 0) == 0)
        #expect(OptimalStringAlignment.distance("👩🏽‍💻a", "a👩🏽‍💻", maximumDistance: 1) == 1)
        #expect(OptimalStringAlignment.distance("🇮🇳", "🇨🇦", maximumDistance: 1) == 1)
    }

    @Test func restrictedOSAIsDifferentFromUnrestrictedDamerauLevenshtein() {
        #expect(OptimalStringAlignment.distance("ca", "abc", maximumDistance: 2) == nil)
        #expect(OptimalStringAlignment.distance("ca", "abc", maximumDistance: 3) == 3)
    }

    @Test func exhaustiveShortWordsMatchFullMatrixAtEveryBudget() {
        let letters: [Character] = ["a", "b", "ø"]
        var words = [""]
        var level = [""]
        for _ in 1...4 {
            level = level.flatMap { prefix in letters.map { prefix + String($0) } }
            words.append(contentsOf: level)
        }
        for left in words {
            for right in words {
                let reference = OSAReference.distance(left, right)
                for budget in 0...4 {
                    #expect(OptimalStringAlignment.distance(left, right, maximumDistance: budget)
                            == (reference <= budget ? reference : nil))
                }
            }
        }
    }

    @Test func randomizedUnicodeAndASCIIPairsMatchFullMatrixWithinAndOutsideBudget() {
        var generator = OSAReference.Generator(state: 0x05A2026)
        let alphabet = Array("abcdeøłéßæ")
        var accepted = 0
        var rejected = 0
        for iteration in 0..<600 {
            let left = generator.word(length: generator.next(17), alphabet: alphabet)
            let right = iteration.isMultiple(of: 3)
                ? generator.word(length: generator.next(17), alphabet: alphabet)
                : generator.edited(left, operations: iteration % 5, alphabet: alphabet)
            let reference = OSAReference.distance(left, right)
            for budget in 0...4 {
                let expected: Int? = reference <= budget ? reference : nil
                #expect(OptimalStringAlignment.distance(left, right, maximumDistance: budget) == expected)
                #expect(OptimalStringAlignment.distance(right, left, maximumDistance: budget) == expected)
                if expected == nil { rejected += 1 } else { accepted += 1 }
            }
        }
        #expect(accepted > 0)
        #expect(rejected > 0)
    }
}

// Independent full matrix retained exclusively in the test target.
enum OSAReference {
    static func distance(_ lhs: String, _ rhs: String) -> Int {
        let left = Array(lhs)
        let right = Array(rhs)
        var matrix = Array(repeating: Array(repeating: 0, count: right.count + 1), count: left.count + 1)
        for i in 0...left.count { matrix[i][0] = i }
        for j in 0...right.count { matrix[0][j] = j }
        for (i, a) in left.enumerated() {
            for (j, b) in right.enumerated() {
                matrix[i + 1][j + 1] = min(matrix[i][j + 1] + 1, matrix[i + 1][j] + 1,
                                          matrix[i][j] + (a == b ? 0 : 1))
                if i > 0, j > 0, a == right[j - 1], left[i - 1] == b {
                    matrix[i + 1][j + 1] = min(matrix[i + 1][j + 1], matrix[i - 1][j - 1] + 1)
                }
            }
        }
        return matrix[left.count][right.count]
    }

    struct Generator {
        var state: UInt64

        mutating func next(_ upperBound: Int) -> Int {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            return Int((state >> 32) % UInt64(upperBound))
        }

        mutating func word(length: Int, alphabet: [Character]) -> String {
            String((0..<length).map { _ in alphabet[next(alphabet.count)] })
        }

        mutating func edited(_ word: String, operations: Int, alphabet: [Character]) -> String {
            var characters = Array(word)
            for _ in 0..<operations {
                if characters.isEmpty {
                    characters.append(alphabet[next(alphabet.count)])
                    continue
                }
                let position = next(characters.count)
                switch next(4) {
                case 0:
                    characters.insert(alphabet[next(alphabet.count)], at: position)
                case 1:
                    characters.remove(at: position)
                case 2 where position + 1 < characters.count:
                    characters.swapAt(position, position + 1)
                default:
                    characters[position] = alphabet[next(alphabet.count)]
                }
            }
            return String(characters)
        }
    }
}

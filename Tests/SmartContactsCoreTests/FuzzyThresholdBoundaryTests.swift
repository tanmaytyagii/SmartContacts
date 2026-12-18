import SmartContactsCore
import Testing

struct FuzzyThresholdBoundaryTests {
    @Test func lengthFourRejectsAOneEditCandidate() {
        #expect(matches("Rame", ["Rama"]).isEmpty)
    }

    @Test func lengthFiveAcceptsOneEditAndRejectsTwo() {
        let result = matches("Rahul", ["Rohil", "Rahil"])
        #expect(result.map(\.matchedToken) == ["rahil"])
        #expect(result.map(\.editDistance) == [1])
    }

    @Test func lengthSevenAcceptsOneEditAndRejectsTwo() {
        let result = matches("Abcdefg", ["Abcdexy", "Abcdefx"])
        #expect(result.map(\.matchedToken) == ["abcdefx"])
        #expect(result.map(\.editDistance) == [1])
    }

    @Test func lengthEightAcceptsTwoEditsAndRejectsThree() {
        let result = matches("Abcdefgh", ["Abcxefij", "Abcxefgi"])
        #expect(result.map(\.matchedToken) == ["abcxefgi"])
        #expect(result.map(\.editDistance) == [2])
    }

    @Test func insertionDeletionAndSubstitutionEachCostOne() {
        let result = matches("Rahul", ["Rahxul", "Rhul", "Rahil"])
        #expect(result.map(\.matchedToken) == ["rahil", "rahxul", "rhul"])
        #expect(result.map(\.editDistance) == [1, 1, 1])
    }

    @Test func adjacentTranspositionCostsTwoAndDependsOnTheBudget() {
        #expect(matches("Abcdefg", ["Abcdegf"]).isEmpty)
        #expect(matches("Abcdefgh", ["Abcdefhg"]).map(\.editDistance) == [2])
    }

    private func matches(_ query: String, _ names: [String]) -> [FuzzyMatch] {
        let contacts = names.enumerated().map {
            ContactRecord(id: "boundary-\($0.offset)", displayName: $0.element)
        }
        return FuzzyMatcher.search(query, in: ContactSearchIndex(contacts: contacts))
    }
}

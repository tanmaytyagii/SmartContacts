import SmartContactsCore
import Testing

struct FuzzyMatcherTests {
    private let rahil = ContactRecord(id: "r-01", displayName: "Rahil")

    @Test func matchesDharmendraWithTwoEdits() {
        let saved = ContactRecord(id: "d-01", displayName: "Dharmender")
        #expect(search("Dharmendra", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "dharmender", editDistance: 2)
        ])
    }

    @Test func matchesRahulWithOneEdit() {
        #expect(search("Rahul", [rahil]) == [
            FuzzyMatch(contact: rahil, matchedToken: "rahil", editDistance: 1)
        ])
    }

    @Test func matchesSoniaWithOneEdit() {
        let saved = ContactRecord(id: "s-01", displayName: "Sonya")
        #expect(search("Sonia", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "sonya", editDistance: 1)
        ])
    }

    @Test func normalizesCaseWithoutChangingTheDisplayName() {
        let saved = ContactRecord(id: "case", displayName: "RAHIL")
        #expect(search("rAhUl", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "rahil", editDistance: 1)
        ])
    }

    @Test func foldsLatinDiacriticsOnBothSides() {
        let saved = ContactRecord(id: "accent", displayName: "Sónya")
        #expect(search("Sónia", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "sonya", editDistance: 1)
        ])
    }

    @Test func normalizesLeadingAndTrailingWhitespace() {
        #expect(search(" \tRahul\n ", [rahil]) == [
            FuzzyMatch(contact: rahil, matchedToken: "rahil", editDistance: 1)
        ])
    }

    @Test func matchesASurnameTokenInAMixedScriptName() {
        let saved = ContactRecord(id: "surname", displayName: "सीमा Rahil")
        #expect(search("Rahul", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "rahil", editDistance: 1)
        ])
    }

    @Test func ranksByDistanceThenNormalizedNameAndIdentifier() {
        let one = ContactRecord(id: "one", displayName: "Dharmendri")
        let two = ContactRecord(id: "first", displayName: "Dharmender")
        let sameName = ContactRecord(id: "second", displayName: "DHARMENDER")
        let laterName = ContactRecord(id: "a-later", displayName: "Dharmendoro")
        let input = [laterName, sameName, two, one]
        let expected = [
            FuzzyMatch(contact: one, matchedToken: "dharmendri", editDistance: 1),
            FuzzyMatch(contact: two, matchedToken: "dharmender", editDistance: 2),
            FuzzyMatch(contact: sameName, matchedToken: "dharmender", editDistance: 2),
            FuzzyMatch(contact: laterName, matchedToken: "dharmendoro", editDistance: 2)
        ]
        #expect(search("Dharmendra", input) == expected)
        #expect(search("Dharmendra", Array(input.reversed())) == expected)
    }

    @Test func keepsDuplicateDisplayNamesWithDifferentIdentifiers() {
        let second = ContactRecord(id: "r-02", displayName: rahil.displayName)
        #expect(search("Rahul", [second, rahil]) == [
            FuzzyMatch(contact: rahil, matchedToken: "rahil", editDistance: 1),
            FuzzyMatch(contact: second, matchedToken: "rahil", editDistance: 1)
        ])
    }

    @Test func keepsTheStrongestTokenAndBreaksTokenTiesLexically() {
        let saved = ContactRecord(id: "tokens", displayName: "Dharmender Dharmendru Dharmendri")
        #expect(search("Dharmendra", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "dharmendri", editDistance: 1)
        ])
    }

    @Test func reportsInsertionDeletionAndSubstitutionDistances() {
        let inserted = ContactRecord(id: "insert", displayName: "Rahxul")
        let deleted = ContactRecord(id: "delete", displayName: "Rhul")
        let matches = search("Rahul", [inserted, deleted, rahil])
        #expect(matches.map(\.matchedToken) == ["rahil", "rahxul", "rhul"])
        #expect(matches.map(\.editDistance) == [1, 1, 1])
    }

    @Test func treatsTranspositionAsTwoLevenshteinEdits() {
        let saved = ContactRecord(id: "swap", displayName: "Abcdefih")
        #expect(search("Abcdefhi", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "abcdefih", editDistance: 2)
        ])
    }

    @Test func disablesQueriesShorterThanFiveCharacters() {
        let saved = ContactRecord(id: "short", displayName: "Ruma")
        #expect(search("R", [saved]).isEmpty)
        #expect(search("Ra", [saved]).isEmpty)
        #expect(search("Ram", [saved]).isEmpty)
        #expect(search("Rama", [saved]).isEmpty)
    }

    @Test func appliesTheThresholdAtSevenAndEightCharacters() {
        let seven = ContactRecord(id: "seven", displayName: "Abcdefx")
        let eight = ContactRecord(id: "eight", displayName: "Abcxefgi")

        #expect(search("Abcdegh", [seven]).isEmpty)
        #expect(search("Abcdefg", [seven]) == [
            FuzzyMatch(contact: seven, matchedToken: "abcdefx", editDistance: 1)
        ])
        #expect(search("Abcdefgh", [eight]) == [
            FuzzyMatch(contact: eight, matchedToken: "abcxefgi", editDistance: 2)
        ])
        #expect(search("Abcdufgj", [eight]).isEmpty)
    }

    @Test func rejectsAnExactFullNameAndExactToken() {
        let exact = ContactRecord(id: "exact", displayName: "Rahul")
        let token = ContactRecord(id: "token", displayName: "Rahul Rahil")
        #expect(search("Rahul", [exact, token]).isEmpty)
    }

    @Test func rejectsContactsAlreadyCoveredByPrefix() {
        let saved = ContactRecord(id: "prefix", displayName: "Rahil Rahula")
        #expect(search("Rahul", [saved]).isEmpty)
    }

    @Test func rejectsContactsAlreadyCoveredBySubstring() {
        let saved = ContactRecord(id: "substring", displayName: "Xrahul Rahil")
        #expect(search("Rahul", [saved]).isEmpty)
    }

    @Test func excludesAnIdentifierCoveredByAnExactOrPartialDuplicateInEitherOrder() {
        let covered = ContactRecord(id: rahil.id, displayName: "Xrahul")
        #expect(search("Rahul", [covered, rahil]).isEmpty)
        #expect(search("Rahul", [rahil, covered]).isEmpty)
    }

    @Test func keepsTheStrongestRepeatedIdentifierInEitherOrder() {
        let one = ContactRecord(id: "shared", displayName: "Dharmendri")
        let two = ContactRecord(id: "shared", displayName: "Dharmender")
        let expected = [FuzzyMatch(contact: one, matchedToken: "dharmendri", editDistance: 1)]
        #expect(search("Dharmendra", [one, two]) == expected)
        #expect(search("Dharmendra", [two, one]) == expected)
    }

    @Test func breaksIdenticalNameAndIdentifierTiesDeterministically() {
        let upper = ContactRecord(id: rahil.id, displayName: "RAHIL")
        let expected = [FuzzyMatch(contact: upper, matchedToken: "rahil", editDistance: 1)]
        #expect(search("Rahul", [rahil, upper]) == expected)
        #expect(search("Rahul", [upper, rahil]) == expected)
    }

    @Test func rejectsEmptyAndPunctuationOnlyQueries() {
        for query in ["", " \t\n ", "—_!।"] {
            #expect(search(query, [rahil]).isEmpty)
        }
    }

    @Test func rejectsMultiwordAndHyphenSeparatedQueries() {
        #expect(search("Rahul Kumar", [rahil]).isEmpty)
        #expect(search("Rahul-Kumar", [rahil]).isEmpty)
    }

    @Test func rejectsUnsupportedScriptMixedScriptAndNonletterQueries() {
        let hindi = ContactRecord(id: "hindi", displayName: "धर्मेंदर")
        let crossScript = ContactRecord(id: "cross", displayName: "Rahиl")
        #expect(search("धर्मेंद्र", [hindi]).isEmpty)
        #expect(search("Rahиl", [rahil]).isEmpty)
        #expect(search("Rahi1", [rahil]).isEmpty)
        #expect(search("Rahul", [crossScript]).isEmpty)
    }

    @Test func rejectsUnrelatedOrVeryDifferentLengthNames() {
        let unrelated = ContactRecord(id: "unrelated", displayName: "Orchid")
        let short = ContactRecord(id: "length", displayName: "Ra")
        #expect(search("Rahul", [unrelated, short]).isEmpty)
    }

    @Test func comparesCharactersInsteadOfUTF8Bytes() {
        let saved = ContactRecord(id: "unicode", displayName: "Rœhul")
        #expect(search("Røhul", [saved]) == [
            FuzzyMatch(contact: saved, matchedToken: "rœhul", editDistance: 1)
        ])
    }

    @Test func emptySnapshotProducesNoMatches() {
        #expect(search("Rahul", []).isEmpty)
    }

    private func search(_ query: String, _ contacts: [ContactRecord]) -> [FuzzyMatch] {
        FuzzyMatcher.search(query, in: ContactSearchIndex(contacts: contacts))
    }
}

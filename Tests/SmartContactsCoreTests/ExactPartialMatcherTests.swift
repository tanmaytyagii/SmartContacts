import SmartContactsCore
import Testing

struct ExactPartialMatcherTests {
    private let contact = ContactRecord(id: "c-01", displayName: "Ava Reed")

    @Test func matchesExactFullName() {
        #expect(ExactPartialMatcher.search("Ava Reed", in: [contact]) == [
            SearchResult(contact: contact, matchType: .exactFullName)
        ])
    }

    @Test func ignoresCase() {
        #expect(ExactPartialMatcher.search("aVA rEED", in: [contact]) == [
            SearchResult(contact: contact, matchType: .exactFullName)
        ])
    }

    @Test func ignoresLeadingAndTrailingWhitespace() {
        #expect(ExactPartialMatcher.search(" \tAva Reed\n ", in: [contact]) == [
            SearchResult(contact: contact, matchType: .exactFullName)
        ])
    }

    @Test func collapsesRepeatedInternalWhitespace() {
        let spacedContact = ContactRecord(id: "spaced", displayName: "Ava\t Reed")
        #expect(ExactPartialMatcher.search("Ava    Reed", in: [spacedContact]) == [
            SearchResult(contact: spacedContact, matchType: .exactFullName)
        ])
    }

    @Test func matchesFullNameAndTokenPrefixes() {
        let expected = [SearchResult(contact: contact, matchType: .tokenPrefix)]
        #expect(ExactPartialMatcher.search("Ava Re", in: [contact]) == expected)
        #expect(ExactPartialMatcher.search("Re", in: [contact]) == expected)
    }

    @Test func findsTheSurnameAsAnExactToken() {
        #expect(ExactPartialMatcher.search("Reed", in: [contact]) == [
            SearchResult(contact: contact, matchType: .exactToken)
        ])
    }

    @Test func prefersAnExactTokenToAFullNamePrefix() {
        #expect(ExactPartialMatcher.search("Ava", in: [contact]) == [
            SearchResult(contact: contact, matchType: .exactToken)
        ])
    }

    @Test func matchesAnInternalSubstring() {
        #expect(ExactPartialMatcher.search("eed", in: [contact]) == [
            SearchResult(contact: contact, matchType: .substring)
        ])
    }

    @Test func foldsLatinDiacriticsOnBothSides() {
        let accented = ContactRecord(id: "accented", displayName: "José")
        let plain = ContactRecord(id: "plain", displayName: "Jose")
        #expect(ExactPartialMatcher.search("Jose", in: [accented]) == [
            SearchResult(contact: accented, matchType: .exactFullName)
        ])
        #expect(ExactPartialMatcher.search("José", in: [plain]) == [
            SearchResult(contact: plain, matchType: .exactFullName)
        ])
    }

    @Test func matchesHindiNames() {
        let hindi = ContactRecord(id: "hindi", displayName: "धर्मेंद्र")
        #expect(ExactPartialMatcher.search("धर्मेंद्र", in: [hindi]) == [
            SearchResult(contact: hindi, matchType: .exactFullName)
        ])
    }

    @Test func matchesMixedHindiAndEnglishNames() {
        let mixed = ContactRecord(id: "mixed", displayName: "धर्मेंद्र‑José")
        #expect(ExactPartialMatcher.search("धर्मेंद्र JOSE", in: [mixed]) == [
            SearchResult(contact: mixed, matchType: .exactFullName)
        ])
    }

    @Test func returnsNothingForAnEmptyQuery() {
        #expect(ExactPartialMatcher.search("", in: [contact]).isEmpty)
    }

    @Test func returnsNothingForAWhitespaceOnlyQuery() {
        #expect(ExactPartialMatcher.search(" \t\n\u{00A0}", in: [contact]).isEmpty)
    }

    @Test func returnsNothingForAPunctuationOnlyQuery() {
        #expect(ExactPartialMatcher.search("—_!।", in: [contact]).isEmpty)
    }

    @Test func returnsNothingWhenNoContactMatches() {
        #expect(ExactPartialMatcher.search("Orchid", in: [contact]).isEmpty)
    }

    @Test func returnsNothingForAnEmptyContactCollection() {
        #expect(ExactPartialMatcher.search("Ava", in: []).isEmpty)
    }

    @Test func preservesIdenticalNamesWithDistinctIdentifiers() {
        let other = ContactRecord(id: "c-02", displayName: contact.displayName)
        #expect(ExactPartialMatcher.search("Ava Reed", in: [other, contact]) == [
            SearchResult(contact: contact, matchType: .exactFullName),
            SearchResult(contact: other, matchType: .exactFullName)
        ])
    }

    @Test func ordersAllFourMatchTypesFromStrongestToWeakest() {
        let exact = ContactRecord(id: "exact", displayName: "Ava")
        let token = ContactRecord(id: "token", displayName: "Zia Ava")
        let prefix = ContactRecord(id: "prefix", displayName: "Ivo Avani")
        let substring = ContactRecord(id: "substring", displayName: "Aavara")

        #expect(ExactPartialMatcher.search("ava", in: [substring, prefix, token, exact]) == [
            SearchResult(contact: exact, matchType: .exactFullName),
            SearchResult(contact: token, matchType: .exactToken),
            SearchResult(contact: prefix, matchType: .tokenPrefix),
            SearchResult(contact: substring, matchType: .substring)
        ])
    }

    @Test func breaksRankTiesByNormalizedNameThenIdentifier() {
        let sameKey = ContactRecord(id: "c-02", displayName: "ÁVA—Reed")
        let laterName = ContactRecord(id: "c-00", displayName: "Kira Reeve")
        let records = [laterName, sameKey, contact]
        let expected = [contact, sameKey, laterName].map {
            SearchResult(contact: $0, matchType: .tokenPrefix)
        }
        #expect(ExactPartialMatcher.search("re", in: records) == expected)
        #expect(ExactPartialMatcher.search("re", in: Array(records.reversed())) == expected)
    }

    @Test func preservesTheOriginalDisplayNameByteForByte() {
        let original = "  JOSE\u{0301}—राम  "
        let record = ContactRecord(id: "original", displayName: original)
        let results = ExactPartialMatcher.search("jose राम", in: [record])

        #expect(results.first?.matchType == .exactFullName)
        #expect(results.first?.contact.displayName.utf8.elementsEqual(original.utf8) == true)
    }

    @Test func returnsOnlyOneResultForMultipleMatchingTokens() {
        let repeated = ContactRecord(id: "repeated", displayName: "Ava Avani Ava")
        #expect(ExactPartialMatcher.search("Ava", in: [repeated]) == [
            SearchResult(contact: repeated, matchType: .exactToken)
        ])
    }

    @Test func distinguishesHindiNamesWithDifferentVowelSigns() {
        let longVowel = ContactRecord(id: "long", displayName: "राम")
        let shortVowel = ContactRecord(id: "short", displayName: "रम")
        let records = [longVowel, shortVowel]

        #expect(ExactPartialMatcher.search("राम", in: records) == [
            SearchResult(contact: longVowel, matchType: .exactFullName)
        ])
        #expect(ExactPartialMatcher.search("रम", in: records) == [
            SearchResult(contact: shortVowel, matchType: .exactFullName)
        ])
    }

    @Test func keepsTheStrongestMatchForARedundantIdentifier() {
        let prefix = ContactRecord(id: "shared", displayName: "Avani")
        let exact = ContactRecord(id: "shared", displayName: "Ava")
        #expect(ExactPartialMatcher.search("ava", in: [prefix, exact, exact]) == [
            SearchResult(contact: exact, matchType: .exactFullName)
        ])
    }

    @Test func keepsTheStrongestDuplicateIdentifierWhenItAppearsFirst() {
        let exact = ContactRecord(id: "shared", displayName: "Ava")
        let token = ContactRecord(id: "shared", displayName: "Zia Ava")
        let prefix = ContactRecord(id: "shared", displayName: "Ivo Avani")
        let substring = ContactRecord(id: "shared", displayName: "Aavara")

        #expect(ExactPartialMatcher.search("ava", in: [exact, substring, prefix, token]) == [
            SearchResult(contact: exact, matchType: .exactFullName)
        ])
    }

    @Test func keepsTheStrongestPartialMatchForADuplicateIdentifierInEitherOrder() {
        let prefix = ContactRecord(id: "shared", displayName: "Zia Avani")
        let substring = ContactRecord(id: "shared", displayName: "Aavara")
        let expected = [SearchResult(contact: prefix, matchType: .tokenPrefix)]

        #expect(ExactPartialMatcher.search("ava", in: [substring, prefix]) == expected)
        #expect(ExactPartialMatcher.search("ava", in: [prefix, substring]) == expected)
    }

    @Test func breaksEqualStrengthDuplicateIdentifiersByNormalizedNameInEitherOrder() {
        let earlierKey = ContactRecord(id: "shared", displayName: "  Áva Amber")
        let laterKey = ContactRecord(id: "shared", displayName: "AVA Birch")
        let expected = [SearchResult(contact: earlierKey, matchType: .exactToken)]

        #expect(ExactPartialMatcher.search("ava", in: [laterKey, earlierKey]) == expected)
        #expect(ExactPartialMatcher.search("ava", in: [earlierKey, laterKey]) == expected)
    }

    @Test func breaksAnIdenticalKeyAndIdentifierTieByDisplayNameBytes() {
        let uppercase = ContactRecord(id: "shared", displayName: "JOSE")
        let accented = ContactRecord(id: "shared", displayName: "José")
        let expected = [SearchResult(contact: uppercase, matchType: .exactFullName)]
        #expect(ExactPartialMatcher.search("jose", in: [accented, uppercase]) == expected)
        #expect(ExactPartialMatcher.search("jose", in: [uppercase, accented]) == expected)
    }

    @Test func treatsAMultiwordSubstringAsOneContiguousQuery() {
        let record = ContactRecord(id: "phrase", displayName: "Ina José Ram")
        #expect(ExactPartialMatcher.search("Jose Ra", in: [record]) == [
            SearchResult(contact: record, matchType: .substring)
        ])
        #expect(ExactPartialMatcher.search("Ram Jose", in: [record]).isEmpty)
    }

    @Test func matchesAMultiwordPrefixInOriginalNameOrder() {
        let record = ContactRecord(id: "prefix", displayName: "Ina José Ram")
        #expect(ExactPartialMatcher.search("Ina  Jo", in: [record]) == [
            SearchResult(contact: record, matchType: .tokenPrefix)
        ])
    }

    @Test func rejectsReversedMultiwordFullNameAndPrefixQueries() {
        #expect(ExactPartialMatcher.search("Reed Ava", in: [contact]).isEmpty)
        #expect(ExactPartialMatcher.search("Reed Av", in: [contact]).isEmpty)
    }

    @Test func requiresANormalizedSeparatorForASubstringAcrossTokens() {
        let record = ContactRecord(id: "boundary", displayName: "Ina José Ram")
        let expected = [SearchResult(contact: record, matchType: .substring)]
        #expect(ExactPartialMatcher.search("na jo", in: [record]) == expected)
        #expect(ExactPartialMatcher.search("na‑jo", in: [record]) == expected)
        #expect(ExactPartialMatcher.search("najo", in: [record]).isEmpty)
    }
}

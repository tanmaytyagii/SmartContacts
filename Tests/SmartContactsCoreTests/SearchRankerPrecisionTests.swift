import SmartContactsCore
import Testing

struct SearchRankerPrecisionTests {
    private func index(_ names: [String]) -> ContactSearchIndex {
        ContactSearchIndex(contacts: names.enumerated().map {
            ContactRecord(id: "id-\($0.offset)", displayName: $0.element)
        })
    }

    @Test func excessTrailingCharacterBeatsEqualDistanceSubstitution() {
        let result = SearchEngine.search("Viditx", in: index(["Vidita Bhalerao", "Vidix Bisht", "Vidit Sutar"]))
        #expect(result.combined.first?.contact.displayName == "Vidit Sutar")
        #expect(result.combined.allSatisfy { $0.evidence.osa?.match.osaEditDistance == 1 })
        #expect(result.primary.isEmpty)
        #expect(result.additional.count == 3)
    }

    @Test func excessRepeatedCharacterBeatsEqualDistanceSubstitution() {
        let result = SearchEngine.search("Yammuna", in: index(["Yammunb Rao", "Yamuna Menon"]))
        #expect(result.combined.first?.contact.displayName == "Yamuna Menon")
        #expect(result.combined.allSatisfy { $0.evidence.osa?.match.osaEditDistance == 1 })
        #expect(result.primary.isEmpty)
    }

    @Test func preferredAssessmentAloneDoesNotResolveEquallyCloseDifferentSpellings() {
        let result = SearchEngine.search("Abhijatx", in: index(["Abhijata Thakkar", "Abhijat Reddy"]))
        #expect(result.combined.first?.contact.displayName == "Abhijat Reddy")
        #expect(result.primary.isEmpty)
        #expect(result.additional.allSatisfy { $0.evidence.osa?.preference == .preferred })
    }

    @Test func ambiguousPrefixCompetingWithTranspositionRemainsAccessible() {
        let result = SearchEngine.search("Spandan", in: index(["Spandana Thakkar", "Spadnan Tandon"]))
        #expect(result.combined.map(\.contact.displayName) == ["Spandana Thakkar", "Spadnan Tandon"])
        #expect(result.primary.isEmpty)
        #expect(result.additional.last?.evidence.osa?.match.osaEditDistance == 1)
    }

    @Test func ambiguousSubstringCompetingWithStructuredEditRemainsAccessible() {
        let result = SearchEngine.search("Devikax", in: index(["Adevikax Menon", "Devika Patil"]))
        #expect(result.combined.first?.reason == .substring)
        #expect(result.primary.isEmpty)
        #expect(result.additional.count == 2)
    }

    @Test func exactFullAndTokenRemainAheadOfStructuredError() {
        let result = SearchEngine.search("Devikax", in: index(["Devika Rao", "Devikax Menon", "DEVIKAX"]))
        #expect(result.combined.map(\.reason) == [.exactFullName, .exactToken, .osaPreferred])
        #expect(result.primary.map(\.contact.displayName) == ["DEVIKAX"])
    }

    @Test func genericEqualDistanceDoesNotPreferLengthOrLargerSimilarityDenominator() {
        let result = SearchEngine.search("Suvrta", in: index(["Suvrti Rao", "Suvrata Menon"]))
        #expect(result.combined.first?.contact.displayName == "Suvrata Menon")
        #expect(result.combined.allSatisfy { $0.evidence.osa?.match.osaEditDistance == 1 })
    }

    @Test func distinctPhoneticSpellingsRemainAmbiguousAcrossCoverageLevels() {
        let result = SearchEngine.search("Puja", in: index(["Pooja", "Puuja Reddy"]))
        #expect(result.combined.first?.contact.displayName == "Pooja")
        #expect(result.combined.allSatisfy { $0.evidence.phonetic?.phoneticKey == "puja" })
        #expect(result.primary.isEmpty)
        #expect(result.additional.count == 2)
    }

    @Test func crossScriptAlignmentRetainsPriorityOverPartialSpelling() {
        let result = SearchEngine.search("Rahul", in: index(["Rahula Rao", "राहुल", "Rahil"]))
        #expect(result.primary.first?.contact.displayName == "राहुल")
        #expect(result.combined.first?.reason == .transliterationFullName)
        #expect(result.combined.count == 3)
    }

    @Test func sameStrongCorrectedSpellingPreservesDistinctIdentifiers() {
        let result = SearchEngine.search("Rishvantx", in: index(["Rishvant Buch", "Rishvant Ghosh"]))
        #expect(result.primary.map(\.id) == ["id-0", "id-1"])
        #expect(result.additional.isEmpty)
    }

    @Test func rankingPreservesCorroborationAndAllRetrievedCandidates() {
        let snapshot = index(["शिवम Shiwam", "Shivax", "Shivam Rao", "Xshivam"])
        let retrieved = SearchEngine.retrieve("Shivam", in: snapshot)
        let ranked = SearchRanker.rank(retrieved)
        let evidence = Dictionary(uniqueKeysWithValues: retrieved.candidates.map { ($0.id, $0.evidence) })
        #expect(Set(ranked.combined.map(\.id)) == Set(evidence.keys))
        #expect(ranked.combined.count == evidence.count)
        #expect(ranked.combined.allSatisfy { evidence[$0.id] == $0.evidence })
        #expect(Set(ranked.primary.map(\.id)).isDisjoint(with: Set(ranked.additional.map(\.id))))
    }

    @Test func dharmenderIsAccessibleWhenMultipleApproximateSpellingsCompete() {
        let result = SearchEngine.search("Dharmendra", in: index(["Dharmender Sethi", "Dharmendri Gill", "Dharamendra Basu"]))
        #expect(result.primary.isEmpty)
        #expect(result.additional.count == 3)
        #expect(result.additional.contains {
            $0.contact.displayName == "Dharmender Sethi" && $0.evidence.osa?.match.osaEditDistance == 2
        })
    }

    @Test func structuredOrderingIsDeterministicAcrossSnapshots() {
        let contacts = [
            ContactRecord(id: "c", displayName: "Harshada Menon"),
            ContactRecord(id: "b", displayName: "Harshady Rao"),
            ContactRecord(id: "a", displayName: "Harshad Patil")
        ]
        let expected = SearchEngine.search("Harshadx", in: ContactSearchIndex(contacts: contacts))
        #expect(expected.combined.first?.id == "a")
        #expect(SearchEngine.search("Harshadx", in: ContactSearchIndex(contacts: contacts.reversed(), prepareFuzzyTokens: true)) == expected)
    }
}

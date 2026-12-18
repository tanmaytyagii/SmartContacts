import SmartContactsCore
import Testing

struct UnifiedSearchTests {
    private func index(_ names: [String], prepared: Bool = false) -> ContactSearchIndex {
        ContactSearchIndex(contacts: names.enumerated().map {
            ContactRecord(id: "id-\($0.offset)", displayName: $0.element)
        }, prepareFuzzyTokens: prepared)
    }

    @Test func exactFullNameOutranksEveryOtherKindOfEvidence() {
        let result = SearchEngine.search("Rahul", in: index(["Rahil", "Rahool", "राहुल", "Zia Rahul", "Xrahul", "Rahula", "RAHUL"]))
        #expect(result.combined.first?.contact.id == "id-6")
        #expect(result.combined.first?.reason == .exactFullName)
        #expect(result.primary.map(\.contact.id) == ["id-6"])
        #expect(result.combined.count == 7)
    }

    @Test func exactTokenAndPrefixOutrankSubstring() {
        let result = SearchEngine.search("Rahul", in: index(["Xrahul", "Ina Rahula", "Rahula", "Zia Rahul"]))
        #expect(result.combined.map(\.contact.id) == ["id-3", "id-2", "id-1", "id-0"])
        #expect(result.combined.map(\.reason) == [.exactToken, .tokenPrefix, .tokenPrefix, .substring])
    }

    @Test func fuzzySpellingVariantUsesOSAEditEvidence() {
        let result = SearchEngine.search("Rahul", in: index(["Rahil"]))
        #expect(result.primary.first?.contact.displayName == "Rahil")
        #expect(result.primary.first?.evidence.osa?.match.osaEditDistance == 1)
        #expect(result.primary.first?.evidence.osa?.preference == .preferred)
        #expect(result.primary.first?.reason == .osaPreferred)
    }

    @Test func adjacentTranspositionUsesOSAWithoutChangingLevenshtein() {
        let snapshot = index(["Rajiv"])
        let result = SearchEngine.search("Raijv", in: snapshot)
        #expect(result.primary.map(\.contact.id) == ["id-0"])
        #expect(result.primary.first?.evidence.osa?.match.osaEditDistance == 1)
        #expect(FuzzyMatcher.search("Raijv", in: snapshot).isEmpty)
    }

    @Test func equalDistancePrefersSameLengthSpellingOverLongerDistractor() {
        let result = SearchEngine.search("Nmaita", in: index(["Nmaitha Borah", "Namita Purohit"]))
        #expect(result.combined.first?.contact.displayName == "Namita Purohit")
        #expect(result.combined.allSatisfy { $0.evidence.osa?.match.osaEditDistance == 1 })
        #expect(result.primary.isEmpty)
    }

    @Test func phoneticVariationCanRetrieveOutsideFuzzyBudget() {
        let result = SearchEngine.search("Puja", in: index(["Pooja"]))
        #expect(result.primary.first?.reason == .phonetic)
        #expect(result.primary.first?.evidence.phonetic?.phoneticKey == "puja")
        #expect(result.primary.first?.evidence.osa == nil)
    }

    @Test func hindiToEnglishRetrievalPreservesCrossScriptEvidence() {
        let result = SearchEngine.search("राहुल", in: index(["Rahul"]))
        #expect(result.primary.first?.contact.displayName == "Rahul")
        #expect(result.primary.first?.reason == .transliterationFullName)
        #expect(result.primary.first?.evidence.transliteration?.evidence.first?.queryScript == .devanagari)
    }

    @Test func englishToHindiRetrievalPreservesCrossScriptEvidence() {
        let result = SearchEngine.search("Rahul", in: index(["राहुल"]))
        #expect(result.primary.first?.contact.displayName == "राहुल")
        #expect(result.primary.first?.evidence.transliteration?.evidence.first?.contactScript == .devanagari)
    }

    @Test func multiwordCrossScriptFullNameOutranksDirectPrefix() {
        let result = SearchEngine.search("Rahul Sharma", in: index(["Rahul Sharmal", "राहुल शर्मा", "राहुल शर्मा गुप्ता"]))
        #expect(result.combined.map(\.contact.id) == ["id-1", "id-2", "id-0"])
        #expect(result.primary.first?.reason == .transliterationFullName)
        #expect(result.primary.first?.evidence.transliteration?.evidence.count == 2)
    }

    @Test func independentEvidenceMergesForTheSameStableIdentifier() {
        let snapshot = index(["शिवम Shiwam"])
        let candidates = SearchEngine.retrieve("Shivam", in: snapshot)
        #expect(candidates.candidates.count == 1)
        let evidence = candidates.candidates.first?.evidence
        #expect(evidence?.osa?.match.osaEditDistance == 1)
        #expect(evidence?.phonetic?.phoneticKey == "shivam")
        #expect(evidence?.transliteration?.evidence.first?.latinKey == "shivam")
        #expect(SearchRanker.rank(candidates).combined.count == 1)
    }

    @Test func duplicateRecordsRetainSourceEvidenceAndWinningDisplayName() {
        let contacts = [
            ContactRecord(id: "shared", displayName: "Shiwam"),
            ContactRecord(id: "shared", displayName: "शिवम")
        ]
        let result = SearchEngine.search("Shivam", in: ContactSearchIndex(contacts: contacts))
        #expect(result.combined.count == 1)
        #expect(result.primary.first?.contact.displayName == "शिवम")
        #expect(result.primary.first?.evidence.osa?.match.contact.displayName == "Shiwam")
        #expect(result.primary.first?.evidence.phonetic?.contact.displayName == "Shiwam")
        #expect(result.primary.first?.evidence.transliteration?.contact.displayName == "शिवम")
        #expect(SearchEngine.search("Shiwam", in: ContactSearchIndex(contacts: contacts)).combined.count == 1)
    }

    @Test func duplicateDisplayNamesWithDistinctIDsRemainDistinct() {
        let result = SearchEngine.search("Rahul", in: index(["Rahul", "Rahul"]))
        #expect(result.primary.map(\.contact.id) == ["id-0", "id-1"])
    }

    @Test func orderingIsDeterministicAcrossInputPermutationsAndPreparedIndexes() {
        let records = ["Rahul", "राहुल", "Rahula", "Rahool", "Rahil", "Rakul", "Zia Rahul"].enumerated().map {
            ContactRecord(id: "c-\($0.offset)", displayName: $0.element)
        }
        let original = SearchEngine.search("Rahul", in: ContactSearchIndex(contacts: records))
        for offset in records.indices {
            let rotated = Array(records[offset...] + records[..<offset])
            #expect(SearchEngine.search("Rahul", in: ContactSearchIndex(contacts: rotated, prepareFuzzyTokens: true)) == original)
        }
    }

    @Test func emptyAndUnsupportedQueriesPreserveDirectUnicodeBehavior() {
        let snapshot = index(["Rahul", "Марина", "राम"])
        for query in ["", " \t ", "—_!", "محمد", "Rаhul"] {
            #expect(SearchEngine.search(query, in: snapshot).combined.isEmpty)
        }
        let direct = SearchEngine.search("Марина", in: snapshot)
        #expect(direct.primary.first?.reason == .exactFullName)
        #expect(direct.primary.first?.evidence.osa == nil)
        #expect(direct.primary.first?.evidence.phonetic == nil)
        #expect(direct.primary.first?.evidence.transliteration == nil)
    }

    @Test func unrelatedNoMatchQueriesHaveNoPrimaryOrAdditionalResults() {
        let result = SearchEngine.search("Florizen", in: index(["Rahul", "Pooja", "कुमार"]))
        #expect(result.primary.isEmpty && result.additional.isEmpty)
    }

    @Test func ambiguousAdditionalOSACandidatesAreRetainedWithoutForcingPrimary() {
        let result = SearchEngine.search("Rahul", in: index(["Rahil", "Rakul"]))
        #expect(result.primary.isEmpty)
        #expect(result.additional.map(\.contact.id) == ["id-0", "id-1"])
        #expect(result.additional.allSatisfy { $0.evidence.osa?.preference == .additional })
    }

    @Test func crossScriptEquivalenceOutranksWeakSubstring() {
        let result = SearchEngine.search("Rahul", in: index(["Xrahul", "राहुल"]))
        #expect(result.combined.map(\.contact.id) == ["id-1", "id-0"])
        #expect(result.primary.first?.reason == .transliterationFullName)
    }

    @Test func dharmendraPreservesDharmenderWhileHonoringTheExactMatchInvariant() {
        let result = SearchEngine.search("Dharmendra", in: index(["Dharmender", "Dharmendri", "Dharamendra", "Dharmendra Das"]))
        #expect(result.primary.first?.contact.displayName == "Dharmendra Das")
        #expect(result.combined.contains { $0.contact.displayName == "Dharmender" && $0.evidence.osa?.match.osaEditDistance == 2 })
        #expect(SearchEngine.search("Dharmendra", in: index(["Dharmender"])).primary.first?.contact.displayName == "Dharmender")
    }

    @Test func originalDisplayBytesRemainAvailable() {
        let original = "  JOSÉ राम  "
        let result = SearchEngine.search("jose राम", in: index([original]))
        #expect(result.primary.first?.contact.displayName.utf8.elementsEqual(original.utf8) == true)
    }

    @Test func refreshedSnapshotReflectsAdditionRenameAndRemoval() {
        let initial = ContactSearchIndex(contacts: [ContactRecord(id: "a", displayName: "Rahul")])
        let next = ContactSearchIndex(contacts: [
            ContactRecord(id: "a", displayName: "Rohan"),
            ContactRecord(id: "b", displayName: "Pooja")
        ])
        #expect(SearchEngine.search("Rahul", in: initial).primary.first?.contact.id == "a")
        #expect(SearchEngine.search("Rahul", in: next).combined.isEmpty)
        #expect(SearchEngine.search("Rohan", in: next).primary.first?.contact.id == "a")
        #expect(SearchEngine.search("Puja", in: next).primary.first?.contact.id == "b")
        #expect(SearchEngine.search("Puja", in: initial).combined.isEmpty)
        #expect(SearchEngine.search("Rohan", in: ContactSearchIndex(contacts: [])).combined.isEmpty)
    }

    @Test func shortPartialQueryRemainsAdditionalUntilMoreSpecific() {
        let snapshot = index(["Rahul", "Rahil"])
        let result = SearchEngine.search("Ra", in: snapshot)
        #expect(result.primary.isEmpty)
        #expect(Set(result.additional.map(\.contact.id)) == ["id-0", "id-1"])
        #expect(SearchEngine.search("Rah", in: snapshot).primary.count == 2)
    }

    @Test func matchingPhoneticAndOSAOnSameTokenCanCorroborateAnAdditionalCandidate() {
        let result = SearchEngine.search("Shiwam", in: index(["Shivam", "Shiwax"]))
        #expect(result.primary.first?.contact.displayName == "Shivam")
        #expect(result.primary.first?.reason == .phoneticAndOSA)
        #expect(result.additional.contains { $0.contact.displayName == "Shiwax" })
    }
}

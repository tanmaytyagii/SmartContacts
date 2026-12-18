import SmartContactsCore
import Testing

struct TransliterationMatcherTests {
    private func index(_ names: [String]) -> ContactSearchIndex {
        ContactSearchIndex(contacts: names.enumerated().map {
            ContactRecord(id: "id-\($0.offset)", displayName: $0.element)
        })
    }

    @Test func requiredLookupsWorkInBothDirections() {
        for (devanagari, roman) in [
            ("धर्मेंद्र", "Dharmendra"), ("राहुल", "Rahul"), ("अमित", "Amit"),
            ("पूजा", "Pooja"), ("शिवम", "Shivam"), ("कृष्ण", "Krishna"),
            ("शर्मा", "Sharma"), ("गुप्ता", "Gupta"), ("कुमार", "Kumar")
        ] {
            let forward = TransliterationMatcher.search(roman, in: index([devanagari]))
            let reverse = TransliterationMatcher.search(devanagari, in: index([roman]))
            #expect(forward.map(\.contact.displayName) == [devanagari])
            #expect(reverse.map(\.contact.displayName) == [roman])
            #expect(forward.first?.evidence.first?.queryScript == .latin)
            #expect(forward.first?.evidence.first?.contactScript == .devanagari)
            #expect(reverse.first?.evidence.first?.queryScript == .devanagari)
            #expect(reverse.first?.evidence.first?.contactScript == .latin)
            #expect(forward.first?.evidence.first?.latinKey == reverse.first?.evidence.first?.latinKey)
        }
    }

    @Test func multiwordSearchUsesContiguousWholeTokensInBothDirections() {
        let forward = TransliterationMatcher.search("Rahul Sharma", in: index(["राहुल शर्मा", "राहुल कुमार शर्मा", "शर्मा राहुल", "राहुल शर्मा गुप्ता"]))
        #expect(Set(forward.map(\.contact.id)) == ["id-0", "id-3"])
        #expect(forward.allSatisfy { $0.matchedTokens == ["राहुल", "शर्मा"] && $0.evidence.count == 2 })
        #expect(TransliterationMatcher.search("राहुल शर्मा", in: index(["Rahul Sharma"])).map(\.contact.id) == ["id-0"])
        #expect(TransliterationMatcher.search("Rah", in: index(["राहुल"])).isEmpty)
    }

    @Test func mixedScriptWindowsRequireAtLeastOneCrossScriptAlignment() {
        let results = TransliterationMatcher.search("Rahul शर्मा", in: index(["राहुल Sharma", "Rahul Sharma", "Rahul शर्मा", "राहुल कुमार"]))
        #expect(Set(results.map(\.contact.id)) == ["id-0", "id-1"])
        #expect(results.first { $0.contact.id == "id-0" }?.evidence.count == 2)
        #expect(results.first { $0.contact.id == "id-1" }?.evidence.count == 1)
        #expect(TransliterationMatcher.search("Sharma", in: index(["सीमा शर्मा", "Марина शर्मा"])).count == 2)
    }

    @Test func exactAndPartialCoverageSuppressesIdentifiersAcrossDuplicateRecords() {
        let contacts = [
            ContactRecord(id: "full", displayName: "राहुल"), ContactRecord(id: "full", displayName: "Rahul"),
            ContactRecord(id: "token", displayName: "राहुल"), ContactRecord(id: "token", displayName: "Amit Rahul"),
            ContactRecord(id: "prefix", displayName: "राहुल"), ContactRecord(id: "prefix", displayName: "Rahula"),
            ContactRecord(id: "substring", displayName: "राहुल"), ContactRecord(id: "substring", displayName: "Xrahul"),
            ContactRecord(id: "cross", displayName: "राहुल")
        ]
        for ordered in [contacts, Array(contacts.reversed())] {
            #expect(TransliterationMatcher.search("Rahul", in: ContactSearchIndex(contacts: ordered)).map(\.contact.id) == ["cross"])
        }
        #expect(TransliterationMatcher.search("राम", in: index(["राम", "रम"])).isEmpty)
        #expect(TransliterationMatcher.search("Ram", in: index(["Raam"])).isEmpty)
    }

    @Test func ambiguityPreservesDistinctIdentifiersAndPrefersLessAdjustedEvidence() {
        let result = TransliterationMatcher.search("Ram", in: index(["राम", "रम", "राम"]))
        #expect(result.count == 3)
        #expect(result.first?.contact.displayName == "रम")
        #expect(Set(result.map(\.contact.id)) == ["id-0", "id-1", "id-2"])
        #expect(result.allSatisfy { $0.evidence.first?.latinKey == "ram" })
        #expect(TransliterationMatcher.search("Raam", in: index(["राम", "रम"])).map(\.contact.id) == ["id-0"])
    }

    @Test func nuktaAndAspirationDistinguishSpecificRomanQueries() {
        let snapshot = index(["क़मर", "कमर", "फ़ैज़", "फैज", "शिवम", "सिवम"])
        #expect(TransliterationMatcher.search("Qamar", in: snapshot).map(\.contact.id) == ["id-0"])
        #expect(TransliterationMatcher.search("Kamar", in: snapshot).map(\.contact.id) == ["id-1"])
        #expect(TransliterationMatcher.search("Faiz", in: snapshot).map(\.contact.id) == ["id-2"])
        #expect(TransliterationMatcher.search("Shivam", in: snapshot).map(\.contact.id) == ["id-4"])
    }

    @Test func duplicateIDsChooseDeterministicRecordAndDisplayNameIsPreserved() {
        let records = [
            ContactRecord(id: "shared", displayName: "राम"),
            ContactRecord(id: "shared", displayName: "रम"),
            ContactRecord(id: "a", displayName: "रम"),
            ContactRecord(id: "b", displayName: "  रम  ")
        ]
        let result = TransliterationMatcher.search("Ram", in: ContactSearchIndex(contacts: records))
        #expect(result.map(\.contact.id) == ["a", "b", "shared"])
        #expect(result.first { $0.contact.id == "shared" }?.contact.displayName == "रम")
        #expect(result.first { $0.contact.id == "b" }?.contact.displayName.utf8.elementsEqual("  रम  ".utf8) == true)
        for offset in records.indices {
            let rotated = Array(records[offset...] + records[..<offset])
            #expect(TransliterationMatcher.search("Ram", in: ContactSearchIndex(contacts: rotated)) == result)
        }
    }

    @Test func unsupportedAndEmptyQueriesDoNotProduceCrossScriptEvidence() {
        let snapshot = index(["Rahul", "राहुल", "ZoYa", "ज़ोया"])
        for query in ["", "—_!", "Марина", "বাংলা", "Rаhul", "राहुल🙂", "Rahul Марина", "क्ा", "राहुल1"] {
            #expect(TransliterationMatcher.search(query, in: snapshot).isEmpty)
        }
    }

    @Test func crossScriptEvidenceRemainsAlongsidePhoneticAndOSA() {
        let snapshot = index(["पूजा Puja", "शिवम Shiwam"])
        #expect(TransliterationMatcher.search("Pooja", in: snapshot).map(\.contact.id) == ["id-0"])
        #expect(PhoneticMatcher.search("Pooja", in: snapshot).map(\.contact.id) == ["id-0"])
        #expect(TransliterationMatcher.search("Shivam", in: snapshot).map(\.contact.id) == ["id-1"])
        #expect(OSAMatcher.search("Shivam", in: snapshot).candidates.map(\.contact.id) == ["id-1"])
    }

    @Test func preparedFuzzySnapshotDoesNotChangeCrossScriptResults() {
        let contacts = [ContactRecord(id: "1", displayName: "राहुल Sharma"), ContactRecord(id: "2", displayName: "Pooja")]
        let plain = ContactSearchIndex(contacts: contacts)
        let prepared = ContactSearchIndex(contacts: contacts, prepareFuzzyTokens: true)
        for query in ["Rahul", "पूजा", "राहुल शर्मा", "Pooja", "Sharma"] {
            #expect(TransliterationMatcher.search(query, in: plain) == TransliterationMatcher.search(query, in: prepared))
            #expect(OSAMatcher.search(query, in: plain) == OSAMatcher.search(query, in: prepared))
            #expect(FuzzyMatcher.search(query, in: plain) == FuzzyMatcher.search(query, in: prepared))
        }
    }
}

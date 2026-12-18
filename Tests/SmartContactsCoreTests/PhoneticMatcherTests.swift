import SmartContactsCore
import Testing

struct PhoneticMatcherTests {
    private func index(_ names: [String], prepared: Bool = false) -> ContactSearchIndex {
        ContactSearchIndex(contacts: names.enumerated().map {
            ContactRecord(id: "id-\($0.offset)", displayName: $0.element)
        }, prepareFuzzyTokens: prepared)
    }

    @Test func retrievesRequiredSpellingVariantsInEitherDirection() {
        for (query, saved) in [
            ("Pooja", "Puja"), ("Puja", "Pooja"), ("Shiwam", "Shivam"),
            ("Wikram", "Vikram"), ("Tanmai", "Tanmay")
        ] {
            let result = PhoneticMatcher.search(query, in: index([saved]))
            #expect(result.map(\.contact.displayName) == [saved])
            #expect(result.first?.matchedToken == NameNormalizer.normalize(saved))
            #expect(result.first?.phoneticKey == PhoneticEncoder.encode(query))
        }
    }

    @Test func shortEligibleVariantCanRecoverBeyondExistingFuzzyAlgorithms() {
        let snapshot = index(["Pooja", "Meera"])
        #expect(PhoneticMatcher.search("Puja", in: snapshot).map(\.contact.id) == ["id-0"])
        #expect(OSAMatcher.search("Puja", in: snapshot).candidates.isEmpty)
        #expect(FuzzyMatcher.search("Puja", in: snapshot).isEmpty)
        #expect(PhoneticMatcher.search("Mira", in: snapshot).map(\.contact.id) == ["id-1"])
    }

    @Test func preservesEvidenceWhenOSAAlsoFindsTheContact() {
        let snapshot = index(["Shivam"])
        let phonetic = PhoneticMatcher.search("Shiwam", in: snapshot)
        let osa = OSAMatcher.search("Shiwam", in: snapshot).candidates
        #expect(phonetic.map(\.contact.id) == osa.map(\.contact.id))
        #expect(phonetic.first?.phoneticKey == "shivam")
        #expect(osa.first?.osaEditDistance == 1)
    }

    @Test func unicodeNormalizationAndOriginalDisplayBytesArePreserved() {
        let original = "  PŪJĀ Menon  "
        let snapshot = index([original])
        let result = PhoneticMatcher.search("  PÓÓJA ", in: snapshot)
        #expect(result.first?.contact.displayName.utf8.elementsEqual(original.utf8) == true)
        #expect(result.first?.matchedToken == "puja")
        #expect(result.first?.phoneticKey == "puja")
    }

    @Test func unsupportedEmptyShortAndMultiwordQueriesReturnNothing() {
        let snapshot = index(["Puja", "Rahil", "सीमा Menon", "धर्मेंद्र", "Марина", "Sood"])
        for query in ["", "—_!", "Poo", "Sud", "Rаhul", "धर्मेंद्र", "Маринаа", "Pooja Menon", "Pooja-Menon", "Pooj1"] {
            #expect(PhoneticMatcher.search(query, in: snapshot).isEmpty)
        }
    }

    @Test func unrelatedAndPhoneticallyDistinctNamesDoNotMatch() {
        let snapshot = index(["Bhala", "Kharan", "Siva", "Geta", "Suna", "Bhatt", "Røhul", "Orchid"])
        for query in ["Bala", "Karan", "Shiva", "Gita", "Sona", "Bhat", "Rohul", "Tanmay"] {
            #expect(PhoneticMatcher.search(query, in: snapshot).isEmpty)
        }
    }

    @Test func matchingKeyDoesNotMergeDifferentSyntheticIdentifiers() {
        let snapshot = index(["Puja", "Poojaa", "Puja"])
        let matches = PhoneticMatcher.search("Pooja", in: snapshot)
        // Poojaa is already covered by prefix search, so both Puja records remain.
        #expect(matches.map(\.contact.id) == ["id-0", "id-2"])
        let distinct = PhoneticMatcher.search("Puj aaa", in: snapshot)
        #expect(distinct.isEmpty)
        let collision = PhoneticMatcher.search("Pujaaa", in: snapshot)
        #expect(collision.map(\.contact.id) == ["id-1", "id-0", "id-2"])
        #expect(collision.allSatisfy { $0.phoneticKey == "puja" })
    }

    @Test func deduplicatesByIdentifierAndChoosesDeterministicDisplaySpellingAndToken() {
        let records = [
            ContactRecord(id: "shared", displayName: "Puja"),
            ContactRecord(id: "shared", displayName: "Pooja"),
            ContactRecord(id: "shared", displayName: "POOJA"),
            ContactRecord(id: "a", displayName: "Pooja Puja"),
            ContactRecord(id: "b", displayName: "Puja"),
            ContactRecord(id: "c", displayName: "Puja")
        ]
        let first = PhoneticMatcher.search("Pujaa", in: ContactSearchIndex(contacts: records))
        #expect(first.map(\.contact.id) == ["shared", "a", "b", "c"])
        #expect(first.first?.contact.displayName == "POOJA")
        #expect(first.prefix(2).map(\.matchedToken) == ["pooja", "pooja"])
        for i in records.indices {
            let order = Array(records[i...] + records[..<i])
            #expect(PhoneticMatcher.search("Pujaa", in: ContactSearchIndex(contacts: order)) == first)
        }
    }

    @Test func matchesSurnameTokensInMixedScriptDisplayNames() {
        let snapshot = index(["Aarav Kapoor", "सीमा Kapoor", "Kapor", "कपूर"])
        let matches = PhoneticMatcher.search("Kapur", in: snapshot)
        #expect(Set(matches.map(\.contact.id)) == ["id-0", "id-1"])
        #expect(matches.allSatisfy { $0.matchedToken == "kapoor" && $0.phoneticKey == "kapur" })
    }

    @Test func exactAndPartialCoverageSuppressesEveryRecordWithTheSameIdentifier() {
        let contacts = [
            ContactRecord(id: "full", displayName: "Puja"), ContactRecord(id: "full", displayName: "Pooja"),
            ContactRecord(id: "token", displayName: "Puja"), ContactRecord(id: "token", displayName: "Pooja Sen"),
            ContactRecord(id: "prefix", displayName: "Puja"), ContactRecord(id: "prefix", displayName: "Poojaa"),
            ContactRecord(id: "substring", displayName: "Puja"), ContactRecord(id: "substring", displayName: "Xpooja"),
            ContactRecord(id: "phonetic", displayName: "Puja")
        ]
        for records in [contacts, Array(contacts.reversed())] {
            #expect(PhoneticMatcher.search("Pooja", in: ContactSearchIndex(contacts: records)).map(\.contact.id) == ["phonetic"])
        }
    }

    @Test func preparedSnapshotPreservesPhoneticAndExistingMatcherBehavior() {
        let names = ["Puja", "Pooja", "Rahil", "Rahul", "Shivam", "Dharmender", "Rajiv", "सीमा Kapoor"]
        let plain = index(names)
        let prepared = index(names, prepared: true)
        for query in ["Pooja", "Puja", "Shiwam", "Rahul", "Dharmendra", "Raijv", "Kapur"] {
            #expect(PhoneticMatcher.search(query, in: plain) == PhoneticMatcher.search(query, in: prepared))
            #expect(FuzzyMatcher.search(query, in: plain) == FuzzyMatcher.search(query, in: prepared))
            #expect(OSAMatcher.search(query, in: plain) == OSAMatcher.search(query, in: prepared))
            #expect(plain.search(query) == prepared.search(query))
        }
    }
}

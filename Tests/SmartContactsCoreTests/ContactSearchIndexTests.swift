import SmartContactsCore
import Testing

struct ContactSearchIndexTests {
    private let original = ContactRecord(id: "c-01", displayName: "Ava Reed")
    private let added = ContactRecord(id: "c-02", displayName: "Nia Bell")
    private let renamed = ContactRecord(id: "c-01", displayName: "Ava Vale")

    @Test func searchesItsInitialSnapshot() {
        let index = ContactSearchIndex(contacts: [original])

        #expect(index.search("  AVA REED ") == [
            SearchResult(contact: original, matchType: .exactFullName)
        ])
    }

    @Test func findsAnAddedContactAfterRebuilding() {
        let before = ContactSearchIndex(contacts: [original])
        let after = ContactSearchIndex(contacts: [original, added])

        #expect(before.search("Nia").isEmpty)
        #expect(after.search("Nia") == [SearchResult(contact: added, matchType: .exactToken)])
    }

    @Test func findsTheRenamedContactUnderItsStableIdentifier() {
        let index = ContactSearchIndex(contacts: [renamed, added])

        #expect(index.search("Ava Vale") == [
            SearchResult(contact: renamed, matchType: .exactFullName)
        ])
        #expect(index.search("Ava Vale").first?.contact.id == original.id)
    }

    @Test func excludesRemovedContactsAfterRebuilding() {
        let before = ContactSearchIndex(contacts: [original, added])
        let after = ContactSearchIndex(contacts: [added])

        #expect(before.search("Reed") == [SearchResult(contact: original, matchType: .exactToken)])
        #expect(after.search("Reed").isEmpty)
        #expect(after.search("Bell") == [SearchResult(contact: added, matchType: .exactToken)])
    }

    @Test func retainsAnOlderSnapshotWhileTheInputCollectionChanges() {
        var records = [original]
        let before = ContactSearchIndex(contacts: records)
        records[0] = renamed
        records.append(added)
        let after = ContactSearchIndex(contacts: records)

        #expect(before.search("Ava") == [SearchResult(contact: original, matchType: .exactToken)])
        #expect(before.search("Nia").isEmpty)
        #expect(after.search("Ava") == [SearchResult(contact: renamed, matchType: .exactToken)])
        #expect(after.search("Nia") == [SearchResult(contact: added, matchType: .exactToken)])
    }

    @Test func discardsAllOldMatchesAfterRename() {
        let before = ContactSearchIndex(contacts: [original])
        let after = ContactSearchIndex(contacts: [renamed])

        for query in ["Ava Reed", "Reed", "Re", "eed"] {
            #expect(before.search(query).count == 1)
            #expect(after.search(query).isEmpty)
        }
    }

    @Test func preservesDuplicateDisplayNamesWithDifferentIdentifiers() {
        let other = ContactRecord(id: "c-03", displayName: original.displayName)
        let index = ContactSearchIndex(contacts: [other, original])

        #expect(index.search("ava reed") == [
            SearchResult(contact: original, matchType: .exactFullName),
            SearchResult(contact: other, matchType: .exactFullName)
        ])
    }

    @Test func resolvesRepeatedIdentifiersByStrengthAndDeterministicTies() {
        let exact = ContactRecord(id: "shared", displayName: "JOSE")
        let sameKey = ContactRecord(id: "shared", displayName: "José")
        let token = ContactRecord(id: "shared", displayName: "Ina José")
        let alternate = ContactRecord(id: "shared", displayName: "José Ram")
        let records = [alternate, sameKey, token, exact]

        for order in [records, Array(records.reversed())] {
            let index = ContactSearchIndex(contacts: order)
            #expect(index.search("jose") == [SearchResult(contact: exact, matchType: .exactFullName)])
            #expect(index.search("jose") == ExactPartialMatcher.search("jose", in: order))
        }

        let equalStrength = [alternate, token]
        #expect(ContactSearchIndex(contacts: equalStrength).search("jose") == [
            SearchResult(contact: token, matchType: .exactToken)
        ])
        #expect(ContactSearchIndex(contacts: Array(equalStrength.reversed())).search("jose") == [
            SearchResult(contact: token, matchType: .exactToken)
        ])
    }

    @Test func searchesAnEmptySnapshot() {
        let index = ContactSearchIndex(contacts: [])

        #expect(index.search("Ava").isEmpty)
        #expect(index.search("").isEmpty)
    }

    @Test func returnsNothingForEmptyNormalizedQueries() {
        let index = ContactSearchIndex(contacts: [original, added])

        for query in ["", " \t\n\u{00A0}", "—_!।"] {
            #expect(index.search(query).isEmpty)
        }
    }

    @Test func returnsTheSameOrderedResultsForExactAndPartialQueries() {
        let records = [
            original,
            ContactRecord(id: "c-03", displayName: "ÁVA—Reed"),
            ContactRecord(id: "c-04", displayName: "Ava"),
            ContactRecord(id: "c-05", displayName: "Aavara"),
            ContactRecord(id: "c-06", displayName: "Ivo Avani"),
            ContactRecord(id: "c-07", displayName: "Zia Ava"),
            ContactRecord(id: "c-08", displayName: "Ina José Ram"),
            ContactRecord(id: "c-09", displayName: "—")
        ]
        let orders = [records, Array(records.reversed()), Array(records.dropFirst()) + [original]]

        for order in orders {
            let index = ContactSearchIndex(contacts: order)
            for query in ["ava", "ava re", "reed", "re", "eed", "Jose Ra", "na‑jo", "Ram Jose", "missing", ""] {
                #expect(index.search(query) == ExactPartialMatcher.search(query, in: order))
            }
        }
    }

    @Test func matchesUnicodeAndDevanagariWithTheSameNormalization() {
        let displayName = "  Jose\u{0301}‑धर्मेंद्र  "
        let mixed = ContactRecord(id: "mixed", displayName: displayName)
        let longVowel = ContactRecord(id: "long", displayName: "राम")
        let shortVowel = ContactRecord(id: "short", displayName: "रम")
        let composed = ContactRecord(id: "composed", displayName: "\u{0958}")
        let decomposed = ContactRecord(id: "decomposed", displayName: "\u{0915}\u{093C}")
        let records = [mixed, longVowel, shortVowel, composed, decomposed]

        for order in [records, Array(records.reversed())] {
            let index = ContactSearchIndex(contacts: order)
            for query in ["José धर्मेंद्र", "jose", "धर्मेंद्र", "राम", "रम", "\u{0958}", "\u{0915}\u{093C}", "क"] {
                let actual = index.search(query)
                let expected = ExactPartialMatcher.search(query, in: order)
                #expect(actual == expected)
                #expect(actual.map { Array($0.contact.displayName.utf8) }
                    == expected.map { Array($0.contact.displayName.utf8) })
            }
            #expect(index.search("राम") == [SearchResult(contact: longVowel, matchType: .exactFullName)])
            #expect(index.search("रम") == [SearchResult(contact: shortVowel, matchType: .exactFullName)])
            #expect(index.search("jose").first?.contact.displayName.utf8.elementsEqual(displayName.utf8) == true)
        }
    }
}

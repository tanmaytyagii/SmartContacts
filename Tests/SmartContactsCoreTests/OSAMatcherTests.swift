import SmartContactsCore
import Testing

struct OSAMatcherTests {
    private func index(_ names: [String], prepared: Bool = false) -> ContactSearchIndex {
        ContactSearchIndex(contacts: names.enumerated().map {
            ContactRecord(id: "id-\($0.offset)", displayName: $0.element)
        }, prepareFuzzyTokens: prepared)
    }

    @Test func requiredNameMatchesAndExistingLevenshteinBehavior() {
        for (query, name, distance) in [
            ("Dharmendra", "Dharmender", 2),
            ("Raijv", "Rajiv", 1),
            ("Shamra", "Sharma", 1),
            ("Guarav", "Gaurav", 1)
        ] {
            let snapshot = index([name])
            let result = OSAMatcher.search(query, in: snapshot)
            #expect(result.candidates.map(\.contact.displayName) == [name])
            #expect(result.candidates.map(\.osaEditDistance) == [distance])
            #expect(result.candidates.first?.matchedToken == NameNormalizer.normalize(name))
            if distance == 1 {
                #expect(FuzzyMatcher.search(query, in: snapshot).isEmpty)
            } else {
                #expect(FuzzyMatcher.search(query, in: snapshot).map(\.editDistance) == [2])
            }
        }
    }

    @Test func candidateSearchSupportsAllSingleEditsAndReportsSimilarity() {
        let result = OSAMatcher.search("Rahul", in: index(["Rahxul", "Rhul", "Rahil", "Rhaul"]))
        #expect(result.candidates.map(\.matchedToken) == ["rahil", "rahxul", "rhaul", "rhul"])
        #expect(result.candidates.allSatisfy { $0.osaEditDistance == 1 })
        #expect(result.candidates.first?.normalizedSimilarity == 0.8)
        #expect(result.normalizedQueryLength == 5)
    }

    @Test func thresholdAndScriptEligibilityMatchExistingGates() {
        #expect(OSAMatcher.search("Rame", in: index(["Rama"])).candidates.isEmpty)
        #expect(OSAMatcher.search("Rahul", in: index(["Rohil", "Rahil"])).candidates.map(\.matchedToken) == ["rahil"])
        #expect(OSAMatcher.search("Abcdefg", in: index(["Abcdexy", "Abcdefx"])).candidates.map(\.matchedToken) == ["abcdefx"])
        #expect(OSAMatcher.search("Abcdefgh", in: index(["Abcxefgi", "Abcxefij"])).candidates.map(\.matchedToken) == ["abcxefgi"])
        let snapshot = index(["Rahil", "सीमा Rahil", "Rahиl", "धर्मेंदर", "Марина"])
        for query in ["", " —_! ", "Rahu", "Rahul Kumar", "Rahul-Kumar", "Rahi1", "Rаhul", "धर्मेंद्र", "Маринаа"] {
            #expect(OSAMatcher.search(query, in: snapshot).candidates.isEmpty)
        }
        #expect(OSAMatcher.search("Rahul", in: snapshot).candidates.map(\.contact.id).sorted() == ["id-0", "id-1"])
    }

    @Test func normalizedUnicodeLatinTokensRetainOriginalRecord() {
        let result = OSAMatcher.search(" Røhul ", in: index(["Rœhul", "Røhæl"]))
        #expect(result.candidates.map(\.contact.displayName) == ["Røhæl", "Rœhul"])
        #expect(result.candidates.allSatisfy { $0.osaEditDistance == 1 && $0.normalizedSimilarity == 0.8 })
        #expect(OSAMatcher.search("Jósee", in: index(["José"])).candidates.first?.matchedToken == "jose")
    }

    @Test func strongerMatchesSuppressAllRecordsWithTheSameIdentifier() {
        let contacts = [
            ContactRecord(id: "exact", displayName: "Rahil"),
            ContactRecord(id: "exact", displayName: "Rahul"),
            ContactRecord(id: "token", displayName: "Rahil"),
            ContactRecord(id: "token", displayName: "Rahul Sen"),
            ContactRecord(id: "prefix", displayName: "Rahil"),
            ContactRecord(id: "prefix", displayName: "Rahula"),
            ContactRecord(id: "substring", displayName: "Rahil"),
            ContactRecord(id: "substring", displayName: "Xrahul"),
            ContactRecord(id: "fuzzy", displayName: "Rahil")
        ]
        for records in [contacts, Array(contacts.reversed())] {
            let snapshot = ContactSearchIndex(contacts: records)
            #expect(OSAMatcher.search("Rahul", in: snapshot).candidates.map(\.contact.id) == ["fuzzy"])
        }
    }

    @Test func duplicateIdentifiersAndDisplayNamesAreDeterministicallyRanked() {
        let contacts = [
            ContactRecord(id: "shared", displayName: "Dharmender"),
            ContactRecord(id: "shared", displayName: "Dharmendri"),
            ContactRecord(id: "b", displayName: "Dharmendri"),
            ContactRecord(id: "a", displayName: "Dharmendri"),
            ContactRecord(id: "a", displayName: "DHARMENDRI"),
            ContactRecord(id: "last", displayName: "Dharmender Dharmendru Dharmendri")
        ]
        let baseline = OSAMatcher.search("Dharmendra", in: ContactSearchIndex(contacts: contacts))
        #expect(baseline.candidates.map(\.contact.id) == ["last", "a", "b", "shared"])
        #expect(baseline.candidates.map(\.matchedToken) == Array(repeating: "dharmendri", count: 4))
        #expect(baseline.candidates.dropFirst().first?.contact.displayName == "DHARMENDRI")
        for offset in contacts.indices {
            let rotated = Array(contacts[offset...] + contacts[..<offset])
            #expect(OSAMatcher.search("Dharmendra", in: ContactSearchIndex(contacts: rotated)) == baseline)
        }
    }

    @Test func precomputedTokensPreserveBothMatcherResults() {
        let names = ["Rahil", "Rahil", "Rahul", "सीमा Rahil", "Rahиl", "Dharmender", "Dharmendri", "José", "Røhul", "Rœhul", "Rajiv", "Sharma", "Gaurav"]
        let plain = index(names)
        let prepared = index(names, prepared: true)
        for query in ["Rahul", "Dharmendra", "Josee", "Røhul", "Raijv", "Shamra", "Guarav", ""] {
            #expect(FuzzyMatcher.search(query, in: plain) == FuzzyMatcher.search(query, in: prepared))
            #expect(OSAMatcher.search(query, in: plain) == OSAMatcher.search(query, in: prepared))
            #expect(plain.search(query) == prepared.search(query))
        }
    }

    @Test func randomizedCandidateAcceptanceAndOrderingMatchIndependentReference() {
        var generator = OSAReference.Generator(state: 0xAA05A)
        let alphabet = Array("abcdeføłæ")
        var accepted = 0
        var rejected = 0
        for length in 4...12 {
            for _ in 0..<10 {
                let query = generator.word(length: length, alphabet: alphabet)
                let names = [query] + (1...12).map {
                    generator.edited(query, operations: $0 % 5, alphabet: alphabet)
                }
                let snapshot = index(names, prepared: length.isMultiple(of: 2))
                let budget = length < 5 ? 0 : (length < 8 ? 1 : 2)
                let reference = names.enumerated().compactMap { offset, token -> (id: String, token: String, distance: Int)? in
                    let distance = OSAReference.distance(query, token)
                    if distance > budget { rejected += 1 }
                    guard budget > 0, !token.contains(query), distance > 0, distance <= budget else { return nil }
                    return ("id-\(offset)", token, distance)
                }.sorted {
                    ($0.distance, $0.token, $0.id) < ($1.distance, $1.token, $1.id)
                }
                let actual = OSAMatcher.search(query, in: snapshot).candidates
                #expect(actual.map(\.contact.id) == reference.map(\.id))
                #expect(actual.map(\.osaEditDistance) == reference.map(\.distance))
                accepted += actual.count
            }
        }
        #expect(accepted > 0)
        #expect(rejected > 0)
    }

    @Test func ambiguityPreservesAllShortNameCandidatesIncludingDistinctDuplicates() {
        let set = OSAMatcher.search("Rahul", in: index(["Rahil", "Rahil", "Rakul"]))
        let assessment = OSAAmbiguityAssessment.assess(set)
        #expect(assessment.preferred.isEmpty)
        #expect(assessment.additional == set.candidates)
        #expect(assessment.combined == set.candidates)
        let duplicates = OSAMatcher.search("Rahul", in: index(["Rahil", "Rahil"]))
        let duplicateAssessment = OSAAmbiguityAssessment.assess(duplicates)
        #expect(duplicateAssessment.preferred == duplicates.candidates)
        #expect(duplicateAssessment.additional.isEmpty)
    }

    @Test func similarityFloorClassifiesAdditionalCandidatesWithoutDiscardingThem() {
        let set = OSAMatcher.search("Abcdefgh", in: index(["Abcxefgh", "Abcxefgi"]))
        let assessment = OSAAmbiguityAssessment.assess(set)
        #expect(assessment.preferred.map(\.matchedToken) == ["abcxefgh"])
        #expect(assessment.additional.map(\.matchedToken) == ["abcxefgi"])
        #expect(assessment.combined == assessment.preferred + assessment.additional)
        #expect(Set(assessment.combined.map(\.contact.id)) == Set(set.candidates.map(\.contact.id)))
    }

    @Test func ambiguityOfTwoEditOnlyClusterKeepsEveryCandidateAvailable() {
        let set = OSAMatcher.search("Abcdefghij", in: index(["Abxxefghij", "Abyyefghij"]))
        let assessment = OSAAmbiguityAssessment.assess(set)
        #expect(set.candidates.count == 2)
        #expect(assessment.preferred.isEmpty)
        #expect(assessment.additional == set.candidates)
        let unique = OSAMatcher.search("Abcdefghij", in: index(["Abxxefghij", "Abxxefghij"]))
        #expect(OSAAmbiguityAssessment.assess(unique).preferred == unique.candidates)
    }

    @Test func preferredSimilarityOrderingUsesTheLongerNormalizedTokenLength() {
        let result = OSAMatcher.search("Venkatesan", in: index(["Venkateshan Pillai", "Venkatesh Menon", "Venkateswar Dey"]))
        #expect(result.candidates.map(\.matchedToken) == ["venkateshan", "venkatesh", "venkateswar"])
        let assessment = OSAAmbiguityAssessment.assess(result)
        #expect(assessment.preferred.map(\.matchedToken) == ["venkateshan", "venkateswar", "venkatesh"])
        #expect(assessment.additional.isEmpty)
    }

    @Test func longMixedDistanceClusterPreservesPreferredDharmenderAndEmptyAssessment() {
        let set = OSAMatcher.search("Dharmendra", in: index(["Dharmender", "Dharmendri", "Dharamendra"]))
        let assessment = OSAAmbiguityAssessment.assess(set)
        #expect(assessment.preferred.map(\.matchedToken) == ["dharamendra", "dharmendri", "dharmender"])
        #expect(assessment.additional.isEmpty)
        let empty = OSAAmbiguityAssessment.assess(OSAMatcher.search("", in: index(["Rahil"])))
        #expect(empty.preferred.isEmpty && empty.additional.isEmpty && empty.combined.isEmpty)
    }
}

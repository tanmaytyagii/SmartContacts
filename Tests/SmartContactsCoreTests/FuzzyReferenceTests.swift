import SmartContactsCore
import Testing

struct FuzzyReferenceTests {
    // Full, unbounded matrix. Kept in tests so the production band is exercised
    // exclusively through the public search API.
    private func distance(_ lhs: String, _ rhs: String) -> Int {
        let left = Array(lhs)
        let right = Array(rhs)
        var matrix = Array(repeating: Array(repeating: 0, count: right.count + 1), count: left.count + 1)
        for row in 0...left.count { matrix[row][0] = row }
        for column in 0...right.count { matrix[0][column] = column }
        for (i, character) in left.enumerated() {
            for (j, other) in right.enumerated() {
                matrix[i + 1][j + 1] = min(
                    matrix[i][j + 1] + 1,
                    matrix[i + 1][j] + 1,
                    matrix[i][j] + (character == other ? 0 : 1)
                )
            }
        }
        return matrix[left.count][right.count]
    }

    private struct Generator {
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
                let position = next(characters.count)
                switch next(4) {
                case 0:
                    characters.insert(alphabet[next(alphabet.count)], at: position)
                case 1 where characters.count > 1:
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

    private func expected(_ query: String, contacts: [ContactRecord]) -> [FuzzyMatch] {
        let normalizedQuery = NameNormalizer.normalize(query)
        guard normalizedQuery.count >= 5 else { return [] }
        let budget = normalizedQuery.count < 8 ? 1 : 2
        let covered = Set(contacts.filter {
            NameNormalizer.normalize($0.displayName).contains(normalizedQuery)
        }.map(\.id))
        let ranked = contacts.compactMap { contact -> FuzzyMatch? in
            let token = NameNormalizer.normalize(contact.displayName)
            let edits = distance(normalizedQuery, token)
            guard !covered.contains(contact.id), edits > 0, edits <= budget else { return nil }
            return FuzzyMatch(contact: contact, matchedToken: token, editDistance: edits)
        }.sorted {
            let left = ($0.editDistance, $0.matchedToken, $0.contact.id)
            let right = ($1.editDistance, $1.matchedToken, $1.contact.id)
            if left != right { return left < right }
            return $0.contact.displayName.utf8.lexicographicallyPrecedes($1.contact.displayName.utf8)
        }
        var seen = Set<String>()
        return ranked.filter { seen.insert($0.contact.id).inserted }
    }

    private func compareRandomized(seed: UInt64, alphabet: [Character]) {
        var random = Generator(state: seed)
        var accepted = 0
        var outsideBudget = 0
        var insideBudget = 0
        for length in 4...13 {
            for iteration in 0..<24 {
                let query = random.word(length: length, alphabet: alphabet)
                var contacts = [ContactRecord(id: "exact", displayName: query)]
                for edits in 1...4 {
                    for candidate in 0..<3 {
                        let word = random.edited(query, operations: edits, alphabet: alphabet)
                        contacts.append(ContactRecord(id: "edit-\(edits)-\(candidate)", displayName: word))
                    }
                }
                contacts.append(ContactRecord(id: "random", displayName: random.word(
                    length: 3 + random.next(13), alphabet: alphabet
                )))
                let normalized = NameNormalizer.normalize(query)
                let budget = normalized.count < 5 ? 0 : (normalized.count < 8 ? 1 : 2)
                for contact in contacts {
                    let token = NameNormalizer.normalize(contact.displayName)
                    let edits = distance(normalized, token)
                    if !token.contains(normalized), edits > budget { outsideBudget += 1 }
                    if !token.contains(normalized), edits > 0, edits <= budget { insideBudget += 1 }
                }
                let reference = expected(query, contacts: contacts)
                let actual = FuzzyMatcher.search(query, in: ContactSearchIndex(contacts: contacts))
                #expect(actual == reference, "seed \(seed), length \(length), iteration \(iteration), query \(query)")
                let reversed = FuzzyMatcher.search(query, in: ContactSearchIndex(contacts: Array(contacts.reversed())))
                #expect(reversed == reference)
                #expect(Set(actual.map(\.contact.id)).count == actual.count)
                accepted += actual.count
            }
        }
        #expect(insideBudget > 0)
        #expect(outsideBudget > 0)
        #expect(accepted == insideBudget)
    }

    @Test func randomizedASCIICandidatesAgreeWithUnboundedReference() {
        compareRandomized(seed: 0x51C0, alphabet: Array("abcdefgijklmnopqrstu"))
    }

    @Test func randomizedUnicodeCandidatesAgreeWithUnboundedReference() {
        compareRandomized(seed: 0x19AC, alphabet: Array("aéøłæñüßbcd"))
    }

    @Test func referenceOrderingAndIdentifierCoverageAreIndependentOfInputOrder() {
        let contacts = [
            ContactRecord(id: "covered", displayName: "Dharmendra"),
            ContactRecord(id: "covered", displayName: "Dharmender"),
            ContactRecord(id: "shared", displayName: "Dharmender"),
            ContactRecord(id: "shared", displayName: "Dharmendri"),
            ContactRecord(id: "z", displayName: "Dharmendri"),
            ContactRecord(id: "a", displayName: "Dharmendri"),
            ContactRecord(id: "a", displayName: "DHARMENDRI"),
            ContactRecord(id: "other", displayName: "Dharmendro"),
            ContactRecord(id: "far", displayName: "Dharzzzzzz")
        ]
        let reference = expected("Dharmendra", contacts: contacts)
        #expect(reference.map(\.contact.id) == ["a", "shared", "z", "other"])
        for offset in contacts.indices {
            let rotated = Array(contacts[offset...] + contacts[..<offset])
            let actual = FuzzyMatcher.search("Dharmendra", in: ContactSearchIndex(contacts: rotated))
            #expect(actual == reference)
            #expect(actual.first?.contact.displayName == "DHARMENDRI")
            #expect(Set(actual.map(\.contact.id)).count == actual.count)
        }
    }

    @Test func canonicalUnicodeAndNonASCIILetterDistancesUseCharacters() {
        let contacts = [
            ContactRecord(id: "accent", displayName: "Rœhu\u{006C}\u{0301}"),
            ContactRecord(id: "one", displayName: "Røhæl"),
            ContactRecord(id: "two", displayName: "Ræhøl"),
            ContactRecord(id: "exact", displayName: "Røhul")
        ]
        let query = "Røhul"
        #expect(distance("ø", "œ") == 1)
        #expect(distance("é", "e\u{0301}") == 0)
        #expect(FuzzyMatcher.search(query, in: ContactSearchIndex(contacts: contacts)) == expected(query, contacts: contacts))
    }
}

import SmartContactsCore
import Testing

struct PhoneticEncoderTests {
    @Test func approvedNameVariantsGenerateTheSameKey() {
        for (left, right, expected) in [
            ("Pooja", "Puja", "puja"),
            ("Shivam", "Shiwam", "shivam"),
            ("Vikram", "Wikram", "vikram"),
            ("Tanmay", "Tanmai", "tanmai"),
            ("Geeta", "Gita", "gita"),
            ("Veenapani", "Winapani", "vinapani"),
            ("Vaani", "Wani", "vani"),
            ("Kapoor", "Kapur", "kapur")
        ] {
            #expect(PhoneticEncoder.encode(left) == expected)
            #expect(PhoneticEncoder.encode(right) == expected)
        }
    }

    @Test func canonicalNormalizationHandlesCaseWhitespaceAndLatinDiacritics() {
        #expect(PhoneticEncoder.encode("  PÓÓJA\t") == "puja")
        #expect(PhoneticEncoder.encode("Po\u{0301}oja") == "puja")
        #expect(PhoneticEncoder.encode("Tānmāy") == "tanmai")
        #expect(PhoneticEncoder.encode("Røhul") == "røhul")
        #expect(PhoneticEncoder.encode("Rohul") == "rohul")
        #expect(PhoneticEncoder.encode("Røhul") != PhoneticEncoder.encode("Rohul"))
    }

    @Test func vowelRunsAreConservativelyCollapsedWithoutMergingSingleVowels() {
        #expect(PhoneticEncoder.encode("Aaaarti") == "arti")
        #expect(PhoneticEncoder.encode("Niilam") == "nilam")
        #expect(PhoneticEncoder.encode("Puujha") == "pujha")
        for (left, right) in [("Sona", "Suna"), ("Meera", "Mera"), ("Gita", "Geta"), ("Varma", "Verma")] {
            #expect(PhoneticEncoder.encode(left) != PhoneticEncoder.encode(right))
        }
    }

    @Test func aspirationSibilantsAndConsonantGeminationRemainDistinct() {
        for (left, right) in [
            ("Bala", "Bhala"), ("Karan", "Kharan"), ("Dara", "Dhara"),
            ("Gana", "Ghana"), ("Shiva", "Siva"), ("Bhat", "Bhatt"),
            ("Bina", "Pina"), ("Lina", "Rina"), ("Sesha", "Sesa")
        ] {
            #expect(PhoneticEncoder.encode(left) != PhoneticEncoder.encode(right))
        }
        #expect(PhoneticEncoder.encode("Mayank") != PhoneticEncoder.encode("Maiank"))
    }

    @Test func unsupportedScriptsAndNonSingleTokensAreIneligible() {
        for input in ["धर्मेंद्र", "Марина", "Rаhul", "सीमा Menon", "Rahi1", "Rajiv Sen", "Rajiv-Sen", "Rahi🙂", "🙂🙂🙂🙂", ""] {
            #expect(PhoneticEncoder.encode(input) == nil)
        }
        #expect(PhoneticEncoder.encode("—_! ") == nil)
    }

    @Test func shortInputsAndShortEncodedKeysAreIneligible() {
        for input in ["O", "Om", "Sud", "Ooma", "aaaa", "Sood"] {
            #expect(PhoneticEncoder.encode(input) == nil)
        }
        #expect(PhoneticEncoder.encode("Puja") == "puja")
        #expect(PhoneticEncoder.encode("Pooja") == "puja")
    }

    @Test func deterministicKeysCanCollideForDifferentIdentitySpellings() {
        let first = PhoneticEncoder.encode("Puja")
        let different = PhoneticEncoder.encode("Poojaa")
        #expect(first == "puja")
        #expect(first == different)
        #expect(PhoneticEncoder.encode("Poojaa") == different)
    }
}

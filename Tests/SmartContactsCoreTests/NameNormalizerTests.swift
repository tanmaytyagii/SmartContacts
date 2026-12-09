import SmartContactsCore
import Testing

struct NameNormalizerTests {
    @Test func lowercasesLetters() {
        #expect(NameNormalizer.normalize("TANMAY") == "tanmay")
    }

    @Test func trimsLeadingAndTrailingWhitespace() {
        #expect(NameNormalizer.normalize("  Tanmay Tyagi  ") == "tanmay tyagi")
    }

    @Test func collapsesRepeatedInternalWhitespace() {
        #expect(NameNormalizer.normalize("Dharmendra   Kumar") == "dharmendra kumar")
    }

    @Test func treatsTabsNewlinesAndNonbreakingSpacesAsSeparators() {
        #expect(NameNormalizer.normalize("Tanmay\t\r\nTyagi") == "tanmay tyagi")
        #expect(NameNormalizer.normalize("Tanmay\u{00A0}Tyagi") == "tanmay tyagi")
    }

    @Test func handlesEmptyInput() {
        #expect(NameNormalizer.normalize("").isEmpty)
    }

    @Test func handlesWhitespaceOnlyInput() {
        #expect(NameNormalizer.normalize(" \t\n\r\u{00A0}").isEmpty)
    }

    @Test func treatsHyphensAndOtherPunctuationAsSeparators() {
        #expect(NameNormalizer.normalize("Tanmay-Tyagi") == "tanmay tyagi")
        #expect(NameNormalizer.normalize("“Tanmay‑Tyagi”, D’Angelo_Kumar।") == "tanmay tyagi d angelo kumar")
    }

    @Test func foldsLatinDiacritics() {
        #expect(NameNormalizer.normalize("José") == "jose")
        #expect(NameNormalizer.normalize("Ångström") == "angstrom")
        #expect(NameNormalizer.normalize("TẮM") == "tam")
    }

    @Test func canonicalEquivalentsProduceTheSameBytes() {
        let composedLatin = NameNormalizer.normalize("Jos\u{00E9}")
        let decomposedLatin = NameNormalizer.normalize("Jose\u{0301}")
        #expect(composedLatin.utf8.elementsEqual(decomposedLatin.utf8))
        #expect(composedLatin == "jose")

        let composedDevanagari = NameNormalizer.normalize("\u{0958}")
        let decomposedDevanagari = NameNormalizer.normalize("\u{0915}\u{093C}")
        #expect(composedDevanagari.utf8.elementsEqual(decomposedDevanagari.utf8))
        #expect(decomposedDevanagari.unicodeScalars.contains("\u{093C}"))
    }

    @Test func preservesHindiAndDevanagariText() {
        #expect(NameNormalizer.normalize("धर्मेंद्र") == "धर्मेंद्र")
    }

    @Test func normalizesMixedHindiAndEnglishNames() {
        #expect(NameNormalizer.normalize("  धर्मेंद्र‑JOSÉ  ") == "धर्मेंद्र jose")
    }

    @Test func isIdempotent() {
        let key = NameNormalizer.normalize("  ÅNA—राम\tJose\u{0301}  ")
        #expect(key == "ana राम jose")
        #expect(NameNormalizer.normalize(key).utf8.elementsEqual(key.utf8))
    }

    @Test func handlesPunctuationOnlyInput() {
        #expect(NameNormalizer.normalize("—_!…।").isEmpty)
    }

    @Test func preservesMeaningfulHindiVowelSignsAndCombiningMarks() {
        let longVowel = NameNormalizer.normalize("राम")
        let withoutVowelSign = NameNormalizer.normalize("रम")
        #expect(longVowel == "राम")
        #expect(withoutVowelSign == "रम")
        #expect(longVowel != withoutVowelSign)
        #expect(NameNormalizer.normalize("हिंदी") == "हिंदी")
        #expect(NameNormalizer.normalize("क़लम") != NameNormalizer.normalize("कलम"))
        #expect(NameNormalizer.normalize("A\u{093C}") == "a\u{093C}")
    }

    @Test func keepsTheOriginalNameSeparateFromItsKey() {
        let originalName = "  Jos\u{00E9}—राम  "
        let originalBytes = Array(originalName.utf8)

        let searchKey = NameNormalizer.normalize(originalName)

        #expect(searchKey == "jose राम")
        #expect(originalName.utf8.elementsEqual(originalBytes))
    }

    @Test func preservesDiacriticsInOtherScripts() {
        #expect(NameNormalizer.normalize("ΆΛΦΑ") == "άλφα")
        #expect(NameNormalizer.normalize("سَلَام") == "سَلَام")
    }

    @Test func preservesSymbolsAndNondiacriticMarks() {
        #expect(NameNormalizer.normalize("A+B") == "a+b")
        #expect(NameNormalizer.normalize("A\u{20DD}") == "a\u{20DD}")
    }
}

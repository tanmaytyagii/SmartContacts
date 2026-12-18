import SmartContactsCore
import Testing

struct TransliterationEngineTests {
    @Test func requiredHindiTokensHaveExpectedCommonLatinKeys() {
        for (devanagari, roman) in [
            ("धर्मेंद्र", "dharmendra"), ("राहुल", "rahul"), ("अमित", "amit"),
            ("पूजा", "pooja"), ("शिवम", "shivam"), ("कृष्ण", "krishna"),
            ("शर्मा", "sharma"), ("गुप्ता", "gupta"), ("कुमार", "kumar")
        ] {
            let result = TransliterationEngine.keys(for: devanagari)
            #expect(result?.script == .devanagari)
            #expect(result?.keys.contains { $0.value == roman } == true, "\(devanagari) → \(roman)")
            #expect(result?.normalizedToken == NameNormalizer.normalize(devanagari))
        }
    }

    @Test func latinKeyUsesExistingNormalizationAndRetainsOtherLetters() {
        let token = TransliterationEngine.keys(for: "  Pūjā\t")
        #expect(token?.script == .latin)
        #expect(token?.normalizedToken == "puja")
        #expect(token?.literalKey == "puja")
        #expect(token?.keys.map(\.value) == ["puja"])
        #expect(TransliterationEngine.keys(for: "Røhul")?.literalKey == "røhul")
    }

    @Test func explicitVowelSignsRemainDistinctInWrittenKeyAndOriginalScript() {
        let long = TransliterationEngine.keys(for: "राम")
        let short = TransliterationEngine.keys(for: "रम")
        #expect(long?.normalizedToken == "राम")
        #expect(short?.normalizedToken == "रम")
        #expect(long?.literalKey == "raama")
        #expect(short?.literalKey == "rama")
        #expect(long?.keys.contains { $0.value == "raam" } == true)
        #expect(short?.keys.contains { $0.value == "raam" } == false)
        #expect(long?.keys.contains { $0.value == "ram" } == true)
        #expect(short?.keys.contains { $0.value == "ram" } == true)
        #expect(TransliterationEngine.keys(for: "गुरु")?.literalKey == "guru")
        #expect(TransliterationEngine.keys(for: "गुरू")?.literalKey == "guroo")
        #expect(TransliterationEngine.keys(for: "री")?.literalKey == "ree")
        #expect(TransliterationEngine.keys(for: "रै")?.literalKey == "rai")
    }

    @Test func independentVowelsAndAspiratedConsonantsHaveExplicitMappings() {
        #expect(TransliterationEngine.keys(for: "ईशान")?.literalKey == "eeshaana")
        #expect(TransliterationEngine.keys(for: "ऋषि")?.literalKey == "rishi")
        #expect(TransliterationEngine.keys(for: "खान")?.literalKey == "khaana")
        #expect(TransliterationEngine.keys(for: "कान")?.literalKey == "kaana")
        #expect(TransliterationEngine.keys(for: "सक्ति")?.literalKey == "sakti")
        #expect(TransliterationEngine.keys(for: "शक्ति")?.literalKey == "shakti")
    }

    @Test func nuktaCanonicalEquivalenceAndOriginalPreservation() {
        let composed = TransliterationEngine.keys(for: "क़मर")
        let decomposed = TransliterationEngine.keys(for: "क़मर")
        #expect(composed == decomposed)
        #expect(composed?.normalizedToken.unicodeScalars.contains { $0.value == 0x093C } == true)
        #expect(decomposed?.literalKey == "qamara")
        #expect(TransliterationEngine.keys(for: "कमर")?.literalKey == "kamara")
        #expect(TransliterationEngine.keys(for: "फ़ैज़")?.literalKey == "faiza")
        #expect(TransliterationEngine.keys(for: "फैज")?.literalKey == "phaija")
    }

    @Test func viramaAndConjunctsHaveExplicitBehavior() {
        #expect(TransliterationEngine.keys(for: "क्")?.literalKey == "k")
        #expect(TransliterationEngine.keys(for: "क")?.literalKey == "ka")
        #expect(TransliterationEngine.keys(for: "क्ष")?.literalKey == "ksha")
        #expect(TransliterationEngine.keys(for: "क्\u{200D}ष")?.literalKey == "ksha")
        #expect(TransliterationEngine.keys(for: "क्\u{200C}ष")?.literalKey == "ksha")
        #expect(TransliterationEngine.keys(for: "कष")?.literalKey == "kasha")
        #expect(TransliterationEngine.keys(for: "त्र")?.literalKey == "tra")
        #expect(TransliterationEngine.keys(for: "प्रज्ञा")?.keys.contains { $0.value == "pragya" } == true)
    }

    @Test func inherentSchwaAdjustmentsAreSourceAwareAndEvidenceIsExplicit() {
        let rahul = TransliterationEngine.keys(for: "राहुल")
        #expect(rahul?.literalKey == "raahula")
        let common = rahul?.keys.first { $0.value == "rahul" }
        #expect(common?.adjustments.contains(.shortenedAA) == true)
        #expect(common?.adjustments.contains(.omittedFinalSchwa) == true)
        let vimla = TransliterationEngine.keys(for: "विमला")
        #expect(vimla?.literalKey == "vimalaa")
        #expect(vimla?.keys.first { $0.value == "vimla" }?.adjustments.contains(.omittedMedialSchwa) == true)
        #expect(TransliterationEngine.keys(for: "शर्मा")?.keys.contains { $0.value == "sharm" } == false)
    }

    @Test func deterministicVariantGenerationIsBoundedAndDeduplicated() {
        let value = "कामीनूवाला"
        let first = TransliterationEngine.keys(for: value)
        #expect(first == TransliterationEngine.keys(for: value))
        #expect((first?.keys.count ?? 0) > 1)
        #expect((first?.keys.count ?? 0) <= 32)
        #expect(Set(first?.keys.map(\.value) ?? []).count == first?.keys.count)
        #expect(first?.keys.first?.adjustments.isEmpty == true)
    }

    @Test func unsupportedScriptsMixedTokensAndMalformedOrthographyAbstain() {
        for value in ["", "—_!", "Марина", "محمد", "ગુજરાતી", "रामa", "Rаhul",
                      "राम शर्मा", "क्ा", "ा", "ं", "क़़", "ग़", "क\u{200D}ष", "राहुल🙂", "१२"] {
            #expect(TransliterationEngine.keys(for: value) == nil, "\(value)")
        }
    }
}

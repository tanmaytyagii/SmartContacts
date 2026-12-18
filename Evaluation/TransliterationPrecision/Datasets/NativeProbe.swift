import Foundation

// Standalone local Foundation probe, for reproducible development research.
// The curated fixture uses Devanagari and ASCII Latin tokens. Production
// matching applies its existing NameNormalizer, including punctuation rules.
let arguments = CommandLine.arguments
guard arguments.count == 3 else {
    fatalError("Usage: swift NativeProbe.swift <development-fixture> <native-keys.json>")
}
let data = try Data(contentsOf: URL(fileURLWithPath: arguments[1]))
let fixture = try JSONSerialization.jsonObject(with: data) as! [String: Any]
let contacts = fixture["contacts"] as! [[String: Any]]
let queries = fixture["queries"] as! [[String: Any]]
let strings = contacts.compactMap { $0["displayName"] as? String }
    + queries.compactMap { $0["query"] as? String }
let tokens = Set(strings.flatMap { $0.split(whereSeparator: { $0.isWhitespace }).map(String.init) })
var output: [String: String] = [:]
for token in tokens.sorted() {
    let normalized = token.precomposedStringWithCanonicalMapping.lowercased()
    guard normalized.unicodeScalars.allSatisfy({
        (0x0900...0x097F).contains($0.value) || $0.value == 0x200D || $0.value == 0x200C
    }), let latin = normalized.applyingTransform(StringTransform("Devanagari-Latin"), reverse: false),
       let folded = latin.applyingTransform(.stripDiacritics, reverse: false) else { continue }
    output[normalized] = folded.lowercased().precomposedStringWithCanonicalMapping
}
let encoder = JSONEncoder()
encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
try encoder.encode(output).write(to: URL(fileURLWithPath: arguments[2]), options: .atomic)

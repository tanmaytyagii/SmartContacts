# SmartContactsCore

SmartContactsCore is a local Swift library for deriving contact search keys and searching caller-supplied records. The library uses Swift and Foundation and has no dependency on SwiftUI or the Contacts framework.

## Architecture and API

The `SmartContactsCore` library target provides `ContactRecord`, `SearchResult`, `NameNormalizer`, and `ExactPartialMatcher`. The `SmartContactsCoreTests` target exercises the public API with synthetic inputs.

A `ContactRecord` holds an original display name and a caller-supplied stable string identifier. Distinct identifiers can share a display name. A `SearchResult` contains the original record and its strongest `MatchType`.

```swift
import SmartContactsCore

let originalName = "  José‑राम  "
let searchKey = NameNormalizer.normalize(originalName) // "jose राम"
```

## Normalization rules

- Canonically normalize the string, then use Swift’s locale-independent Unicode lowercase mapping.
- Canonically decompose the lowercase result. Remove consecutive Unicode diacritic marks used with Latin only when they immediately follow a Latin-script base. Preserve other marks, including Devanagari vowel signs, virama, anusvara, and nukta. `राम` and `रम` produce distinct keys.
- Treat Unicode whitespace and Foundation’s Unicode punctuation character set as separators. This includes tabs, line breaks, nonbreaking spaces, hyphens, apostrophes, and underscores. Trim leading and trailing separators and join tokens with one ASCII space. Empty input and input consisting only of separators produce an empty key.
- Return the key in Unicode canonical composition form (NFC). Symbols and non-diacritic combining marks are preserved.

## Matching and ranking

The matcher uses `NameNormalizer` for both the query and each display name. An empty normalized query returns an empty result list. The first applicable match determines a record’s rank.

1. **Exact normalized full name** when the query equals the entire normalized name.
2. **Exact token** when the query equals one space-delimited token.
3. **Token prefix** when the query starts the full normalized name or any single token.
4. **Substring** when the query occurs anywhere as a contiguous sequence of characters in the normalized name.

A substring can cross a token boundary when the query includes the corresponding normalized space. For `Ina José Ram`, both `na jo` and `na‑jo` normalize to a substring match. `najo` has no match because the normalized name contains a space at that boundary. Multiword searches follow the original name order.

Within a rank, results sort by normalized name and then by identifier in ascending Swift `String` order. When a repeated identifier also has the same rank and normalized key, original display-name UTF-8 bytes break the remaining tie. The matcher returns the first result for each identifier after sorting.

```swift
import SmartContactsCore

let contacts = [
    ContactRecord(id: "c-04", displayName: "Aavara"),
    ContactRecord(id: "c-03", displayName: "Ivo Avani"),
    ContactRecord(id: "c-02", displayName: "Zia Ava"),
    ContactRecord(id: "c-01", displayName: "Ava")
]

let matches = ExactPartialMatcher.search("  AVA  ", in: contacts)
// Ava (.exactFullName), Zia Ava (.exactToken), Ivo Avani (.tokenPrefix),
// Aavara (.substring)
```

## Build and test

Run the following in zsh or Bash from the package root. These are the commands verified on Apple silicon with macOS 26.2 and Swift 6.3.3 from Apple’s Command Line Tools. The shell variables and search paths apply only to these commands, and caches stay under `.build`.

```sh
(
  set -eu
  mkdir -p .build/module-cache
  swiftpm_paths=(
    --cache-path "$PWD/.build/swiftpm-cache"
    --config-path "$PWD/.build/swiftpm-config"
    --security-path "$PWD/.build/swiftpm-security"
  )
  clt_developer='/Library/Developer/CommandLineTools/Library/Developer'

  env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift build "${swiftpm_paths[@]}"

  env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift test "${swiftpm_paths[@]}" \
    --disable-xctest --enable-swift-testing \
    -Xswiftc -F -Xswiftc "$clt_developer/Frameworks" \
    -Xlinker -rpath -Xlinker "$clt_developer/Frameworks" \
    -Xlinker -rpath -Xlinker "$clt_developer/usr/lib"
)
```

`--disable-xctest` selects Swift Testing on this Command Line Tools installation, which lacks XCTest. The test suite contains Swift Testing cases. The deployed library target uses Foundation and the Swift standard library.

## Limits and pending verification

- Search keys can collide. For example, `José` and `Jose` share a key. Use the original name for display and a separate identifier for identity.
- Case conversion and accent folding preserve letter identities such as `ß`, `æ`, `ø`, and `ł`. Punctuation-based token boundaries are the same for every language.
- Each search scans the supplied records, derives fresh keys, and sorts the matches. Multiword queries match contiguous text in name order. Browsing an unfiltered collection is a separate responsibility.
- The package manifest declares a provisional iOS 18 target and a macOS 14 minimum. Verification so far covers macOS 26.2 on Apple silicon. XCTest and iOS build and test verification remain pending until full Xcode is available.

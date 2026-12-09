# SmartContactsCore

SmartContactsCore is a local Swift library for deriving contact search keys. The library uses Swift and Foundation. It accepts name strings from the caller and has no dependency on SwiftUI or the Contacts framework.

## Architecture and API

The `SmartContactsCore` library target contains `NameNormalizer`. The `SmartContactsCoreTests` target exercises the public API with synthetic inputs. Keep the original name for display and use the derived key for search.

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
- The package manifest declares a provisional iOS 18 target and a macOS 14 minimum. Verification so far covers macOS 26.2 on Apple silicon. XCTest and iOS build and test verification remain pending until full Xcode is available.

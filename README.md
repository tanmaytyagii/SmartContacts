<p align="center">
  <img src="assets/readme/wordmark.svg" width="692" alt="SmartContacts">
</p>

<h1 align="center">Find the person, not just the spelling.</h1>

<p align="center">
  A privacy-first contact search engine written in Swift for a future native iPhone app.<br>
  Discover names across typing errors, phonetic spelling variants and Hindi–English transliteration.
</p>

<p align="center">
  <img src="assets/readme/swift.svg" alt="Verified with Swift 6.3.3 on macOS">
  <img src="assets/readme/swiftpm.svg" alt="Swift Package Manager library">
  <img src="assets/readme/tests.svg" alt="188 of 188 macOS tests pass in debug and release">
  <img src="assets/readme/ios.svg" alt="iOS 18 and later application planned">
  <img src="assets/readme/privacy.svg" alt="On-device, in-memory search core">
</p>

<p align="center">
  <a href="#product-preview">Preview</a> ·
  <a href="#search-in-action">Demo</a> ·
  <a href="#capabilities">Capabilities</a> ·
  <a href="#architecture">Architecture</a> ·
  <a href="#engineering-evidence">Evaluation</a> ·
  <a href="#getting-started">Getting started</a> ·
  <a href="#roadmap">Roadmap</a>
</p>

## Product Preview

> High-fidelity UI concepts illustrating the planned SmartContacts iOS experience. The underlying search engine is implemented and tested; native iOS application development is in progress.

<p align="center">
  <img src="assets/readme/app-preview/hero-showcase.webp" width="100%" alt="Three iPhone concepts showing SmartContacts onboarding, an alphabetical contact list with favorites, and a search for Dharmendra.">
</p>

<p align="center">
  <a href="assets/readme/app-preview/onboarding.webp">Welcome</a> ·
  <a href="assets/readme/app-preview/contacts-home.webp">Contacts</a> ·
  <a href="assets/readme/app-preview/fuzzy-search.webp">Search</a> ·
  <a href="assets/readme/app-preview/light-dark-comparison.webp">Light and dark</a>
</p>

**Find contacts despite spelling differences.** In this [synthetic example](Evaluation/RankingPrecision/Phase5BResults.md#3-original-dharmendradharmender-startup-problem), a search for **Dharmendra** returns Dharmendra Das first and **Dharmender Sethi** fourth, under *More possible matches*.

<p align="center">
  <a href="assets/readme/app-preview/phonetic-search.webp"><img src="assets/readme/app-preview/phonetic-search.webp" width="31%" alt="Phonetic search examples showing Pooja finding Puja, Shivam finding Shiwam, and Tanmay finding Tanmai."></a>
  <a href="assets/readme/app-preview/multilingual-search.webp"><img src="assets/readme/app-preview/multilingual-search.webp" width="31%" alt="Hindi and English search examples showing Rahul Sharma finding राहुल शर्मा and धर्मेंद्र finding Dharmendra."></a>
  <a href="assets/readme/app-preview/privacy-settings.webp"><img src="assets/readme/app-preview/privacy-settings.webp" width="31%" alt="Proposed settings for on-device search, contact permissions, and appearance."></a>
</p>

- **Search by pronunciation.** Type Pooja to find Puja, Shivam to find Shiwam, or Tanmay to find Tanmai.
- **Switch effortlessly between Hindi and English.** [Rahul Sharma → राहुल शर्मा · धर्मेंद्र → Dharmendra](assets/readme/app-preview/hindi-english.webp)
- **Designed to keep your contacts private.** The core searches in memory. The planned app will work without an account or contact uploads.

<details>
<summary><strong>Watch the walkthrough and preview the planned contact card</strong></summary>

<p align="center">
  <img src="assets/readme/app-preview/app-walkthrough.gif" width="38%" alt="Animated concept showing Dharmendra being typed and three additional matches expanding below Dharmendra Das.">
  <img src="assets/readme/app-preview/contact-details.webp" width="38%" alt="Planned contact details for Dharmender Sethi with a non-dialable placeholder number, Call and Message actions, and the spelling explanation.">
</p>

[View the final search results without motion](assets/readme/app-preview/fuzzy-search.webp) · [Open the contact card](assets/readme/app-preview/contact-details.webp)

The names and portraits are synthetic. Apple Contacts access, calling, and messaging are planned app features.

</details>

> **Development status** — The Swift search library is verified on macOS through Phase 5B. Ranking remains experimental. The iOS app is in the design phase, with SwiftUI implementation, an Xcode build with the iOS SDK, and simulator verification still ahead.

## Search in action

<p align="center">
  <img src="assets/readme/search-demo.gif" width="640" alt="Conceptual search engine demonstration using separate synthetic contact snapshots: Dharmendra finds Dharmender, Shamra finds Sharma, Shiwam finds Shivam, Pooja finds Puja, धर्मेंद्र finds Dharmendra, and Rahul Sharma finds राहुल शर्मा. Rahul returns Rahil and Rakul as additional matches with no primary result.">
</p>

Conceptual animation of results verified against SmartContactsCore with separate synthetic snapshots. Results depend on the contacts supplied to the engine.

[View the static examples](assets/readme/search-examples.png) for a motion-free alternative.

## Why SmartContacts

Names are often entered as they sound, and an accidental keystroke can make a familiar contact difficult to find. Indian names are especially interesting for search because the same name may have several common Roman spellings, and a contact may be stored in Devanagari while the person searching types in Latin script, or vice versa.

SmartContacts aims to make that lookup more forgiving. The engine combines exact, approximate spelling, phonetic and cross-script evidence while retaining each contact's original display name and stable identifier.

The privacy-first design keeps caller-supplied records in an immutable, in-memory search snapshot. The core uses Swift and Foundation, with zero external production package dependencies, no network service and no contact-store access. The future app can perform the same search locally on iPhone after iOS verification.

## Capabilities

| Implemented in SmartContactsCore | What it provides |
|---|---|
| **Unicode-aware normalization** | Unicode lowercase mapping, Latin accent folding and separator normalization while preserving relevant Devanagari marks. |
| **Exact and partial matching** | Exact full names, exact tokens, prefixes and contiguous substrings. |
| **Immutable search snapshots** | Reuse normalized names across queries and rebuild when records change. |
| **Bounded Levenshtein** | Standalone fuzzy matching with limited insertions, deletions and substitutions. |
| **Optimal String Alignment (OSA)** | Approximate matching that counts an adjacent transposition as one edit. |
| **Indian-name phonetic encoding** | Conservative Latin-script spelling equivalence for variants such as Pooja and Puja. |
| **Bidirectional Hindi–English transliteration** | Supported Devanagari and Latin name tokens, including contiguous multiword alignments. |
| **Unified evidence aggregation** | Merge evidence by stable identifier while preserving distinct contacts sharing a name. |
| **Experimental relevance ranking** | Deterministic evidence tiers, edit-structure tie-breaks and primary/additional result groups. |

Illustrative results from the synthetic examples above.

| Search query | Retrieved display name | Matching evidence |
|---|---|---|
| Dharmendra | Dharmender | OSA, two edits |
| Shamra | Sharma | OSA, adjacent transposition |
| Shiwam | Shivam | Phonetic and OSA evidence |
| Pooja | Puja | Phonetic key equivalence |
| धर्मेंद्र | Dharmendra | Devanagari to Latin |
| Rahul Sharma | राहुल शर्मा | Latin to Devanagari |

The standalone fuzzy APIs, transliteration rules, thresholds and detailed ranking contract are documented in the [core engineering reference](docs/core-reference.md).

## Architecture

<p align="center">
  <img src="assets/readme/architecture.svg" width="600" alt="Architecture of the local Swift library. A user query is normalized and caller-supplied contact records form an immutable ContactSearchIndex. SearchEngine retrieves exact and partial, OSA, phonetic and transliteration candidates, merges evidence by stable contact ID, then SearchRanker returns primary and additional results.">
</p>

The unified pipeline normalizes the query once, checks direct coverage, then retrieves OSA, phonetic and cross-script candidates for uncovered identifiers. Levenshtein remains available through its standalone API. OSA provides unified fuzzy evidence without counting correlated edit distances twice.

`SearchEngine.retrieve` and `SearchRanker.rank` also expose retrieval and ranking separately. The ranker uses ordinal evidence categories and deterministic tie-breaks. A stronger group can qualify as `primary`, and plausible and weak alternatives remain accessible through `additional`. When evidence is ambiguous, the primary list can be empty.

**Application boundary.** `SmartContactsCore` is the existing library. The planned SwiftUI app will manage interactions and local contact snapshots and consume the public search API. Apple Contacts integration, app navigation and real-device verification are future milestones.

## Engineering evidence

The repository includes 188 Swift Testing cases across 14 suites covering Unicode normalization, exact matching, bounded distances, randomized reference checks, phonetic and transliteration rules, evidence aggregation and ranking regressions. The complete suite was verified in debug and release on macOS 26.2, Apple M4, Swift 6.3.3.

### Search relevance

The Phase 5B policy was selected on a synthetic development set and frozen before evaluation on a separate held-out set. The held-out challenge contains **523 contacts and 116 queries**, including 56 answerable queries, 24 typing-error queries and 62 labeled relevant query/contact pairs.

| Metric | Phase 5A ranker | Phase 5B ranker |
|---|---:|---:|
| Overall Top-1 accuracy (56 answerable queries) | 30.36% | **48.21%** |
| Typing-error Top-1 accuracy (24 queries) | 16.67% | **54.17%** |
| Mean reciprocal rank | 0.565 | **0.690** |
| Combined recall (59/62 relevant pairs) | 95.16% | 95.16% |
| Combined precision | 24.28% | 24.28% |
| Primary precision | 27.63% | 34.62% |
| Primary recall | 33.87% | 29.03% |

The full ranked list preserves candidate recall. Primary recall falls, and typing-only primary precision declines from 33.33% to 26.67%. These deliberately difficult synthetic fixtures measure ranking behavior under ambiguity. Population-level search accuracy remains unknown.

On the **previously scored Phase 5A held-out regression fixture** (400 contacts, 104 queries), typing Top-1 recovered from 1/7 to 5/7 and overall Top-1 improved from 32/50 to 37/50. This is a separate historical regression dataset.

[Phase 5B report](Evaluation/RankingPrecision/Phase5BResults.md) · [Research protocol](Evaluation/RankingPrecision/ResearchPlan.md) · [Machine-readable metrics](Evaluation/RankingPrecision/Phase5BMetrics.json)

### Release performance

Phase 5B unified search, measured on an Apple M4 Mac (16 GiB unified memory, macOS 26.2, Swift 6.3.3). The matched synthetic workload uses 12 repeated queries, two warm-up rounds and five measured rounds (60 timed samples per size).

| Contacts | Median latency | P95 latency | Peak process RSS |
|---:|---:|---:|---:|
| 100 | 2.28 ms | 2.93 ms | 8.62 MiB |
| 1,000 | 22.02 ms | 27.26 ms | 9.33 MiB |
| 10,000 | 224.59 ms | 254.85 ms | 14.27 MiB |

At 10,000 contacts, isolated ranking took 1.14 ms median. Candidate retrieval dominates latency. Peak RSS includes the runtime and input allocations. Physical iPhone performance has yet to be measured.

[Benchmark methodology and reproduction commands](Evaluation/RankingPrecision/README.md#reproduce-the-baseline-executable-and-benchmark)

## Getting started

### Technology stack

- Swift 6, Foundation and Swift Package Manager
- Swift Testing for the core verification suite
- SwiftUI, Apple Contacts and XCTest planned for the iOS application

The package declares Swift tools 6.0, iOS 18 and macOS 14 minimums. The verified build environment is macOS 26.2 with Swift 6.3.3 from Apple's Command Line Tools. Full Xcode and iOS SDK verification are pending.

### Clone and build

```sh
git clone https://github.com/tanmaytyagii/SmartContacts.git
cd SmartContacts
```

Run the verified commands below from the repository root using zsh or Bash on the documented Command Line Tools installation. Caches stay under `.build`.

<details>
<summary><strong>Build and run the full test suite (debug and release)</strong></summary>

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

  for configuration in debug release; do
    env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift build \
      -c "$configuration" "${swiftpm_paths[@]}"

    env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift test \
      -c "$configuration" "${swiftpm_paths[@]}" \
      --disable-xctest --enable-swift-testing \
      -Xswiftc -F -Xswiftc "$clt_developer/Frameworks" \
      -Xlinker -rpath -Xlinker "$clt_developer/Frameworks" \
      -Xlinker -rpath -Xlinker "$clt_developer/usr/lib"
  done
)
```

`--disable-xctest` selects Swift Testing on this particular CLT installation, which lacks XCTest. All 188 tests are Swift Testing cases.

</details>

### Search API

Import the `SmartContactsCore` library product from a Swift target that depends on it. Here is a small synthetic example with an explicit stable identifier per contact.

```swift
import SmartContactsCore

let contacts = [
    ContactRecord(id: "a", displayName: "Dharmender"),
    ContactRecord(id: "b", displayName: "Shivam"),
    ContactRecord(id: "c", displayName: "राहुल शर्मा")
]

let index = ContactSearchIndex(contacts: contacts)
let response = SearchEngine.search("Shiwam", in: index)

for result in response.primary {
    print(result.contact.displayName, result.reason)
}
// Shivam phoneticAndOSA

let alternatives = response.additional
let allResults = response.combined
```

Keep `additional` accessible even when `primary` is empty. Use the original display record for presentation. The rank reason and underlying matching evidence are explanations of name similarity, with no calibrated confidence.

[Complete API and normalization reference](docs/core-reference.md)

### Project structure

```text
SmartContacts/
├── Package.swift
├── Sources/SmartContactsCore/       # Production search library
├── Tests/SmartContactsCoreTests/     # Swift Testing suites
├── Evaluation/                      # Offline synthetic research
│   ├── FuzzyPrecision/
│   ├── PhoneticPrecision/
│   ├── TransliterationPrecision/
│   ├── UnifiedPrecision/
│   └── RankingPrecision/
├── docs/                            # Detailed engineering reference
└── assets/readme/                   # Original repository visuals
```

## Engineering documentation

The separate reference retains the detailed matching rules, examples and benchmark history. Every research phase maintains its original protocol, results and reproducibility instructions.

| Milestone | Engineering report | Reproduce |
|---|---|---|
| Phase 2B · Fuzzy precision | [Results](Evaluation/FuzzyPrecision/Phase2BResults.md) | [Instructions](Evaluation/FuzzyPrecision/README.md#phase-2b-research-protocol) |
| Phase 2C · OSA | [Results](Evaluation/FuzzyPrecision/Phase2CResults.md) | [Instructions](Evaluation/FuzzyPrecision/README.md#phase-2c-production-osa-evaluation-and-matched-preparation-benchmarks) |
| Phase 3A · Phonetic matching | [Results](Evaluation/PhoneticPrecision/Phase3AResults.md) | [Instructions](Evaluation/PhoneticPrecision/README.md) |
| Phase 4A · Transliteration | [Results](Evaluation/TransliterationPrecision/Phase4AResults.md) | [Instructions](Evaluation/TransliterationPrecision/README.md) |
| Phase 5A · Unified search | [Results](Evaluation/UnifiedPrecision/Phase5AResults.md) | [Instructions](Evaluation/UnifiedPrecision/README.md) |
| Phase 5B · Ranking and ambiguity | [Results](Evaluation/RankingPrecision/Phase5BResults.md) | [Instructions](Evaluation/RankingPrecision/README.md) |

[Core engineering reference](docs/core-reference.md) covers the complete current library contract.

## Known limitations

- Fuzzy and phonetic lookup focus on eligible single Latin tokens. Supported transliteration has finite spelling rules, and broader Hindi orthography, Romanizations and approximate multiword errors remain research opportunities.
- Different contacts can share normalized or phonetic keys. The ranker cannot reliably infer a person's identity from name evidence alone. In the legacy Dharmendra query with competing similar names, Dharmender remains an additional candidate at rank four.
- Phase 5B restored typing accuracy on the historical regression fixture, but three previously correct first results in the older fuzzy-development spelling-variant category were lost (two net overall). On the new challenge data, direct-prefix competitors still outrank intended transpositions.
- Large snapshots are scanned and refreshed in memory. Responsiveness, energy use and memory consumption on iPhone remain unverified.

## Roadmap

**Completed — library and evaluation**

- [x] Unicode-aware normalization and exact/partial search
- [x] Immutable contact snapshots and bounded Levenshtein / OSA
- [x] Indian-name phonetic and Hindi–English cross-script retrieval
- [x] Unified search evidence and initial ranking improvements
- [x] Reproducible synthetic quality and macOS performance evaluation

**Planned — native iOS product**

- [ ] Full Xcode setup, iOS SDK build and simulator verification
- [ ] Fixture-backed SwiftUI application and accessible search screen
- [ ] Apple Contacts integration with appropriate permissions
- [ ] Physical-device testing, performance and relevance improvements
- [ ] TestFlight testing and feedback
- [ ] App Store release

The repository currently delivers the search library and research infrastructure. Native app distribution is a future milestone.

# SmartContactsCore engineering reference

[Back to the project overview](../README.md). The detailed API, matching rules and benchmark history below preserve the prior repository README.

SmartContactsCore is a local Swift library for deriving contact search keys and searching caller-supplied records. The library uses Swift and Foundation and has no dependency on SwiftUI or the Contacts framework.

## Architecture and API

The `SmartContactsCore` library target provides `ContactRecord`, `SearchResult`, `NameNormalizer`, `ExactPartialMatcher`, `ContactSearchIndex`, `FuzzyMatcher`, `FuzzyMatch`, `OptimalStringAlignment`, `OSAMatcher`, `OSAMatch`, `OSACandidateSet`, `OSAAmbiguityAssessment`, `PhoneticEncoder`, `PhoneticMatcher`, `PhoneticMatch`, `TransliterationEngine`, `TransliterationToken`, `TransliterationKey`, `TransliterationScript`, `TransliterationAdjustment`, `TransliterationMatcher`, `TransliterationMatch`, and `TransliterationEvidence`. The `SmartContactsCoreTests` target exercises the public API with synthetic inputs.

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

The exact/partial search APIs use `NameNormalizer` for queries and display names. An empty normalized query returns an empty result list. The first applicable match determines a record’s rank.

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

## Immutable search snapshots

`ContactSearchIndex` is a `Sendable` value type. Its initializer stores each original `ContactRecord` alongside its normalized name in memory. Each search normalizes the query once and uses the same matching, ranking, and deduplication code as `ExactPartialMatcher`. The original display names remain available in results.

Use `ExactPartialMatcher.search` for a one-off search or reuse a snapshot when searching the same records repeatedly. Build a new snapshot from the complete updated collection after an add, rename, or removal. Keep the identifier stable for a rename. The old snapshot remains valid for readers that still hold it.

```swift
let before = ContactSearchIndex(contacts: [
    ContactRecord(id: "c-01", displayName: "Ava Reed")
])
let after = ContactSearchIndex(contacts: [
    ContactRecord(id: "c-01", displayName: "Ava Vale"),
    ContactRecord(id: "c-02", displayName: "Nia Bell")
])

before.search("Reed") // Ava Reed
after.search("Reed")  // []
after.search("Vale")  // Ava Vale, same identifier
```

Construction normalizes the full collection upfront and retains one entry and normalized key per record. Repeated queries reuse those keys, while each query still scans the snapshot and sorts all matches. Keeping the old and new snapshots live during refresh temporarily retains both sets of keys. Snapshots have an in-memory lifetime.

In a macOS release benchmark with 10,000 synthetic records, median latency for ten queries was about 728 ms through `ExactPartialMatcher` and 165 ms through a reused snapshot. Building the snapshot and then running those queries took about 218 ms and the snapshot retained about 1.03 MiB of additional heap. Device performance remains to be measured.

## Fuzzy matching

`FuzzyMatcher.search(_:in:)` takes an existing `ContactSearchIndex` and returns a separate `[FuzzyMatch]`. Each result has the original record, the normalized token that matched, and its edit distance. The matcher normalizes the query once and reuses the snapshot’s normalized names.

```swift
let index = ContactSearchIndex(contacts: [
    ContactRecord(id: "c-01", displayName: "Dharmender")
])
let fuzzy = FuzzyMatcher.search("Dharmendra", in: index)
// Dharmender, matched token "dharmender", edit distance 2
```

The length rule uses Swift characters in the normalized query.

| Query length | Maximum edit distance |
|---:|---:|
| 0–4 | Fuzzy search disabled |
| 5–7 | 1 |
| 8 or more | 2 |

The normalized query and candidate token must each consist of Latin letters with any associated Latin combining marks. A mixed-script display name can match through a Latin surname or other Latin token. Queries that normalize to multiple tokens and tokens containing digits, symbols, or letters from other scripts are ineligible.

Levenshtein distance counts insertions, deletions, and substitutions over Swift characters. A transposition can cost two edits. The matcher rejects tokens whose lengths already exceed the edit budget, computes only the diagonal band within that budget, and stops when an entire row exceeds it. Two reusable rows hold the scores for each candidate comparison.

The existing exact/partial classifier excludes identifiers already covered by full-name, token, prefix, or substring matches. Any covering record suppresses fuzzy results for the same identifier. The fuzzy matcher picks the lowest-distance token per identifier and orders results by distance, normalized name, and identifier. Tied tokens use lexical order, then original display-name UTF-8 bytes resolve a remaining tie for repeated identifiers.

## Opt-in Optimal String Alignment matching

The default `FuzzyMatcher.search(_:in:)` API continues to return Levenshtein
distances using the same thresholds and ordering. Call `OSAMatcher.search(_:in:)`
explicitly to use Optimal String Alignment (OSA).

```swift
let index = ContactSearchIndex(contacts: [
    ContactRecord(id: "c-01", displayName: "Rajiv"),
    ContactRecord(id: "c-02", displayName: "Dharmender"),
    ContactRecord(id: "c-03", displayName: "Rahil"),
    ContactRecord(id: "c-04", displayName: "Rakul")
], prepareFuzzyTokens: true)

let transposed = OSAMatcher.search("Raijv", in: index)
// Rajiv is available in transposed.candidates with osaEditDistance == 1.

let candidates = OSAMatcher.search("Rahul", in: index)
let assessment = OSAAmbiguityAssessment.assess(candidates)
// Both nearby short names remain available as additional candidates.
// assessment.preferred is empty; assessment.combined contains both IDs.

let distance = OptimalStringAlignment.distance("shamra", "sharma", maximumDistance: 1)
// Optional(1)
```

The reusable distance algorithm accepts raw Swift strings and compares
extended grapheme clusters using `Character`. It returns a distance only
within the specified nonnegative budget. In addition to insertions,
deletions and substitutions, an adjacent transposition costs one.
OSA is the restricted form of Damerau-Levenshtein distance, with each
substring edited at most once in an alignment. For example, the OSA
distance from `ca` to `abc` is three.

The algorithm rejects impossible length differences, evaluates only the
diagonal band within the budget, and keeps three rolling rows of length
one more than the shorter operand. A transposition may advance two rows;
early rejection occurs after two consecutive rows exceed the budget.
For longer length L, shorter length S and budget k, the calculation uses
O(L × min(S, 2k+1)) active cell evaluations and O(S) row storage,
in addition to the character arrays.

Both fuzzy matchers share normalization, Latin single-token eligibility,
the original character-length budgets, exact/partial identifier exclusion,
best-token selection and deterministic ordering. `OSACandidateSet` retains
the normalized query length and every eligible deduplicated `OSAMatch`.
An OSA match has `osaEditDistance` and a mathematical
`normalizedSimilarity` of 1 minus distance divided by the greater
normalized token/query length. This score describes text similarity.

The independent `OSAAmbiguityAssessment.assess(_:)` implements the frozen
Phase 2B preferred classification. It filters preference at similarity
0.80, orders by relative edit distance with raw OSA order breaking ties,
and abstains from preference for 5–7-character queries with multiple
distinct eligible winning tokens or multiple distinct two-edit-only tokens.
Records sharing a token can all be preferred. Every remaining candidate
is in `additional`, retaining raw OSA order. The `combined` view places
preferred candidates first and includes every eligible identifier once.
This preserves candidate evidence for a future unified ranker.

The original `ContactSearchIndex(contacts:)` initializer retains
normalized names. The new explicit `prepareFuzzyTokens: true` option
also stores eligible token strings and Character arrays for **both**
fuzzy algorithms. It preserves result membership and ordering, trades
additional preparation and memory for lower repeated search cost, and
is available independently from OSA. Exact/partial matching uses the same
normalized name representation in either preparation mode.

See [Phase 2C evaluation results](../Evaluation/FuzzyPrecision/Phase2CResults.md)
for quality comparisons, matched-preprocessing benchmarks, and pending
engineering decisions.

## Opt-in Latin-script Indian-name phonetic matching

`PhoneticMatcher.search(_:in:)` retrieves whole-token spelling variants
using a deterministic key from `PhoneticEncoder`. It shares the immutable
`ContactSearchIndex` and `NameNormalizer` with the other search stages.

```swift
let index = ContactSearchIndex(contacts: [
    ContactRecord(id: "c-01", displayName: "Pooja"),
    ContactRecord(id: "c-02", displayName: "Shivam"),
    ContactRecord(id: "c-03", displayName: "Vikram")
])

let shorter = PhoneticMatcher.search("Puja", in: index)
// Pooja, matchedToken "pooja", phoneticKey "puja"

let phonetic = PhoneticMatcher.search("Shiwam", in: index)
let osa = OSAMatcher.search("Shiwam", in: index)
// Both expose their independent matching evidence for Shivam.
```

The conservative key rules were selected on a labeled synthetic development
set and fixed before scoring the independent Phase 3A held-out name families.

| Transformation | Examples |
|---|---|
| Normalize using the existing NameNormalizer | `PÓÓJA` → `pooja` |
| Collapse repeated vowel runs | `aa` → `a`, `ee/ii` → `i`, `oo/uu` → `u` |
| Fold w to v | `Shiwam` → `shivam`, `Wikram` → `vikram` |
| Fold terminal ay to ai | `Tanmay` → `tanmai` |

Only one normalized Latin token is eligible. Both input and resulting key
must contain at least four Swift Characters; multiword, digit-containing,
mixed-script and unsupported-script queries abstain. The single pass
preserves single vowel qualities, aspiration, remaining consonants,
doubled consonants and Latin letters retained by NameNormalizer. The existing
accent-folding policy can already collapse distinctions in technical
Romanization, including marked consonants and vowel lengths.

A key is mathematical spelling-equivalence evidence. The explicit rules can
map distinct synthetic identities to one key, so results retain their original
IDs and display names. All covered exact/partial IDs are excluded. Within
each result, the lexically earliest eligible matched token is selected;
results sort by normalized display name, identifier, matched token and
display-name UTF-8 bytes, with one result per identifier. Phonetic evidence
remains available whenever OSA independently finds the same contact.

The matcher currently derives keys on demand from the index's normalized
names. Phase 3A also benchmarks an evaluation-only key-bucket prototype.
See [Phase 3A results](../Evaluation/PhoneticPrecision/Phase3AResults.md) for
the quality, collision and cache cost measurements and the recommendation.

## Opt-in Hindi–English cross-script matching

Transliteration represents written text in another script; translation
expresses its meaning in another language. Phase 4A provides incremental
contact-name retrieval using a shared Latin key representation.

```swift
let index = ContactSearchIndex(contacts: [
    ContactRecord(id: "c-01", displayName: "राहुल शर्मा"),
    ContactRecord(id: "c-02", displayName: "Pooja")
])

let romanQuery = TransliterationMatcher.search("Rahul Sharma", in: index)
let hindiQuery = TransliterationMatcher.search("पूजा", in: index)
// Both return the original ContactRecord and cross-script token evidence.

let token = TransliterationEngine.keys(for: "राहुल")
// normalizedToken: "राहुल"; literalKey: "raahula"
// keys include "rahul" with explicit spelling adjustments.
```

The engine validates normalized Latin or supported Hindi Devanagari
tokens and parses canonical Devanagari scalars. Independent vowels,
vowel signs, inherent a, virama, consonant aspiration and supported
nukta characters receive explicit orthographic treatment. Common
conjuncts such as क्ष, त्र and ज्ञ produce ksh, tr and gy.
The original normalized Devanagari token and display name are retained.

The written Latin key retains long a/i/u as aa/ee/oo, along with
the inherent vowels. Separate aliases use the following bounded rules:

- Independently shorten the three groups of explicit long vowel spellings
  (aa→a, ee→i, oo→u).
- Optionally omit an inherent final a when another vowel is present.
- Optionally omit the rightmost eligible medial inherent a after a
  preceding vowel and before a consonant with an explicit vowel sign.

The Cartesian product is limited to eight vowel masks, two final choices
and two medial choices (maximum 32 keys per token); duplicate keys are
merged with their least-adjusted evidence. Explicit vowel signs never
undergo schwa omission. The parser preserves source nukta, virama and
vowel distinctions. Conventional ASCII spellings can share keys, including
some dental/retroflex forms and long/short vowel variants. Unsupported
orthographic sequences abstain rather than dropping unknown marks.

The matcher aligns contiguous whole-token windows in stored name order.
Every aligned token must be supported. Same-script tokens must match
their original normalized value, and at least one pair must cross scripts.
Mixed-script names and queries can therefore match. Exact/partial coverage
of an identifier suppresses duplicate cross-script retrieval for that ID.
Within this stage, fewer key adjustments precede normalized name, identifier,
window start and original display bytes; a stable identifier is returned
once. Cross-script evidence remains available alongside independent OSA
and phonetic results.

See [Phase 4A evaluation results](../Evaluation/TransliterationPrecision/Phase4AResults.md)
for the Foundation comparison, independent fixtures, directional accuracy,
collision analysis and on-device cache trade-offs. Production keys are
computed on demand from the immutable snapshot.

## Unified search and evidence ranking

`SearchEngine` coordinates all matching stages over an immutable
`ContactSearchIndex`. Rebuild the index when contact records change.
The engine normalizes the query once, obtains direct coverage by stable
identifier, then retrieves raw OSA, phonetic and cross-script evidence
for the uncovered identifiers. OSA supplies fuzzy edit-distance evidence
and captures adjacent transpositions. The standalone Levenshtein API
remains available; its candidate IDs were a subset of OSA in all Phase
5A evaluation queries. Correlated edit distances are therefore not
counted as separate confirmation.

```swift
let index = ContactSearchIndex(contacts: [
    ContactRecord(id: "a", displayName: "राहुल"),
    ContactRecord(id: "b", displayName: "Rahula"),
    ContactRecord(id: "c", displayName: "Rahil")
])
let response = SearchEngine.search("Rahul", in: index)
// response.primary: राहुल, with cross-script evidence
// response.additional: Rahula, Rahil
for result in response.combined {
    print(result.id, result.contact.displayName, result.reason)
}
let raw = SearchEngine.retrieve("Rahul", in: index)
let ranked = SearchRanker.rank(raw)
```

`UnifiedSearchResult` carries the original display record, stable ID,
ordinal rank reason, and optional `UnifiedSearchEvidence` values
(`SearchResult`, `UnifiedOSAEvidence`, `PhoneticMatch`,
`TransliterationMatch`). Each stage's evidence retains its own source
record and token alignment. OSA evidence includes distance, normalized
similarity and preferred/additional classification. Distinct IDs with
the same display name remain distinct; repeated IDs merge by evidence.
The display record comes from the strongest evidence. Existing independent
matcher APIs retain their behavior.

In descending priority, rank categories are exact full name, exact
token, full-name transliteration, contiguous-window transliteration,
prefix, substring, corroborated phonetic/OSA on the same token, phonetic,
preferred OSA and additional OSA. Within a tier, full-name coverage,
fewer transliteration adjustments and lower edit distance apply where
relevant. For equally close candidates with an existing distance-one
OSA match, prioritize an adjacent swap or an extra trailing/repeated
query Character. Generic edit alternatives remain tied by structural
evidence before preferred OSA status, normalized name, stable ID and
original display bytes. The normalized OSA similarity is still exposed
as evidence and used by the existing ambiguity assessment. The ranker
uses ordinal rules without calibrated confidence.

Primary results contain the strongest eligible evidence group. Exact
full names and tokens qualify; prefix and substring need at least three
and four normalized Characters respectively and abstain when a plausible
structured one-edit interpretation competes. Cross-script and approximate
groups require a single matched spelling among strongest ties. An
OSA-only preferred result abstains when an equally close different
spelling competes; a phonetic-only result abstains when another spelling
shares the key. OSA additional-only cases abstain. Same-token
phonetic/OSA corroboration and cross-script alignment retain their
prior policy. Additional candidates remain accessible, including when
primary is empty; `response.combined` preserves the complete ranked union.

Phase 5B selected the conservative edit-structure policy on a fresh
development split and froze it before scoring a fresh held-out split.
Held-out typing Top-1 improved from 4/24 (16.67%) to 13/24 (54.17%),
overall Top-1 from 17/56 (30.36%) to 27/56 (48.21%), and combined recall
remained 59/62 (95.16%). Primary precision improved from 27.63% to 34.62%,
with primary recall falling from 33.87% to 29.03%. The Phase 5A held-out
typing regression recovered from 1/7 to 5/7 and overall Top-1 improved
from 64% to 74%. Three previously correct first results on the older
fuzzy-development spelling-variant category were lost (two net overall);
candidate membership and standalone matcher behavior remained unchanged.
The exact Dharmendra/Dharmender identity ambiguity remains unresolved
with competing exact names. See [Phase 5B results](../Evaluation/RankingPrecision/Phase5BResults.md)
and [evaluation instructions](../Evaluation/RankingPrecision/README.md).
The [Phase 5A report](../Evaluation/UnifiedPrecision/Phase5AResults.md)
preserves historical architecture and baseline measurements.

A matched release benchmark on Apple M4 uses the same 12-query Phase
5A synthetic workload, two warmup rounds and five measured rounds.

| Contacts | Phase 5A median | Phase 5B median | Phase 5A P95 | Phase 5B P95 | Phase 5B peak RSS |
|---:|---:|---:|---:|---:|---:|
| 100 | 2.17 ms | 2.28 ms | 2.41 ms | 2.93 ms | 8.62 MiB |
| 1,000 | 22.13 ms | 22.02 ms | 28.38 ms | 27.26 ms | 9.33 MiB |
| 10,000 | 221.00 ms | 224.59 ms | 258.08 ms | 254.85 ms | 14.27 MiB |

At 10,000 contacts, isolated ranking median is 1.14 ms versus 1.09 ms
before the change. Standalone phonetic and cross-script stages take
roughly 95 and 98 ms median respectively. The dominant cost remains
candidate retrieval. Device measurements and prepared key experiments
remain pending; this phase changes no matcher or index.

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

`--disable-xctest` selects Swift Testing on this Command Line Tools installation, which lacks XCTest. The test suite contains Swift Testing cases. The deployed library target uses Foundation and the Swift standard library. Repeat the build and test commands with `-c release` to verify optimized execution. Phase 5B passed both debug and release configurations (188 tests each, including all 175 Phase 5A tests).

## Limits and pending verification

- Search keys can collide. For example, `José` and `Jose` share a key. Use the original name for display and a separate identifier for identity.
- Case conversion and accent folding preserve letter identities such as `ß`, `æ`, `ø`, and `ł`. Punctuation-based token boundaries are the same for every language.
- Multiword queries match contiguous text in name order. Browsing an unfiltered collection is a separate responsibility.
- Snapshot refresh rebuilds the whole collection. The candidate scan is linear in the number of records, and broad queries can spend additional time sorting matches.
- Fuzzy search scans the snapshot and evaluates eligible whole tokens. It can miss plausible variants that exceed the edit budget and can include unrelated names within it. OSA recovers transpositions but still relies on lexical similarity. The ambiguity assessment preserves additional candidates for unified ranking. The best token per identifier represents each candidate; alternate token evidence is currently unavailable.
- Phonetic keys cover a small Romanization-variation subset and can collide. Broader consonant or vowel mergers require separate evaluation; phonetic equivalence can coincide across distinct names.
- Cross-script keys support a restricted Hindi orthographic subset and bounded spelling aliases. Real pronunciation, regional schwa omission, some nukta combinations, v/w and other conventional Romanizations require further research. Cross-script fuzzy and phonetic expansions remain future work.
- Unified ranking is based on name evidence alone. It can rank direct partial matches or an extra-character interpretation above an intended typing or substitution variant; the primary group can include unrelated contacts or omit intended contacts. Additional candidates preserve discovery.
- The package manifest declares a provisional iOS 18 target and a macOS 14 minimum. Verification so far covers macOS 26.2 on Apple silicon. XCTest and iOS build and test verification remain pending until full Xcode is available.

# SmartContacts Phase 4A — Hindi–English cross-script matching

**Date** 18 December 2026

**Verified checkpoint** `ca254b825b1c7400d1db79e9a65b9cbf3610c677`

**Status** Opt-in transliteration foundation implemented and verified on macOS.

## 1. Baseline and Git verification

The clean local `main` branch and recorded `origin/main` remote-tracking
ref both pointed to the committed Phase 3A checkpoint, with message
`feat: add Indian name phonetic encoding and matching`. The configured
remote is the GitHub SmartContacts repository. The complete Swift builds
and all 134 pre-existing tests passed in debug and optimized release
before implementation.

The production normalization, matching, snapshot and evaluation paths
were inspected. NameNormalizer retains Devanagari vowel signs, nukta,
virama and other meaningful combining marks; only eligible Latin
diacritics are folded. The existing production files and previous test
sources are preserved. After implementation, all 447 Phase 2C and all
148 Phase 3A per-query evaluation outputs reproduced byte-for-byte.

## 2. Research and native Foundation results

Transliteration changes a writing system while retaining lexical spelling
or sound representations. Translation conveys meaning in another
language. This feature performs the former for contact lookup.

Apple's [StringTransform.toLatin documentation](https://developer.apple.com/documentation/foundation/stringtransform/tolatin)
provides a native transform to Latin. [ICU's script transform guide](https://unicode-org.github.io/icu/userguide/transforms/general/)
describes ISO 15919 Indic transliteration, reversibility and language
pronunciation limitations. The [Unicode Devanagari specification](https://www.unicode.org/versions/Unicode16.0.0/core-spec/chapter-12/)
and [Indic technical overview](https://www.unicode.org/notes/tn10/indic-overview-2.pdf)
describe inherent vowels, dependent and independent vowels, nukta and
virama. [Hindi schwa deletion research](https://www.mpi.nl/publications/item59025/schwa-deletion-hindi-text-speech-synthesis)
identifies written inherent vowels that can be omitted in pronunciation.
These sources justify source-aware bounded search variants instead of a
general pronunciation prediction system.

Actual local Swift probes executed both Foundation toLatin and the
named Devanagari-Latin transform. These example outputs matched:

| Devanagari token | Native Devanagari-Latin | After Latin accent folding |
|---|---|---|
| धर्मेंद्र | dharmēndra | dharmendra |
| राहुल | rāhula | rahula |
| अमित | amita | amita |
| पूजा | pūjā | puja |
| शिवम | śivama | sivama |
| कृष्ण | kr̥ṣṇa | krsna |
| शर्मा | śarmā | sarma |
| गुप्ता | guptā | gupta |
| कुमार | kumāra | kumara |
| राम | rāma | rama |
| रम | rama | rama |
| क़मर | qamara | qamara |
| क्ष | kṣa | ksa |

The native technical transform is maintainable and useful for written
forms, but raw accent folding obscures meaningful Hindi vowel lengths
and sibilants and retains inherent final vowels. A source-aware scalar
parser can preserve the normalized native text, represent written
vowels explicitly, and create a small bounded set of retrieval spellings.
A common Latin key domain enables either direction without requiring
reverse transliteration of underspecified Latin spellings.

The development fixtures and the selection protocol were deliberately
frozen before algorithm construction. See [ResearchPlan.md](ResearchPlan.md)
for the independent preliminary implementation and gates.

| Development strategy | Precision | Recall | Relevant pairs | False pairs | Required pairs, both directions |
|---|---:|---:|---:|---:|---:|
| Native Foundation + folding | 50.00% | 15.63% | 10 | 10 | 2/9 |
| Literal scalar mapping | 62.50% | 15.63% | 10 | 6 | 2/9 |
| Bounded final/length aliases | 68.75% | 85.94% | 55 | 25 | 9/9 |
| **Bounded + single medial omission** | **70.59%** | **93.75%** | **60** | **25** | **9/9** |

The selected strategy meets every predeclared criterion; it adds five
relevant pairs over the final-only/length strategy with no added false
positives on development. Its precision is near the exploratory
minimum, so the explicit source-aware transformations remain limited.
The Swift release implementation reproduced native and selected
development cross-stage results exactly before fresh held-out scoring.

## 3. Implemented architecture and complete production sources

| File | Responsibility |
|---|---|
| [TransliterationEngine.swift](../../Sources/SmartContactsCore/TransliterationEngine.swift) | Script detection, supported orthographic parser, written and variant keys, explicit adjustment evidence |
| [TransliterationMatcher.swift](../../Sources/SmartContactsCore/TransliterationMatcher.swift) | Whole-token aligned cross-script retrieval, direct-ID exclusion, stable identities and ordering |

A complete source listing is generated under
`.build/phase4a/ProductionSources.md`. There are no changes to existing
production algorithms, manifests or dependencies.

```mermaid
flowchart TD
    A["ContactSearchIndex: original record + normalized name"] --> T["TransliterationMatcher"]
    Q["Query"] --> N["NameNormalizer"]
    N --> T
    T --> K["TransliterationEngine: Latin or Devanagari token"]
    K --> L["Written Latin key + bounded spelling aliases"]
    L --> M["Aligned token windows"]
    M --> E["Cross-script evidence + original contact"]
    A --> O["Existing OSA/phonetic search"]
    E --> R["Future ranking"]
    O --> R
```

The engine accepts a single normalized supported Latin token or a
supported Devanagari orthographic sequence. The original normalized
token stays separate from the written Latin key. The parser uses canonical
decomposition to handle precomposed versus decomposed nukta characters.
Consonants, independent vowels, dependent vowel signs and virama yield
explicit vowel and consonant pieces. Aspiration is retained (kh, gh, chh,
jh, th, dh, ph, bh) and sh remains distinct from s. The common nukta
letters q, x, z, r, rh and f are supported. Some extended orthographies,
including ghain, are outside the parser. Optional joiner controls are
accepted in a valid virama-linked consonant context. The conventional
ज्ञ spelling is gy; क्ष and त्र are composed through their constituent
consonants. Nasal marks use m before labials and n elsewhere, and
visarga uses h. Informal ASCII representation may merge other dental,
retroflex or nasal-letter distinctions; the original normalized
Devanagari source remains intact.

The written key uses aa/ee/oo for explicit long a/i/u. The bounded
alias rules independently shorten the three vowel groups to a/i/u,
optionally omit final inherent a with another vowel present, and
optionally omit at most the rightmost eligible medial inherent a after
a previous vowel and before a consonant with an explicit vowel.
Explicit vowel signs never qualify as inherent-a omissions. Eight
length masks times two final and two medial choices give a maximum of
32 unique keys per token. Duplicate keys retain the least-adjusted
evidence, and literal keys and source tokens are preserved separately.

The matcher uses the existing ContactSearchIndex normalized names.
A query consists of supported tokens; matching aligns a contiguous
whole-token window. Same-script pairs must have the same original
normalized token, and at least one pair must cross scripts. A stored
name may contain unsupported tokens outside its matching window. Any
record with direct exact/partial coverage suppresses its stable ID.
Each cross-pair exposes original normalized tokens, script types,
shared Latin key and source adjustment list. Candidates with fewer
adjustments come first, then normalized name, identifier, window
position and original display bytes. Each identifier is returned
once. Independent OSA and phonetic evidence is preserved. Cross-script
edit-distance and phonetic-key expansion are future separate experiments.

## 4. Supported behavior

| Hindi | Roman | Behavior |
|---|---|---|
| धर्मेंद्र | Dharmendra | Both directions |
| राहुल | Rahul | Both directions |
| अमित | Amit | Both directions |
| पूजा | Pooja, Puja | Both directions |
| शिवम | Shivam | Both directions |
| कृष्ण | Krishna | Both directions |
| शर्मा | Sharma | Both directions |
| गुप्ता | Gupta | Both directions |
| कुमार | Kumar | Both directions |
| राहुल शर्मा | Rahul Sharma | Contiguous multiword |
| क़मर | Qamar | Nukta q preserved |
| विमला | Vimla | Bounded medial omission |
| प्रज्ञा | Pragya | Conventional conjunct |

The tests verify all nine required pairs in both directions. For mixed
input, Rahul शर्मा can retrieve राहुल Sharma or Rahul Sharma with
appropriate cross-script evidence. Same-script exact matches are
covered by the existing direct stage. राम and रम retain written keys
raama and rama. Both can share the informal Ram search key, but Raam
retrieves the long-vowel name and the evidence shows which adjustment
was needed. Explicit virama distinguishes क् (k) from क (ka).

## 5. Independent datasets

The [generator](Datasets/generate.py) defines frozen synthetic lookup
intentions, including a Devanagari record and a Roman record per curated
family with distinct identities, explicit group lookups, plausible
Romanization variants, near-name hard negatives, intended absent
people, duplicate display names, and separate transliteration-target
labels. Existing direct records can be relevant in group queries or
irrelevant in identity-specific cross-script queries. Mixed and
multiword groups and direct-only controls are included. Background
combinations are synthetic, generated with seeds 4101 and 4102.

| Composition | Development | Fresh held-out | Total |
|---|---:|---:|---:|
| Contacts | 180 | 180 | 360 |
| Labeled queries | 119 | 119 | 238 |
| Eligible queries | 114 | 114 | 228 |
| Latin → Devanagari queries | 57 | 57 | 114 |
| Devanagari → Latin queries | 54 | 54 | 108 |
| Mixed queries | 3 | 3 | 6 |
| Unsupported/empty controls | 5 | 5 | 10 |
| Curated paired families | 26 | 26 | 52 |
| Full-intent relevant pairs | 97 | 97 | 194 |
| Intended cross-script pairs | 64 | 64 | 128 |
| Duplicate display-name groups | 6 | 6 | 12 |
| Background records | 64 | 64 | 128 |

Regeneration of both datasets matched their saved fixture files
byte-for-byte. Declared families and literal stored tokens are disjoint
across the current two partitions. Inspection after evaluation found
one earlier phonetic-research literal token, shila, reused as a held-out
distractor for Shaila; the bilingual lookup families are independently
judged and were never scored by a preceding cross-script phase. The
fresh held-out judgments were never used to select the strategy. The
production strategy was not tuned against that set. The challenge
distribution intentionally contains similar spellings and identity
ambiguity, and its rates need broader independent validation.

## 6. Quality evaluation

Policies:

- A: existing exact and partial retrieval.
- B: existing OSA and phonetic retrieval (stable candidate union).
- C: native Foundation Devanagari-Latin with Latin normalization and the
  same whole-token cross-script eligibility and direct-ID exclusion.
- D: proposed bounded cross-script matcher.
- E: offline ordered union of A, B and D, retaining all per-stage evidence.

The full-intent tables score the same labels for every policy. Since C
and D retrieve cross-script supplements, their dedicated cross-intent
recall is also reported. All ten gated/unsupported controls returned
no cross-script candidates. Precision/recall pool query/contact pairs;
top-1 and R@5 use answerable queries, P@5 divides by five slots including
empty slots, and no-match rejection measures empty expectations.
Metrics for zero predicted positives or zero relevant denominators are
undefined and shown as em dashes.

### Development: full-intent, all eligible queries

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 30 | 41 | 67 | 42.25% | 30.93% | 37.10% | 5.26% | 23.66% | 100.00% | 0.623 |
| B | 2 | 58 | 95 | 3.33% | 2.06% | 3.23% | 0.35% | 1.61% | 55.77% | 0.526 |
| C | 10 | 10 | 87 | 50.00% | 10.31% | 9.68% | 1.75% | 8.87% | 98.08% | 0.175 |
| D | 60 | 25 | 37 | 70.59% | 61.86% | 66.13% | 10.53% | 69.35% | 96.15% | 0.746 |
| E | 92 | 124 | 5 | 42.59% | 94.85% | 41.94% | 16.14% | 94.62% | 53.85% | 1.895 |

#### Latin → Devanagari (latinToDevanagari, full intent)

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 13 | 19 | 34 | 40.62% | 27.66% | 32.26% | 4.56% | 22.04% | 100.00% | 0.561 |
| B | 2 | 58 | 45 | 3.33% | 4.26% | 6.45% | 0.70% | 3.23% | 11.54% | 1.053 |
| C | 5 | 3 | 42 | 62.50% | 10.64% | 6.45% | 1.75% | 8.06% | 100.00% | 0.140 |
| D | 30 | 15 | 17 | 66.67% | 63.83% | 64.52% | 10.53% | 70.43% | 96.15% | 0.789 |
| E | 45 | 92 | 2 | 32.85% | 95.74% | 41.94% | 15.79% | 95.70% | 11.54% | 2.404 |

#### Devanagari → Latin (devanagariToLatin, full intent)

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 14 | 22 | 31 | 38.89% | 31.11% | 35.71% | 5.19% | 20.83% | 100.00% | 0.667 |
| B | 0 | 0 | 45 | — | 0.00% | 0.00% | 0.00% | 0.00% | 100.00% | 0.000 |
| C | 5 | 7 | 40 | 41.67% | 11.11% | 14.29% | 1.85% | 10.71% | 96.15% | 0.222 |
| D | 30 | 10 | 15 | 75.00% | 66.67% | 75.00% | 11.11% | 75.60% | 96.15% | 0.741 |
| E | 44 | 32 | 1 | 57.89% | 97.78% | 35.71% | 16.30% | 96.43% | 96.15% | 1.407 |

#### Mixed-script queries (mixed, full intent)

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 3 | 0 | 2 | 100.00% | 60.00% | 100.00% | 20.00% | 66.67% | — | 1.000 |
| B | 0 | 0 | 5 | — | 0.00% | 0.00% | 0.00% | 0.00% | — | 0.000 |
| C | 0 | 0 | 5 | — | 0.00% | 0.00% | 0.00% | 0.00% | — | 0.000 |
| D | 0 | 0 | 5 | — | 0.00% | 0.00% | 0.00% | 0.00% | — | 0.000 |
| E | 3 | 0 | 2 | 100.00% | 60.00% | 100.00% | 20.00% | 66.67% | — | 1.000 |

#### Development: cross-stage supplement only

| Direction | Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Latin → Devanagari | C | 5 | 3 | 26 | 62.50% | 16.13% | 7.14% | 1.75% | 14.29% | 100.00% |
| Latin → Devanagari | D | 30 | 15 | 1 | 66.67% | 96.77% | 71.43% | 10.53% | 96.43% | 96.55% |
| Devanagari → Latin | C | 5 | 7 | 26 | 41.67% | 16.13% | 14.29% | 1.85% | 14.29% | 96.15% |
| Devanagari → Latin | D | 30 | 10 | 1 | 75.00% | 96.77% | 75.00% | 11.11% | 96.43% | 96.15% |
| Mixed | C | 0 | 0 | 2 | — | 0.00% | 0.00% | 0.00% | 0.00% | 100.00% |
| Mixed | D | 0 | 0 | 2 | — | 0.00% | 0.00% | 0.00% | 0.00% | 100.00% |
| All eligible | C | 10 | 10 | 54 | 50.00% | 15.62% | 10.34% | 1.75% | 13.79% | 98.21% |
| All eligible | D | 60 | 25 | 4 | 70.59% | 93.75% | 70.69% | 10.53% | 93.10% | 96.43% |

### Held-out: full-intent, all eligible queries

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 28 | 37 | 69 | 43.08% | 28.87% | 37.10% | 4.91% | 22.31% | 98.08% | 0.570 |
| B | 5 | 51 | 92 | 8.93% | 5.15% | 6.45% | 0.88% | 3.49% | 63.46% | 0.491 |
| C | 10 | 6 | 87 | 62.50% | 10.31% | 14.52% | 1.75% | 13.44% | 100.00% | 0.140 |
| D | 61 | 15 | 36 | 80.26% | 62.89% | 77.42% | 10.70% | 70.43% | 100.00% | 0.667 |
| E | 94 | 103 | 3 | 47.72% | 96.91% | 43.55% | 16.32% | 94.62% | 61.54% | 1.728 |

#### Latin → Devanagari (latinToDevanagari, full intent)

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 11 | 17 | 36 | 39.29% | 23.40% | 29.03% | 3.86% | 19.35% | 96.15% | 0.491 |
| B | 5 | 51 | 42 | 8.93% | 10.64% | 12.90% | 1.75% | 6.99% | 26.92% | 0.982 |
| C | 4 | 3 | 43 | 57.14% | 8.51% | 12.90% | 1.40% | 11.29% | 100.00% | 0.123 |
| D | 30 | 8 | 17 | 78.95% | 63.83% | 77.42% | 10.53% | 70.43% | 100.00% | 0.667 |
| E | 46 | 76 | 1 | 37.70% | 97.87% | 41.94% | 15.79% | 93.55% | 23.08% | 2.140 |

#### Devanagari → Latin (devanagariToLatin, full intent)

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 14 | 20 | 31 | 41.18% | 31.11% | 39.29% | 5.19% | 20.83% | 100.00% | 0.630 |
| B | 0 | 0 | 45 | — | 0.00% | 0.00% | 0.00% | 0.00% | 100.00% | 0.000 |
| C | 6 | 3 | 39 | 66.67% | 13.33% | 17.86% | 2.22% | 17.26% | 100.00% | 0.167 |
| D | 29 | 7 | 16 | 80.56% | 64.44% | 78.57% | 10.74% | 74.40% | 100.00% | 0.667 |
| E | 43 | 27 | 2 | 61.43% | 95.56% | 39.29% | 15.93% | 95.24% | 100.00% | 1.296 |

#### Mixed-script queries (mixed, full intent)

| Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 3 | 0 | 2 | 100.00% | 60.00% | 100.00% | 20.00% | 66.67% | — | 1.000 |
| B | 0 | 0 | 5 | — | 0.00% | 0.00% | 0.00% | 0.00% | — | 0.000 |
| C | 0 | 0 | 5 | — | 0.00% | 0.00% | 0.00% | 0.00% | — | 0.000 |
| D | 2 | 0 | 3 | 100.00% | 40.00% | 66.67% | 13.33% | 33.33% | — | 0.667 |
| E | 5 | 0 | 0 | 100.00% | 100.00% | 100.00% | 33.33% | 100.00% | — | 1.667 |

#### Held-out: cross-stage supplement only

| Direction | Policy | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | No-match rejection |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| Latin → Devanagari | C | 4 | 3 | 27 | 57.14% | 12.90% | 14.29% | 1.40% | 14.29% | 100.00% |
| Latin → Devanagari | D | 30 | 8 | 1 | 78.95% | 96.77% | 85.71% | 10.53% | 96.43% | 100.00% |
| Devanagari → Latin | C | 6 | 3 | 25 | 66.67% | 19.35% | 17.86% | 2.22% | 21.43% | 100.00% |
| Devanagari → Latin | D | 29 | 7 | 2 | 80.56% | 93.55% | 78.57% | 10.74% | 92.86% | 100.00% |
| Mixed | C | 0 | 0 | 2 | — | 0.00% | 0.00% | 0.00% | 0.00% | 100.00% |
| Mixed | D | 2 | 0 | 0 | 100.00% | 100.00% | 100.00% | 13.33% | 100.00% | 100.00% |
| All eligible | C | 10 | 6 | 54 | 62.50% | 15.62% | 15.52% | 1.75% | 17.24% | 100.00% |
| All eligible | D | 61 | 15 | 3 | 80.26% | 95.31% | 82.76% | 10.70% | 94.83% | 100.00% |

## 7. Incremental recovery and collision analysis

| Dataset | Additional relevant pairs over A∪B | Added distinct relevant IDs | Additional false-positive pairs | Incremental precision |
|---|---:|---:|---:|---:|
| development | 60 | 60 | 25 | 70.59% |
| held-out | 61 | 61 | 15 | 80.26% |

## Cross-script key collisions

| Dataset | Encoder | Latin tokens | Devanagari tokens | Shared-key pairs | Pair rate | Ambiguous Latin tokens | Ambiguous Devanagari tokens |
|---|---|---:|---:|---:|---:|---:|---:|
| development | native | 68 | 68 | 21 | 0.4542% | 8 | 0 |
| development | proposed | 68 | 68 | 70 | 1.5138% | 14 | 9 |
| held-out | native | 68 | 66 | 21 | 0.4679% | 5 | 0 |
| held-out | proposed | 68 | 68 | 67 | 1.4490% | 12 | 8 |


The matcher recovers **121 additional relevant query/contact pairs** over
the union of direct, OSA and phonetic retrieval, with 40 additional false
positive pairs. The offline union's full-intent recall is 94.85% on
development and 96.91% on fresh holdout. Proposed cross-stage recall is
93.75% and 95.31% respectively. The existing same-script stage has very
limited cross-script effectiveness, and the synthetic identity-specific
queries can return irrelevant direct results for different individuals.
The union's lower precision and top-1 are evidence for future ranking,
rather than a recommended production ordering.

The cross-script lexical collision rate counts all pairs sharing a key,
including legitimate spelling equivalences. The increased rate is an
expected consequence of useful aliases, but ambiguity remains. For
example, Ram and Rama may retrieve राम or रम, Dharmendra may retrieve
धर्मेंद्र or धर्मेन्द्र, and Gupta may retrieve गुप्त or गुप्ता. These
can be distinct contact IDs. On the holdout, Indu can also retrieve
इन्दू, and Kritika can retrieve क्रितिका. The exact source token and
key adjustments allow later decisions to distinguish evidence strength.

Development false positives include Dharmendri for an absent धर्मेंद्री
intent, Poojaa retrieving पूजा, and distinct Rahul or Sharma full-name
records in token-only queries. The proposed held-out matcher rejected
all 52 empty full-intent expectations; most false positives occurred
as extra candidates on answerable queries. No quality thresholds were
changed after held-out scoring.

Development misses: Singh and सिंह against the intended opposite-script
record, and the mixed Amit वर्मा / अमित Verma pair (single a/e spelling
difference). Held-out misses: Bhoovika / भुविका (short versus doubled
long vowel spelling), स्वप्निल / Swapnil and गोस्वामी / Goswami
(w versus v). The new mixed-script Kritika सोलंकी / कृतिका Solanki
queries both succeeded. The complete per-query results and compact
deferred/added identity evidence are available in the generated reports.

## 8. Debug and release regression tests

Nineteen tests were added before the production APIs. The initial
test-first run reported missing symbols, as expected. The complete
debug and optimized release builds and tests passed after implementation.
All existing 134 tests remain unchanged.

| Test suite | Debug passed | Release passed |
|---|---:|---:|
| NameNormalizerTests | 17 | 17 |
| ExactPartialMatcherTests | 31 | 31 |
| ContactSearchIndexTests | 12 | 12 |
| FuzzyMatcherTests | 26 | 26 |
| FuzzyThresholdBoundaryTests | 6 | 6 |
| FuzzyReferenceTests | 4 | 4 |
| OptimalStringAlignmentTests | 7 | 7 |
| OSAMatcherTests | 13 | 13 |
| PhoneticEncoderTests | 7 | 7 |
| PhoneticMatcherTests | 11 | 11 |
| TransliterationEngineTests | 9 | 9 |
| TransliterationMatcherTests | 10 | 10 |
| **Total** | **153** | **153** |

New coverage verifies both directions of every required target, contiguous
multiword windows, mixed-script alignment, canonical nukta equivalence,
original source/display preservation, vowel distinctions, aspiration,
virama and conjuncts, explicit schwa and length adjustment evidence,
bounded deterministic keys, unsupported/empty inputs, stable ordering,
duplicate identities, direct suppression, and simultaneous independent
phonetic/OSA evidence. The prepared-key prototype verifies complete
candidate/evidence equality against production on every fixture query
and every timed cache benchmark query. Existing Phase 2C and Phase 3A
quality report JSON was verified byte-for-byte.

Zero failed tests and no observed final compiler warnings. Verification
used macOS 26.2 (25C56), Apple silicon and Swift 6.3.3 Command Line Tools.
The iOS SDK, full Xcode, XCTest, simulator and device validation remain
pending. Exact build and testing commands are in [README.md](README.md).

## 9. Performance benchmarks

Identical synthetic snapshots of 100, 1,000 and 10,000 contacts and a
fixed 12-query cross-script workload were used in separate release
processes. Two warm-up rounds and five measured rounds provided 60 search
samples per configuration. Native and prepared-key comparison prototypes
have explicitly measured additional normalized-name preparation. After
the first run showed large Foundation transient allocation accumulation,
all measurements were repeated with a scoped autorelease pool per query
and encoding batch. Pool draining is included in elapsed time uniformly;
the native on-demand prototype consumes already normalized input. The
corrected development evaluator report matched the original byte-for-byte.
Only the corrected benchmark observations are reported below. This
controls a command-line memory lifetime artifact without changing
production rules or relevance labels.

| Contacts | Mode | Prep ms | Median ms | p95 ms | Avg. candidates | Max candidates | Peak RSS MiB | RSS increase MiB |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 100 | exact | 1.24 | 0.170 | 0.297 | 1.00 | 2 | 7.62 | 0.92 |
| 100 | existing | 1.26 | 0.012 | 1.055 | 0.33 | 1 | 8.02 | 1.31 |
| 100 | native | 1.59 | 1.523 | 1.674 | 0.25 | 3 | 10.89 | 4.19 |
| 100 | proposed | 1.30 | 0.787 | 0.914 | 1.17 | 3 | 8.11 | 1.41 |
| 100 | cached | 3.14 | 0.194 | 0.325 | 1.17 | 3 | 8.20 | 1.50 |
| 100 | combined | 1.16 | 1.119 | 1.942 | 2.50 | 6 | 8.16 | 1.45 |
| 1,000 | exact | 4.60 | 1.879 | 3.233 | 10.92 | 46 | 8.16 | 1.39 |
| 1,000 | existing | 5.56 | 0.013 | 10.411 | 1.92 | 8 | 8.45 | 1.69 |
| 1,000 | native | 9.08 | 15.348 | 18.598 | 1.50 | 18 | 12.48 | 5.72 |
| 1,000 | proposed | 4.68 | 8.045 | 10.444 | 10.75 | 26 | 8.56 | 1.80 |
| 1,000 | cached | 21.66 | 1.729 | 3.055 | 10.75 | 26 | 10.20 | 3.44 |
| 1,000 | combined | 4.92 | 11.515 | 19.783 | 23.58 | 79 | 8.81 | 2.05 |
| 10,000 | exact | 38.88 | 16.415 | 30.104 | 123.42 | 619 | 12.48 | 5.23 |
| 10,000 | existing | 39.76 | 0.019 | 105.481 | 28.92 | 96 | 12.97 | 5.72 |
| 10,000 | native | 88.62 | 157.980 | 179.390 | 15.92 | 191 | 26.97 | 19.72 |
| 10,000 | proposed | 39.64 | 79.889 | 104.882 | 115.92 | 326 | 13.09 | 5.84 |
| 10,000 | cached | 223.29 | 18.624 | 31.830 | 115.92 | 326 | 29.45 | 22.19 |
| 10,000 | combined | 39.52 | 117.682 | 201.468 | 267.92 | 1018 | 13.72 | 6.47 |

### Key generation overhead

The two encoding-only modes generate eligible keys for every normalized token in the synthetic corpus, including public encoder and evaluation representation overhead. Two warm-ups and five measured batches are used. RSS is the process-wide high-water mark including temporary batch allocations.

| Contacts | Mode | Tokens | Median batch ms | p95 batch ms | Median μs/token | Peak RSS MiB |
|---:|---|---:|---:|---:|---:|---:|
| 100 | nativeEncoding | 200 | 1.313 | 1.436 | 6.567 | 10.84 |
| 100 | proposedEncoding | 200 | 1.138 | 1.269 | 5.691 | 8.23 |
| 1,000 | nativeEncoding | 2,000 | 13.149 | 13.436 | 6.574 | 12.48 |
| 1,000 | proposedEncoding | 2,000 | 11.355 | 11.496 | 5.678 | 9.88 |
| 10,000 | nativeEncoding | 20,000 | 136.148 | 157.519 | 6.807 | 29.30 |
| 10,000 | proposedEncoding | 20,000 | 119.075 | 136.014 | 5.954 | 28.09 |

At 10,000 contacts native on-demand p95 is 179.39 ms, proposed is
104.88 ms and the evaluation-only cached prototype is 31.83 ms.
The proposed cache reduces p95 by about 69.7%, preserving every ordered
identity, token and adjustment in timed query checks. Its snapshot
preparation increases from 39.64 to 223.29 ms and peak process RSS
from 13.09 to 29.45 MiB. The prototype stores complete token keys and
uses the public encoder with an additional normalized-name preparation;
it is not an optimized integrated index. Existing OSA/phonetic search
often abstains immediately on Devanagari, explaining its mixed-workload
median. Peak RSS is the process high-water mark, not exclusive retained
snapshot heap. All device performance claims remain pending.

The results support investigating a bounded prepared-key option for
repeated query use after testing the memory/refresher cost on iOS. Phase 4A
keeps key generation on demand in production.

## 10. Limitations and next development step

- Devanagari and Latin support is restricted to the implemented grammar.
  Unsupported rare vowel signs, conjunct conventions, certain nuktas,
  non-Latin/Devanagari scripts and invalid orthography abstain.
- ASCII Romanization has unavoidable spelling collisions, including
  dental/retroflex distinctions, nasal forms and long/short vowels.
  Original Devanagari and explicit written/adjustment evidence remain
  available.
- Optional single medial and final schwa omission are search aliases,
  not language-wide phonological analysis. Singh, Verma, Swapnil, and
  other informal variants outside the rule set can be missed.
- Candidate matching requires whole aligned tokens in name order.
  Cross-script prefix, edit-distance and phonetic expansion are future
  separately evaluated strategies.
- Lookup-intent labels and the deliberate close-name/absent controls
  are synthetic. The challenge metrics should not be extrapolated to
  natural contact populations.
- Full Xcode, iOS compilation, XCTest, simulator and physical-device
  validation are pending.

Recommend engineering review of the opt-in engine, its bounded variant
method and explicit evidence API. The next stage can evaluate independent
cross-script fuzzy and phonetic extensions on fresh labels and subsequently
design unified ranking that consumes all stages' independent evidence.
Optional cached key storage should be decided with iOS performance data.

## 11. Git and delivery

The Phase 3A checkpoint remains HEAD. Phase 4A adds two production files,
two test files, evaluation-only baseline and cache/benchmark code, fixture
generator and two frozen datasets, development-only comparison script,
native probe, research and result documentation, and compact measurements.
The only prior tracked changes are documentation and the evaluation
executable command dispatch. All historical production source code,
previous tests, fixture judgments and checkpoint metrics are unchanged.
No commit or push occurred. Generated detailed reports and complete
production listing stay under the ignored `.build/phase4a/` directory.
The implementation awaits engineering review.

# SmartContacts Phase 3A — Indian-name phonetic matching report

**Date** 18 December 2026  
**Verified checkpoint** `7cd2b701e41e88a284674a4e45c75dda0295352a`  
**Status** Opt-in production foundation implemented and verified on macOS

## 1. Baseline and repository verification

The clean local main branch and recorded origin/main tracking ref were
already at the Phase 2C commit `feat: add opt-in OSA matching and ambiguity assessment`.
The existing remote is the GitHub SmartContacts repository. Before writing
tests or implementing the encoder, the complete Swift build and all
116 existing tests passed in both debug and release configurations.

The existing OSA, ambiguity assessment, Levenshtein, normalization, index,
and evaluation code were inspected. Phase 3A moves the unchanged Latin
token predicate from the fuzzy scan to NameNormalizer so both fuzzy and
phonetic stages share it. The previous Phase 2C release quality reports
for all 447 queries reproduce byte-for-byte after implementation and
shared evaluation-metric reuse. All previous test sources and fixtures
are preserved.

## 2. Research and algorithm selection

Three categories of approach were considered. English-oriented American
Soundex encodes the initial letter and consonant classes into a short
fixed-width key; this is useful for surname retrieval but its truncation,
vowel omission and class mergers cause collisions, and initial v/w spellings
can produce different codes. The [National Archives guide](https://www.archives.gov/research/census/soundex)
defines the evaluation-only baseline. Longer rule-based spelling keys
preserve more spelling evidence. More aggressive consonant and vowel
mergers could recover alternate Romanizations, but risk merging meaningful
distinctions. A multilingual phoneme or transliteration engine is a
future research problem.

The [Library of Congress Romanization guide](https://guides.loc.gov/south-asian-collection/romanization-and-search-strategies)
explains differences between technical and conventional South Asian
Romanization, and its [Hindi table](https://www.loc.gov/catdir/cpso/romanization/hindi.pdf)
distinguishes vowel lengths, aspirated consonants and other consonant
forms. The [UN Hindi Romanization report](https://arhiiv.eki.ee/wgrs/v2_2/rom1_hi.htm)
also documents these distinctions and alternate v/w conventions.
This justifies a limited spelling-equivalence key, not a claim to infer
a name's pronunciation or the identity of its bearer.

The two datasets and the gates in [ResearchPlan.md](ResearchPlan.md) were
fixed before measuring preliminary development results. The development
experiment compared the traditional Soundex baseline, doubled-vowel
normalization alone, the conservative strategy, and a broader stress
variant also merging single vowels, aspiration and consonant gemination.
All experiments used the independent preliminary OSA reference for
incremental comparisons. The preliminary Soundex and conservative
measurements subsequently reproduced in the Swift evaluator.

| Approach | Precision | Recall | Extra relevant pairs over OSA | Extra false pairs over OSA | Preserved-distinction violations | Distinct-token key collision pairs |
|---|---:|---:|---:|---:|---:|---:|
| Soundex | 10.42% | 71.05% | 17 | 188 | 3 | 84 |
| Length-only | 84.00% | 55.26% | 16 | 3 | 0 | 3 |
| **Conservative** | **89.19%** | **86.84%** | **19** | **3** | **0** | **3** |
| Broad | 50.79% | 84.21% | 18 | 18 | 3 | 22 |

Conservative rules met the frozen 65% minimum precision gate, exceeded
Soundex, added at least five useful beyond-OSA pairs with more relevant
than false additions, and preserved all named distinction controls.
They recovered more new positives than length-only. The broad variant
failed the criteria. The conservative strategy was selected and documented
before the encoder and matcher existed, and before held-out scoring.
The holdout was evaluated once after production development results
reproduced the preliminary result. No held-out tuning was performed.

## 3. Production source and architecture

| File | Responsibility |
|---|---|
| [PhoneticEncoder.swift](../../Sources/SmartContactsCore/PhoneticEncoder.swift) | Reusable native Swift phonetic key |
| [PhoneticMatcher.swift](../../Sources/SmartContactsCore/PhoneticMatcher.swift) | Phonetic candidate and evidence retrieval |
| [NameNormalizer.swift](../../Sources/SmartContactsCore/NameNormalizer.swift) | Existing normalization plus shared Latin token predicate |
| [FuzzyCandidateSearch.swift](../../Sources/SmartContactsCore/FuzzyCandidateSearch.swift) | Reuse the same unchanged Latin predicate |

Complete source listings are also available in
`.build/phase3a/ProductionSources.md`. The matcher consumes the existing
immutable ContactSearchIndex, reuses normalized display-name tokens,
and returns a `PhoneticMatch` containing the original contact,
`matchedToken` and `phoneticKey`. It excludes every stable identifier
already covered by exact or partial matching, including coverage through
another record with the same ID. It chooses the lexically earliest matching
token for a record, then orders results by normalized display name, ID,
token and display-name UTF-8 bytes and returns one record per ID.
It can return the same ID as independent OSA search so both sources of
matching evidence are available.

```mermaid
flowchart TD
    A["ContactSearchIndex: normalized records"] --> B["PhoneticMatcher"]
    Q["Query"] --> N["NameNormalizer"]
    N --> K["PhoneticEncoder"]
    K --> B
    B --> C["Exact/partial ID exclusion"]
    C --> E["PhoneticMatch: ID, original name, token, key"]
    A --> O["Existing OSAMatcher"]
    O --> F["Independent OSA evidence"]
    E --> R["Future ranking"]
    F --> R
```

## 4. Encoding rules and examples

Process the normalized Latin single token with Swift Characters.
Require at least four input and four output characters. Runs of two or
more identical vowels a/e/i/o/u reduce to a/i/i/u/u respectively; isolated
vowels retain their identity. Map w to v, and a terminal ay to ai.
All other characters, including eligible non-ASCII Latin characters
preserved by NameNormalizer, remain in the key. Aspiration, sh/s, other
consonants, doubled consonants and other vowel qualities are preserved.
The algorithm has a single explainable pass, O(L) scanning and O(L) key
storage in token length, in addition to input normalization and validation.

| Inputs | Key or distinction |
|---|---|
| Pooja / Puja | puja |
| Shivam / Shiwam | shivam |
| Vikram / Wikram | vikram |
| Tanmay / Tanmai | tanmai |
| Geeta / Gita | gita |
| Veenapani / Winapani | vinapani |
| Kapoor / Kapur | kapur |
| Bala / Bhala | bala / bhala |
| Shiva / Siva | shiva / siva |
| Bhat / Bhatt | bhat / bhatt |
| Rohul / Røhul | rohul / røhul |
| Sud / Sood | ineligible, key shorter than four |

Matching keys are deterministic textual evidence. They may map different
names to the same key, and are not a probability of contact identity.
The existing accent-folding normalizer already loses some diacritic-marked
distinctions in technical Romanization. Multiword, mixed-script, numeric,
empty and unsupported-script queries are outside this stage. The rules are
not language identification, phoneme prediction or cross-script conversion.

## 5. Dataset composition and labeling

The [generator](Datasets/generate.py) defines explicit synthetic query
intent, intended identifiers, nearby distinct negative identifiers and
absent identities. The independent background rosters use fixed seeds
3101 and 3102. Both generated files regenerate byte-for-byte. The holdout
contains no exact contact or declared family token shared with previous fuzzy
dataset contacts or Latin queries, and no declared family overlaps the new
development split. This verifies the declared families and literal token
separation, not exhaustive linguistic equivalence across all languages.

| Composition | Development | Fresh held-out |
|---|---:|---:|
| Contacts | 199 | 190 |
| Queries | 79 | 69 |
| Eligible Latin queries | 76 | 66 |
| Queries with relevant fuzzy-stage IDs | 34 | 28 |
| Relevant query/contact pairs | 38 | 33 |
| Queries with empty expectations | 42 | 38 |
| Curated families | 30 | 27 |
| Duplicate display-name groups | 4 | 4 |
| Background combinations | 100 | 100 |
| Explicit preserved-distinction probes | 5 | 5 |
| Gated / unsupported controls | 3 | 3 |

All 389 contact identifiers and the 148 query IDs are synthetic within their
respective partitions. Short Latin probes with intended relevant contacts
remain in the eligible denominator even when an algorithm abstains; the
existing exact/partial stage is accounted for explicitly in labels.
Identically named distinct identities can both be relevant when the
written lookup intends both records. Different similarly spelled identities
can be negative even if their keys coincide. The dataset intentionally
stresses Romanization variations and local distractors; it estimates
performance on this challenge distribution, not population frequencies.

## 6. Quality evaluation

A = existing Levenshtein, B = existing raw OSA, C = traditional Soundex,
D = production conservative phonetic matcher, E = evaluation-only stable
union of B followed by unseen IDs from D. E retains both kinds of evidence
on overlapping IDs. It is a retrieval comparison with deliberately simple
ordering. P@5 averages five slots including empty slots; R@5 averages recall
on answerable queries. Metrics use eligible Latin queries. All six gated
or unsupported-script controls returned empty candidates for every policy.

### Development set

| Policy | TP | FP | FN | Precision | Recall | FPR | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 16 | 48 | 22 | 25.00% | 42.11% | 0.32% | 41.18% | 4.21% | 47.06% | 50.00% | 0.842 |
| B | 16 | 49 | 22 | 24.62% | 42.11% | 0.32% | 38.24% | 4.21% | 47.06% | 50.00% | 0.855 |
| C | 27 | 232 | 11 | 10.42% | 71.05% | 1.54% | 38.24% | 6.58% | 61.76% | 14.29% | 3.408 |
| D | 33 | 4 | 5 | 89.19% | 86.84% | 0.03% | 85.29% | 8.68% | 85.29% | 92.86% | 0.487 |
| E | 35 | 52 | 3 | 40.23% | 92.11% | 0.34% | 67.65% | 9.21% | 91.18% | 45.24% | 1.145 |

### Fresh held-out set

| Policy | TP | FP | FN | Precision | Recall | FPR | Top-1 | P@5 | R@5 | No-match rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 18 | 70 | 15 | 20.45% | 54.55% | 0.56% | 50.00% | 5.45% | 50.00% | 26.32% | 1.333 |
| B | 18 | 70 | 15 | 20.45% | 54.55% | 0.56% | 50.00% | 5.45% | 50.00% | 26.32% | 1.333 |
| C | 22 | 136 | 11 | 13.92% | 66.67% | 1.09% | 50.00% | 6.67% | 71.43% | 10.53% | 2.394 |
| D | 26 | 7 | 7 | 78.79% | 78.79% | 0.06% | 75.00% | 7.88% | 78.57% | 89.47% | 0.500 |
| E | 30 | 73 | 3 | 29.13% | 90.91% | 0.58% | 60.71% | 9.09% | 92.86% | 26.32% | 1.561 |

## 7. Incremental relevant contacts beyond OSA

| Dataset | Additional relevant query/ID pairs | Distinct added relevant IDs | Additional false pairs | Distinct added false IDs | Incremental precision |
|---|---:|---:|---:|---:|---:|
| development | 19 | 17 | 3 | 3 | 86.36% |
| held-out | 12 | 12 | 3 | 3 | 80.00% |

The combined candidates contain 31 additional relevant query/contact pairs (29 distinct IDs across partitions) and six additional false pairs. Combined recall increases from 42.11% to 92.11% on development and from 54.55% to 90.91% on the fresh holdout. D also independently returns relevant identities found by OSA (14 relevant pairs on each split). The OSA-first union retains the existing OSA false positives, which explains its lower precision and top-1 relative to phonetic-only search. Ranking across stages is a future task.

## 8. Collision analysis

| Dataset | Policy | Encoded distinct tokens | Distinct keys | Colliding pairs | Pair collision rate | Tokens in collision buckets |
|---|---|---:|---:|---:|---:|---:|
| development | soundex | 118 | 62 | 84 | 1.21686% | 72.03% |
| development | phonetic | 116 | 113 | 3 | 0.04498% | 5.17% |
| held-out | soundex | 115 | 62 | 82 | 1.25095% | 68.70% |
| held-out | phonetic | 115 | 111 | 4 | 0.06102% | 6.96% |


Even the narrow key has collisions. Poojaa and Puja share puja; Vishaal
and Vishal share vishal; Desaai and Desai share desai. They remain separate
synthetic contact identities. Absent Geetaa and Sangeetaa can retrieve
stored Geeta and Sangeeta, illustrating the irreducible ambiguity of key
equality. There were zero named hard-negative admissions across all ten
explicit preserved-distinction probes. Soundex creates broad buckets
including Bala/Bela/Bhala and Karan/Kiran/Kharan on the development set.
The broader preliminary encoder merged three explicitly distinct pairs.

Additional wins beyond OSA include Pooja/Puja, Gita/Geeta, Mira/Meera,
Winapani/Veenapani, Hareesh/Harish, Kapur/Kapoor, Suvir/Suveer,
Navnit/Navneet, Rupa/Roopa, Madhavi/Madhavee and Moole/Mule. The new
false positives beyond OSA include Puja/Poojaa, Eesha/Ishaa,
Wishal/Vishaal, Waasudev/Vasudew and Desay/Desaai. Detailed ordered hits,
false positive IDs, false negative IDs and all additional pairs are
available in the report artifacts.

False negatives remain for Verma/Varma (single vowel quality), Bhatt/Bhat
(gemination), Laxmi/Lakshmi (consonant cluster changes), Cauvery/Kaveri
(more complex Romanization), Chithra/Chitra (aspiration spelling),
Rachna/Rachana (vowel omission), Setty/Shetty (sibilant distinction), and
short names such as Uma/Ooma and Ovi/Ovee. These deliberate scope limits
avoid unsafe global mergers. The held-out false positives and false
negatives were analyzed only after evaluation; the algorithm stayed frozen.

## 9. Debug and release tests

The 18 new tests were written and executed before implementation, producing
the expected missing API compilation errors. After implementation, all
tests passed in debug and optimized release. Coverage includes required
variants, normalization, Latin Unicode, short/empty/mixed-script gates,
unrelated names, deterministic key collisions, preservation of aspiration
and consonants, duplicate IDs and display names, surname matches, exact/
partial suppression, and independent OSA/phonetic evidence. Original
behavior was verified by the complete existing suite and by comparing
prior Phase 2C per-query evaluation JSON byte-for-byte.

| Suite | Debug passed | Release passed |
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
| **Total** | **134** | **134** |

Zero final failures or observed compiler warnings. macOS 26.2, Apple
silicon and Swift 6.3.3 Command Line Tools were used. Full Xcode,
XCTest, native iOS compilation and simulator/device verification remain
pending. All execution commands are documented in [README.md](README.md).

## 10. Release benchmark

Each search configuration ran in a separate release process over identical
synthetic snapshots and a fixed twelve-query workload containing vowel
variants, consonant variants, short, exact and absent queries. The base
index uses plain normalized-name preparation. Soundex and the cached
phonetic prototype additionally build a key dictionary. Two warm-up
rounds and five measured rounds yield 60 latency samples per configuration.
Peak RSS is process high-water including the runtime and temporary
allocations; index preparation is timed separately.

| Contacts | Mode | Prep ms | Median ms | p95 ms | Avg. candidates | Max candidates | Peak RSS MiB | RSS increase MiB |
|---:|---|---:|---:|---:|---:|---:|---:|---:|
| 100 | levenshtein | 2.06 | 0.723 | 0.823 | 0.83 | 3 | 7.78 | 1.23 |
| 100 | osa | 1.30 | 0.816 | 0.920 | 0.92 | 3 | 7.80 | 1.25 |
| 100 | soundex | 2.63 | 0.109 | 0.124 | 1.92 | 4 | 7.70 | 1.16 |
| 100 | phonetic | 1.51 | 0.921 | 1.082 | 1.00 | 2 | 7.86 | 1.30 |
| 100 | cachedPhonetic | 3.05 | 0.106 | 0.117 | 1.00 | 2 | 8.00 | 1.45 |
| 100 | combined | 1.31 | 1.472 | 1.543 | 1.50 | 3 | 7.97 | 1.42 |
| 1,000 | levenshtein | 3.92 | 6.235 | 7.864 | 9.58 | 27 | 8.23 | 1.66 |
| 1,000 | osa | 5.17 | 6.715 | 7.013 | 10.83 | 28 | 8.25 | 1.67 |
| 1,000 | soundex | 12.78 | 1.036 | 1.105 | 22.17 | 90 | 9.28 | 2.70 |
| 1,000 | phonetic | 4.20 | 8.138 | 8.456 | 11.50 | 36 | 8.41 | 1.83 |
| 1,000 | cachedPhonetic | 20.82 | 1.213 | 1.300 | 11.50 | 36 | 9.48 | 2.91 |
| 1,000 | combined | 4.17 | 14.562 | 18.041 | 17.83 | 63 | 8.69 | 2.11 |
| 10,000 | levenshtein | 39.09 | 64.981 | 77.994 | 111.50 | 351 | 11.59 | 4.88 |
| 10,000 | osa | 32.38 | 68.297 | 80.359 | 122.42 | 351 | 11.62 | 4.91 |
| 10,000 | soundex | 119.73 | 9.907 | 11.639 | 242.42 | 985 | 23.08 | 16.36 |
| 10,000 | phonetic | 33.44 | 83.621 | 96.420 | 114.50 | 333 | 11.56 | 4.84 |
| 10,000 | cachedPhonetic | 208.04 | 10.164 | 11.725 | 114.50 | 333 | 23.42 | 16.70 |
| 10,000 | combined | 33.77 | 151.980 | 172.996 | 188.58 | 684 | 12.28 | 5.56 |

### Public phonetic encoding overhead

The encoding-only process measures five full-corpus encoding runs after two warm-up runs, using the public encoder on already normalized tokens. These times include the public API normalization call, unlike the internal matcher path that directly encodes normalized tokens. Batch array allocations contribute to the encoding process peak RSS.

| Contacts | Tokens | Encoded tokens | Median corpus ms | p95 corpus ms | Median μs/token | Peak RSS MiB |
|---:|---:|---:|---:|---:|---:|---:|---:|
| 100 | 200 | 188 | 1.104 | 1.117 | 5.521 | 8.12 |
| 1,000 | 2,000 | 1,846 | 13.713 | 13.739 | 6.857 | 11.55 |
| 10,000 | 20,000 | 18,482 | 116.169 | 125.490 | 5.808 | 46.33 |

### Cache recommendation

At 10,000 contacts direct phonetic p95 is 96.42 ms. The key-bucket
prototype lowers it to 11.72 ms (87.8% reduction) while preserving ordered
identities and matched tokens on every quality and timed benchmark query.
Snapshot preparation rises from 33.44 to 208.04 ms, and process peak RSS
from 11.56 to 23.42 MiB. The prototype repeats name normalization during
supplementary cache construction because it uses the public API. This
measurement includes its key dictionary rather than a fully integrated
production snapshot. Cached Soundex is compared with cached phonetic for
similar preparation strategy; its candidate count is substantially larger
for this workload.

Prepare keys for repeated search only if the refresh/memory trade-off is
acceptable on supported devices. The Phase 3A production path remains
simple and on-demand; the benchmark cache is evaluation code. Device
performance and a possible shared prepared-key representation can be
reviewed before adopting cache storage in the application.

## 11. Known limitations and next step

Precision results support the limited opt-in phonetic retrieval foundation
on these synthetic families. They do not establish language-wide accuracy:
identity relevance, spoken pronunciation, regional Romanization, schwa
omission, consonant clusters and native-script transliteration require
more independent evidence. Both input and resultant key length gates omit
legitimate short names. Key collisions are fundamentally ambiguous, and
alphabetical ordering inside one key bucket has limited relevance signal.
OSA and phonetic union raises recall but preserves irrelevant OSA matches.
The application will need a separate ranker and additional relevance
judgments, with distinct match evidence and stable identity.

Recommend review of the new encoder and candidate API, with an optional
key cache considered after iOS performance measurements. Subsequent
transliteration research should remain independent and use a fresh
judged dataset before final search ranking decisions. No production
cross-stage ranking, transliteration, contact permission logic or UI was
implemented.

## 12. Git and artifacts

The verified Phase 2C commit remains HEAD. Phase 3A production sources,
two test files, dataset generator, synthetic JSON fixtures, development-only
exploration, evaluator changes, documentation and compact metrics are
uncommitted review deliverables. Detailed JSON, complete production source
listing, baseline logs and benchmarks are available under
`.build/phase3a/`. No commits or pushes were performed.

# SmartContacts Phase 2C — Production OSA matching foundation

**Date** 18 December 2026
**Research checkpoint** `9337d93e0a712c4f8eee08c96842c3055ebf31f5`
**Status** Implemented and verified on macOS, pending engineering review

## 1. Research checkpoint verification

The worktree was clean at the start, and both local `main` and the
local remote-tracking ref `origin/main` already pointed to the requested
`test: expand fuzzy matching evaluation and algorithm verification` commit.
The historical Phase 2B baseline `85434f287065effb8ebfe39efdacec3808012e94`
is its direct predecessor. The existing checkpoint therefore satisfies
Task 1 without a redundant commit.

Phase 2B's ten changed files were reviewed. Regenerating the development
and held-out fixtures into a scratch directory produced byte-for-byte
matches to the tracked JSON. The generator's partition and legacy-token
separation assertions passed. Inspection against the predecessor fixture
confirmed all records and all query fields except descriptive `kind` and
`intent` metadata for q08, q23 and q53 are identical. Those corrections
reflect the previously verified edit distances. The quality reports for
all three fixtures reproduced the committed Phase 2B metrics exactly
before the implementation. The benchmark protocol, historical results
and preparation asymmetry were documented in [Phase2BResults.md](Phase2BResults.md).

The generated fixture identities and names originate in the synthetic
roster generator and legacy synthetic fixtures. No personal contact APIs,
external datasets, credentials, secret-like token patterns or contact
addresses were found in the reviewed changes. No build artifacts are
tracked in the checkpoint. The baseline build and all 96 original tests
passed before the new tests were written.

## 2. Complete production source manifest

The complete new and modified production sources are available individually.

| Source | Status | Responsibility |
|---|---|---|
| [OptimalStringAlignment.swift](../../Sources/SmartContactsCore/OptimalStringAlignment.swift) | New | Reusable bounded OSA distance |
| [OSAMatcher.swift](../../Sources/SmartContactsCore/OSAMatcher.swift) | New | Opt-in candidate generation and mathematical matching evidence |
| [OSAAmbiguityAssessment.swift](../../Sources/SmartContactsCore/OSAAmbiguityAssessment.swift) | New | Preferred and additional candidate classification |
| [FuzzyCandidateSearch.swift](../../Sources/SmartContactsCore/FuzzyCandidateSearch.swift) | New | Shared eligibility, exact/partial exclusion, candidate selection and ordering |
| [ContactSearchIndex.swift](../../Sources/SmartContactsCore/ContactSearchIndex.swift) | Modified | Optional prepared Latin token and Character arrays for both matchers |
| [FuzzyMatcher.swift](../../Sources/SmartContactsCore/FuzzyMatcher.swift) | Modified | Reuse common candidate scan with the original Levenshtein calculation |
| [FuzzyMatch.swift](../../Sources/SmartContactsCore/FuzzyMatch.swift) | Modified | Clarify Levenshtein result semantics in documentation |

The generated complete source listing is at
`.build/phase2c/ProductionSources.md`. Production `FuzzyMatch.editDistance`
continues to mean Levenshtein distance, and its properties and initializer
are preserved. No dependency or deployment-target changes were made.

## 3. OSA algorithm and architecture

`OptimalStringAlignment.distance(_:_:maximumDistance:)` accepts Swift
strings and returns an optional edit distance when it is within the budget.
The reusable algorithm compares Unicode `Character` values and handles
insertions, deletions, substitutions and adjacent transpositions.
With insertion/deletion/substitution, the matrix recurrence is the familiar
minimum of three predecessor cells. When crossed neighboring characters
are equal, the algorithm also considers the cell two rows and columns
earlier plus one. OSA restricts repeated editing of a substring and differs
from unrestricted Damerau-Levenshtein distance. The public raw distance
API does not normalize strings; the search API does.

The algorithm rejects impossible length differences, caps the budget at
the longer input length, computes only cells within the diagonal edit
band, and allocates three independent rolling rows over the shorter input.
It uses a sentinel above the maximum distance outside this band. Since
a transposition may jump two rows, two consecutive over-budget rows allow
early rejection. For longer length L, shorter length S and threshold k,
the bounded calculation visits O(L × min(S, 2k+1)) active cells and
uses O(S) row storage plus input Character arrays.

```mermaid
flowchart TD
    Q["NameNormalizer"] --> X["Shared fuzzy candidate scan"]
    I["ContactSearchIndex: normalized names, optional prepared tokens"] --> X
    X --> L["Bounded Levenshtein"]
    X --> O["Bounded OSA"]
    L --> R["FuzzyMatch"]
    O --> C["OSACandidateSet: every eligible deduplicated OSAMatch"]
    C --> A["OSAAmbiguityAssessment"]
    A --> P["Preferred"]
    A --> D["Additional"]
    P --> B["Combined"]
    D --> B
```

All existing Latin single-token gates and 0–4, 5–7, 8+ length thresholds
are preserved. Exact/partial coverage from any record suppresses that
identifier. Each candidate contains the original record, best normalized
matched token, `osaEditDistance`, and normalized similarity
`1 - distance / max(normalized query length, matched token length)`.
The similarity is mathematical matching evidence.

Candidate generation orders by distance, normalized display name, ID,
matched token, then original display UTF-8 bytes. The separate assessment
uses the Phase 2B F rules: similarity at least 0.80, descending similarity
with OSA order breaking ties, and preference abstention for 5–7 character
queries with multiple distinct eligible winning tokens or a multiple-token,
two-edit-only eligible group. The integer threshold and ratio comparisons
preserve exact boundary behavior. Every remaining candidate is additional,
in raw OSA order. The combined view concatenates preferred and additional
and contains all raw OSA identifiers exactly once. Candidate generation
does not depend on ambiguity classification.

`ContactSearchIndex(contacts:prepareFuzzyTokens:)` optionally prepares
eligible Latin tokens and Character arrays once for both algorithms. The
original initializer retains normalized names only. Exact/partial search
and fuzzy exclusion use the normalized name in both modes.

## 4. Test-first implementation and complete regression

Before the production APIs existed, the added test files were executed
and compilation failed on the missing OSA API, establishing the test-first
checkpoint. Production changes and experimental evaluator integration
followed. Debug checks initially passed, but the first optimized evaluator
and release test run exposed incorrect distances in the initial shared-array
rolling-row initialization. Allocating all three rows independently
resolved the optimized failures. Both complete suites and the release
evaluator oracle subsequently passed. This matters because the production
feature is intended for optimized builds.

| Suite | Debug passed | Release passed | Failed in final runs |
|---|---:|---:|---:|
| NameNormalizerTests | 17 | 17 | 0 |
| ExactPartialMatcherTests | 31 | 31 | 0 |
| ContactSearchIndexTests | 12 | 12 | 0 |
| FuzzyMatcherTests | 26 | 26 | 0 |
| FuzzyThresholdBoundaryTests | 6 | 6 | 0 |
| FuzzyReferenceTests | 4 | 4 | 0 |
| OptimalStringAlignmentTests | 7 | 7 | 0 |
| OSAMatcherTests | 13 | 13 | 0 |
| **Total** | **116** | **116** | **0** |

All original 96 cases were preserved. Twenty new cases cover every required
operation, empty/negative/boundary budgets, canonical grapheme equivalence,
Unicode Latin and multi-scalar Character distances, restricted OSA
semantics, query gates, duplicate identity, exact/partial exclusion,
deterministic ranking, prepared/unprepared equivalence, and preferred and
additional preservation. The additional similarity-ordering regression
checks the longer denominator for Venkatesan candidates.

The test-only full matrix is independent of the rolling band. Exhaustive
testing covers 121 words (including empty strings) across 14,641 pairs
and five budgets (73,205 assertions). A deterministic randomized test
covers 600 ASCII/Unicode pairs, five budgets and both operand orders
(6,000 comparisons), including accepted and rejected pairs. A randomized
end-to-end candidate test checks 90 synthetic snapshots with 13 records
each, verifying full candidate IDs, distances and order against the
independent reference. The optimized evaluator additionally verifies
the OSA oracle over all short word pairs and budgets before scoring.
All four required lookups, Dharmendra/Dharmender, Raijv/Rajiv,
Shamra/Sharma and Guarav/Gaurav, pass. The shorter transpositions remain
unavailable through the default Levenshtein API under the existing budget.

The complete Swift builds and tests passed in debug and release, with
no observed compiler errors or warnings in the final runs. Commands are
in [README.md](README.md). Verification was on macOS 26.2 (25C56), Apple
silicon and Swift 6.3.3 with Command Line Tools. The iOS SDK remains
unavailable, full Xcode, XCTest, simulator and device checks remain pending.

## 5. Quality comparison

The production evaluator compares A (existing Levenshtein), B (all OSA
candidates), C (conservative preferred candidates), and D (preferred plus
additional). The Phase 2B datasets and labels are unchanged. There are 64
legacy, 166 development and 177 previously held-out eligible queries,
and 40 total gated/unsupported-script controls. All controls passed for
all four policies. The previous per-query A results match exactly on
all 447 queries. B and C likewise match previously observed Phase 2B
results wherever those policies were measured.

The previously held-out fixture is a reused regression dataset because
its prior results are known. No policy parameters were adjusted based
on its Phase 2C results. A fresh independent evaluation population is
needed before final policy approval.

Metrics pool query/contact pairs for precision and recall, measure top-1
over answerable queries, calculate P@5 over five slots (including empty
slots), macro R@5 over answerable queries, and no-match rejection over
empty fuzzy-stage expectations. Counts include each relevant or irrelevant
ID once per query. See [Phase2CMetrics.json](Phase2CMetrics.json) for
exact values and all deferred relevant identities. Per-query reports are
under `.build/phase2c/quality/`.

### Legacy challenge

| Policy | TP | FP | FN | Precision | Recall | FPR | Top-1 | P@5 | R@5 | Rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 48 | 51 | 4 | 48.48% | 92.31% | 1.09% | 75.00% | 15.00% | 91.67% | 37.50% | 1.547 |
| B | 50 | 53 | 2 | 48.54% | 96.15% | 1.13% | 79.17% | 15.62% | 95.83% | 37.50% | 1.609 |
| C | 34 | 18 | 18 | 65.38% | 65.38% | 0.38% | 62.50% | 10.63% | 66.67% | 68.75% | 0.812 |
| D | 50 | 53 | 2 | 48.54% | 96.15% | 1.13% | 79.17% | 15.62% | 95.83% | 37.50% | 1.609 |

### Development set

| Policy | TP | FP | FN | Precision | Recall | FPR | Top-1 | P@5 | R@5 | Rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 144 | 81 | 23 | 64.00% | 86.23% | 0.16% | 83.08% | 17.35% | 86.15% | 16.67% | 1.355 |
| B | 157 | 87 | 10 | 64.34% | 94.01% | 0.17% | 91.54% | 18.92% | 94.62% | 16.67% | 1.470 |
| C | 148 | 40 | 19 | 78.72% | 88.62% | 0.08% | 89.23% | 17.83% | 89.62% | 44.44% | 1.133 |
| D | 157 | 87 | 10 | 64.34% | 94.01% | 0.17% | 91.54% | 18.92% | 94.62% | 16.67% | 1.470 |

### Previously held-out regression set

| Policy | TP | FP | FN | Precision | Recall | FPR | Top-1 | P@5 | R@5 | Rejection | Avg. candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 146 | 78 | 23 | 65.18% | 86.39% | 0.14% | 84.89% | 16.50% | 85.61% | 21.05% | 1.266 |
| B | 163 | 83 | 6 | 66.26% | 96.45% | 0.15% | 95.68% | 18.42% | 96.40% | 21.05% | 1.390 |
| C | 158 | 48 | 11 | 76.70% | 93.49% | 0.09% | 93.53% | 17.85% | 92.81% | 31.58% | 1.164 |
| D | 163 | 83 | 6 | 66.26% | 96.45% | 0.15% | 95.68% | 18.42% | 96.40% | 21.05% | 1.390 |

### Preferred and additional candidate retention

| Dataset | Relevant IDs deferred by ambiguity gate | Relevant IDs below similarity floor | Total deferred by C | Restored by D |
|---|---:|---:|---:|---:|
| development | 8 | 1 | 9 | 9 |
| held-out | 3 | 2 | 5 | 5 |
| legacy | 16 | 0 | 16 | 16 |

Raw B and combined D have identical candidate membership for every query. The only raw-to-combined order change on these datasets is the legacy Venkatesan case, where normalized similarity promotes Venkateswar above Venkatesh. Top-1 and P@5/R@5 are unchanged between B and D in these measurements. All 30 relevant query/contact pairs deferred by preferred classification are available in the additional group. Of these, 27 were deferred by ambiguity and three by the similarity floor.

## 6. Matched preprocessing performance benchmarks

Each separate release process uses the same synthetic collection and fixed 12-query Phase 2B workload, two warm-up rounds, and five measured rounds (60 samples). The workload includes both matches and absent/short queries. Both matchers use the identical snapshot preprocessing option at each size. The measurements include result construction and sorting, and C/D additionally include the ambiguity assessment. Prep is measured separately; the peak RSS is the process high-water mark (MiB), with increase since before snapshot preparation. It includes runtime and temporary allocations.

| Contacts | Preparation | Policy | Prep ms | Median ms | p95 ms | Mean candidates | Max candidates | Peak RSS MiB | RSS increase MiB |
|---:|---|---|---:|---:|---:|---:|---:|---:|---:|
| 100 | plain | A | 2.03 | 0.524 | 0.693 | 0.83 | 3 | 7.98 | 1.22 |
| 100 | plain | B | 1.29 | 0.497 | 0.630 | 0.83 | 3 | 8.03 | 1.27 |
| 100 | plain | C | 1.18 | 0.483 | 0.646 | 0.67 | 3 | 8.03 | 1.27 |
| 100 | plain | D | 1.20 | 0.511 | 0.662 | 0.83 | 3 | 8.03 | 1.27 |
| 100 | prepared | A | 2.22 | 0.127 | 0.143 | 0.83 | 3 | 8.02 | 1.25 |
| 100 | prepared | B | 2.05 | 0.146 | 0.165 | 0.83 | 3 | 8.06 | 1.30 |
| 100 | prepared | C | 2.11 | 0.149 | 0.169 | 0.67 | 3 | 8.09 | 1.33 |
| 100 | prepared | D | 2.06 | 0.149 | 0.172 | 0.83 | 3 | 8.09 | 1.33 |
| 1,000 | plain | A | 4.07 | 4.931 | 6.053 | 10.42 | 30 | 8.41 | 1.59 |
| 1,000 | plain | B | 4.19 | 5.214 | 6.420 | 10.42 | 30 | 8.47 | 1.66 |
| 1,000 | plain | C | 4.05 | 5.228 | 6.380 | 8.25 | 30 | 8.56 | 1.75 |
| 1,000 | plain | D | 4.18 | 5.049 | 6.177 | 10.42 | 30 | 8.58 | 1.77 |
| 1,000 | prepared | A | 12.67 | 1.274 | 1.426 | 10.42 | 30 | 8.80 | 1.98 |
| 1,000 | prepared | B | 12.45 | 1.455 | 1.672 | 10.42 | 30 | 8.83 | 2.02 |
| 1,000 | prepared | C | 11.91 | 1.412 | 1.638 | 8.25 | 30 | 8.94 | 2.12 |
| 1,000 | prepared | D | 12.38 | 1.395 | 1.614 | 10.42 | 30 | 8.94 | 2.12 |
| 10,000 | plain | A | 36.54 | 51.355 | 59.757 | 117.75 | 318 | 11.88 | 4.95 |
| 10,000 | plain | B | 35.63 | 53.349 | 64.077 | 117.75 | 318 | 11.86 | 4.94 |
| 10,000 | plain | C | 35.66 | 53.946 | 62.197 | 93.58 | 318 | 12.05 | 5.12 |
| 10,000 | plain | D | 36.32 | 52.634 | 61.250 | 117.75 | 318 | 12.11 | 5.19 |
| 10,000 | prepared | A | 114.05 | 13.170 | 14.900 | 117.75 | 318 | 15.22 | 8.30 |
| 10,000 | prepared | B | 117.98 | 14.247 | 16.895 | 117.75 | 318 | 15.23 | 8.31 |
| 10,000 | prepared | C | 116.14 | 14.417 | 17.022 | 93.58 | 318 | 15.42 | 8.50 |
| 10,000 | prepared | D | 116.05 | 14.607 | 17.273 | 117.75 | 318 | 15.44 | 8.52 |

At 10,000 records, plain A/B p95 was 59.76/64.08 ms, and prepared A/B
p95 was 14.90/16.90 ms. With equivalent preparation, B's p95 was 7.2%
higher in the plain mode and 13.4% higher in the prepared mode for this
workload. This is the observed end-to-end effect of the algorithm and
result representation; it does not isolate a distance kernel from all
search overhead. Prepared token storage lowered A's p95 by 75.1% and B's
by 73.6%. Thus the large latency improvement observed in Phase 2B was
principally associated with token preparation, available to either
algorithm. OSA is justified by candidate recall gains rather than faster
matching under equivalent preparation.

Prepared B took 117.98 ms for snapshot creation compared with 35.63 ms
plain, and peak RSS increased from 11.86 to 15.23 MiB. Prepared A had
a similar trade-off (114.05 ms preparation and 15.22 MiB peak RSS). The
preferred-plus-additional assessment's prepared p95 was 17.27 ms, with
15.44 MiB peak RSS. These are macOS process high-water marks, not exclusive
snapshot heap figures. The benchmark uses the fixed prior workload;
candidate counts are equal for A, B and D on those specific queries,
whereas broader quality evaluation demonstrates OSA recall gains.

## 7. Limitations and recommended next step

OSA improves short transposition recovery with the unchanged fuzzy
budget, but cannot resolve contact identity based on lexical proximity
alone. Some variants still require more than two edits. The ambiguity
assessment can defer true matches, particularly in dense clusters.
Legacy preferred-only recall remains 65.38%, whereas retaining all
candidates achieves 96.15%. OSA raw/combined precision on the legacy
set remains 48.54%. Similarity and preference should be treated as
ranking evidence rather than an identity decision. The best token per
ID is selected; alternate tokens of that same record do not currently
have individual result evidence. The exact/partial classifier continues
to scan all normalized records, followed by candidate token comparisons.
Snapshot preparation trades refresh time and memory for repeated-query
latency. Production iOS compatibility, memory, battery, cancellation
and responsiveness remain to be measured.

Review the opt-in OSA API and ambiguity contract. If approved, retain
both candidate groups for future unified ranking, and construct a fresh,
independently separated evaluation dataset before approving any final
fuzzy policy or ranking decisions. Introduce phonetic/transliteration
stages separately in subsequent phases. No final cross-stage ordering
or new default matching policy is approved or applied.

## 8. Git and review deliverables

The research checkpoint was already committed at the beginning of the
task. Phase 2C changes are left uncommitted and no push was made.
Tracked fixture data and Phase 2B measurements were preserved. New files
are the four production files in the source manifest, two new test
files, this report and Phase2CMetrics.json. Modified files are the
three production files in the source manifest, project README, evaluator
README and Research.swift. Build and evaluation outputs remain ignored
under .build/phase2c/ and the documented local caches.

The complete production OSA foundation is ready for engineering review.

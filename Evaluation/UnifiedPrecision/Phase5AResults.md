# SmartContacts Phase 5A engineering review

Verified on December 18, 2026 (macOS local development environment).

## 1. Executive summary and checkpoint

Phase 5A implements a unified, deterministic retrieval and ranking API
with a primary/additional presentation contract. The frozen policy
improves combined Top-1 on fresh held-out queries from 30/50 to 32/50
(60% to 64%) with identical combined membership and 51/52 relevant pairs
(98.08% recall). MRR moves from 0.7667 to 0.7900. This is a modest
aggregate improvement on a small synthetic held-out sample. The major
typing-category regression (5/7 to 1/7) and low combined precision
(29.48%) preclude a claim of production-ready relevance. The primary
group increases precision to 46.58% but captures only 34/52 relevant
pairs. The full union preserves the remaining 17 retrieved relevant pairs.

Verified baseline was a clean `main` at
`95efb193bd680df3c60ce228054a2fe980dd6962`
(`feat: add bidirectional Hindi-English transliteration matching`),
equal to locally recorded `origin/main`. Remote configured as
`https://github.com/tanmaytyagii/SmartContacts.git`.
The Phase 4A combined eligible held-out precision, recall and Top-1
reproduced exactly (47.72%, 96.91%, 43.55%). The original 153 tests passed
in debug and release. The preceding commits are `ca254b8` (phonetic)
and `7cd2b70` (OSA). Phase 5A changes are uncommitted in the local working
tree. No fetch, commit or push occurred.

## 2. Production architecture

```text
ContactRecord[] → immutable ContactSearchIndex
                          ↓
Query → NameNormalizer → ExactPartialMatcher → coverage ID set
                          ↓                        ↓
                          ├─ OSAMatcher → OSAAmbiguityAssessment
                          ├─ PhoneticMatcher
                          └─ TransliterationMatcher
                          ↓
    stable-ID union with original evidence and raw stage order
                          ↓
                       SearchRanker
                          ↓
          primary results + additional possible matches
```

| Source | Responsibility |
|---|---|
| [SearchEngine.swift](../../Sources/SmartContactsCore/SearchEngine.swift) | Query normalization once, direct coverage, existing stage calls, OSA assessment and stable-ID evidence merge. |
| [UnifiedSearchResult.swift](../../Sources/SmartContactsCore/UnifiedSearchResult.swift) | Immutable public candidate, rank reason, evidence and presentation models. Evidence components retain original records, classifications, matched tokens, edit distance, similarity, phonetic key and transliteration adjustments. |
| [SearchRanker.swift](../../Sources/SmartContactsCore/SearchRanker.swift) | Lexicographic rules, deterministic tie-breaks, original record selection and primary grouping. |
| [ExactPartialMatcher.swift](../../Sources/SmartContactsCore/ExactPartialMatcher.swift) | Internal normalized-query entry point. Existing public API preserved. |
| [FuzzyCandidateSearch.swift](../../Sources/SmartContactsCore/FuzzyCandidateSearch.swift) | Optional known covered IDs to reuse direct-stage exclusion; standalone Levenshtein and OSA calculations unchanged. |
| [OSAMatcher.swift](../../Sources/SmartContactsCore/OSAMatcher.swift) | Internal normalized-query entry point and supplied coverage IDs. |
| [PhoneticMatcher.swift](../../Sources/SmartContactsCore/PhoneticMatcher.swift) | Shared normalized-query and coverage input, existing encoder and standalone ordering preserved. |
| [TransliterationMatcher.swift](../../Sources/SmartContactsCore/TransliterationMatcher.swift) | Shared normalized-query and coverage input, existing contiguous cross-script matching preserved. |

The snapshot, normalized name representation and all actual matching
algorithms are reused. Approximate stages preserve direct coverage
exclusion by identifier, including repeated records. Thus a directly
covered identity retains its direct evidence. OSA, phonetic and
transliteration can coexist for uncovered IDs. The best evidence per
stage is preserved, including its source display record; distinct IDs
with identical names remain distinct. Ranking chooses the display record
associated with the winning evidence.

OSA includes Levenshtein's operations and adjacent transpositions, with
the same eligibility and budget. Across all nine final evaluation
fixtures the evaluator verified that every Levenshtein ID is in raw OSA
and that each standalone result and ordered union agrees with unified
retrieval. Running both edit algorithms would duplicate work and
correlated evidence; OSA is the unified fuzzy distance, and Levenshtein
continues to be callable separately.

## 3. Public search API

```swift
let index = ContactSearchIndex(contacts: [
    ContactRecord(id: "a", displayName: "राहुल"),
    ContactRecord(id: "b", displayName: "Rahula"),
    ContactRecord(id: "c", displayName: "Rahil")
])
let response = SearchEngine.search("Rahul", in: index)
let primary = response.primary       // Rahul in Devanagari
let additional = response.additional // Prefix and approximate alternatives
let all = response.combined
let candidates = SearchEngine.retrieve("Rahul", in: index)
let reranked = SearchRanker.rank(candidates)
```

`UnifiedSearchEvidence` contains optional `exactPartial`, `osa`,
`phonetic` and `transliteration` fields; `osa.match` exposes the
distance and normalized similarity and `osa.preference` exposes its
assessment. `reason` identifies the winning category. All core types
remain Swift values and Sendable where applicable. A new immutable index
reflects additions, renames and removals. No contact store is read.

## 4. Ranking and ambiguity policy

Rules are lexicographic, in the following order.

1. Exact full name.
2. Exact token.
3. Full-name transliteration equivalence.
4. Contiguous cross-script token window.
5. Prefix (full-name prefix first).
6. Substring.
7. Phonetic and OSA agreement on the same matched token.
8. Phonetic equivalence.
9. Preferred OSA.
10. Additional OSA.

For cross-script evidence, prefer fewer key adjustments after coverage.
For phonetic and OSA evidence, prefer whole single-token display-name
coverage; within an OSA-bearing tier prefer smaller absolute edit
distance, then smaller absolute difference in token/query length,
then higher normalized similarity, then preferred OSA classification.
Finally use normalized name, stable ID, and original display bytes.
These signals give explicit exact-match guarantees, permit cross-script
equivalence above weak partial matches, and avoid arbitrary additive
weights. Similarity is a mathematical distance measure.

The primary group consists of the strongest equal-signal candidates if
eligible. Exact full/token matches are eligible; prefix and substring
need at least three and four normalized Characters respectively.
For cross-script, phonetic, corroborated, and preferred OSA candidates,
the strongest signal group must share one matched spelling. Additional
OSA alone abstains. Different IDs that share the same spelling are
retained. If the primary group abstains, the whole union is additional.
No candidate is permanently filtered out by ranking.

[ResearchPlan.md](ResearchPlan.md) records label creation, the initial
ranking, development-only revision and freeze. The initial development D
had 74% Top-1 but 0/6 transpositions at rank one; a test-first
distance/length tie-break correction recovered 3/6 transpositions at
the cost of typing Top-1 (4/7 to 1/7), kept aggregate Top-1 74% and
improved MRR from 0.8500 to 0.8533. The initial primary FP count was 33
and the frozen policy's is 34. These trade-offs were documented before
the fresh held-out run. Fixture hashes and the frozen SearchRanker hash
were subsequently verified. No held-out tuning took place.

## 5. Quality methodology and overall results

Each fresh partition contains 400 contacts, 104 queries, 50 answerable
queries, 52 relevant query/contact pairs and 54 absent-person/control
queries. The fixed generator provides 250 unrelated background combinations
per partition. Intended targets and negatives were labeled before ranking.
Two independently seeded partitions have disjoint literal contact/query
tokens and the held-out contact tokens avoid all prior fixture tokens.
Literal separation cannot establish every linguistic family boundary.
Metrics use identity relevance rather than string similarity. All unlabeled
IDs are negative for that intended lookup. See [evaluation README](README.md)
for exact commands and metric denominators.

A = exact/partial; B = raw Phase 4A ordered stage union; C = stable simple
category order (direct full/token/prefix/substring, transliteration, OSA,
phonetic); D = frozen ranked union; primary = only D's primary results.
B/C/D have identical candidate counts, FP and FN by design. Q = query
count, TP/FP/FN = relevant returned, irrelevant returned and relevant
missed pairs. MRR is mean reciprocal rank (0–1), other rates are
percentages. P@5 uses five slots, R@5 and MRR include answerable queries
only. Undefined metrics are shown as —.

### Development

| Policy | Q | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | MRR | No-match rejection | Avg candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 104 | 18 | 34 | 34 | 34.62% | 34.62% | 28.00% | 3.46% | 34.00% | 0.310 | 100.00% | 0.500 |
| B | 104 | 51 | 111 | 1 | 31.48% | 98.08% | 60.00% | 9.81% | 98.00% | 0.771 | 59.26% | 1.558 |
| C | 104 | 51 | 111 | 1 | 31.48% | 98.08% | 60.00% | 9.81% | 98.00% | 0.774 | 59.26% | 1.558 |
| D | 104 | 51 | 111 | 1 | 31.48% | 98.08% | 74.00% | 9.81% | 98.00% | 0.853 | 59.26% | 1.558 |
| primary | 104 | 34 | 34 | 18 | 50.00% | 65.38% | 62.00% | 6.54% | 64.00% | 0.630 | 72.22% | 0.654 |

### Fresh held-out

| Policy | Q | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | MRR | No-match rejection | Avg candidates |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| A | 104 | 18 | 41 | 34 | 30.51% | 34.62% | 26.00% | 3.46% | 34.00% | 0.293 | 100.00% | 0.567 |
| B | 104 | 51 | 122 | 1 | 29.48% | 98.08% | 60.00% | 9.81% | 98.00% | 0.767 | 62.96% | 1.663 |
| C | 104 | 51 | 122 | 1 | 29.48% | 98.08% | 60.00% | 9.81% | 98.00% | 0.770 | 62.96% | 1.663 |
| D | 104 | 51 | 122 | 1 | 29.48% | 98.08% | 64.00% | 9.81% | 98.00% | 0.790 | 62.96% | 1.663 |
| primary | 104 | 34 | 39 | 18 | 46.58% | 65.38% | 60.00% | 6.54% | 64.00% | 0.617 | 75.93% | 0.702 |

Primary-only precision, recall and rejection should be read alongside
the combined metrics. Development primary misses 18 relevant pairs,
17 of which remain additional; held-out primary likewise misses 18,
with 17 additional and one retrieval miss. Eight answerable queries in
each split have an empty primary group. Held-out D improves no-match
rejection only through presentation (62.96% combined to 75.93% primary).
Thirteen of 54 absent-person probes still produce primary candidates.
Combined D gains two additional correct first results on held-out;
the independent sample is too small for a strong statistical conclusion.

## 6. Per-category quality

Each category table includes every policy, with the same metric definitions. The no-match rows contain all absent-person/control probes.

### Development

| Category | Policy | Q | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | MRR | No-match rejection | Avg candidates |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| ambiguous | A | 5 | 2 | 1 | 5 | 66.67% | 28.57% | 20.00% | 8.00% | 20.00% | 0.200 | — | 0.600 |
| ambiguous | B | 5 | 7 | 7 | 0 | 50.00% | 100.00% | 100.00% | 28.00% | 100.00% | 1.000 | — | 2.800 |
| ambiguous | C | 5 | 7 | 7 | 0 | 50.00% | 100.00% | 100.00% | 28.00% | 100.00% | 1.000 | — | 2.800 |
| ambiguous | D | 5 | 7 | 7 | 0 | 50.00% | 100.00% | 100.00% | 28.00% | 100.00% | 1.000 | — | 2.800 |
| ambiguous | primary | 5 | 4 | 0 | 3 | 100.00% | 57.14% | 40.00% | 16.00% | 40.00% | 0.400 | — | 0.800 |
| crossScript | A | 8 | 0 | 11 | 8 | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 1.375 |
| crossScript | B | 8 | 7 | 12 | 1 | 36.84% | 87.50% | 25.00% | 17.50% | 87.50% | 0.483 | — | 2.375 |
| crossScript | C | 8 | 7 | 12 | 1 | 36.84% | 87.50% | 25.00% | 17.50% | 87.50% | 0.504 | — | 2.375 |
| crossScript | D | 8 | 7 | 12 | 1 | 36.84% | 87.50% | 87.50% | 17.50% | 87.50% | 0.875 | — | 2.375 |
| crossScript | primary | 8 | 7 | 1 | 1 | 87.50% | 87.50% | 87.50% | 17.50% | 87.50% | 0.875 | — | 1.000 |
| exactFull | A | 4 | 4 | 3 | 0 | 57.14% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.750 |
| exactFull | B | 4 | 4 | 3 | 0 | 57.14% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.750 |
| exactFull | C | 4 | 4 | 3 | 0 | 57.14% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.750 |
| exactFull | D | 4 | 4 | 3 | 0 | 57.14% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.750 |
| exactFull | primary | 4 | 4 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| exactToken | A | 4 | 4 | 7 | 0 | 36.36% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 2.750 |
| exactToken | B | 4 | 4 | 11 | 0 | 26.67% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 3.750 |
| exactToken | C | 4 | 4 | 11 | 0 | 26.67% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 3.750 |
| exactToken | D | 4 | 4 | 11 | 0 | 26.67% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 3.750 |
| exactToken | primary | 4 | 4 | 2 | 0 | 66.67% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.500 |
| mixedScript | A | 2 | 0 | 0 | 2 | — | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.000 |
| mixedScript | B | 2 | 2 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| mixedScript | C | 2 | 2 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| mixedScript | D | 2 | 2 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| mixedScript | primary | 2 | 2 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| noMatch | A | 54 | 0 | 0 | 0 | — | — | — | 0.00% | — | — | 100.00% | 0.000 |
| noMatch | B | 54 | 0 | 38 | 0 | 0.00% | — | — | 0.00% | — | — | 59.26% | 0.704 |
| noMatch | C | 54 | 0 | 38 | 0 | 0.00% | — | — | 0.00% | — | — | 59.26% | 0.704 |
| noMatch | D | 54 | 0 | 38 | 0 | 0.00% | — | — | 0.00% | — | — | 59.26% | 0.704 |
| noMatch | primary | 54 | 0 | 18 | 0 | 0.00% | — | — | 0.00% | — | — | 72.22% | 0.333 |
| phonetic | A | 6 | 0 | 0 | 6 | — | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.000 |
| phonetic | B | 6 | 6 | 5 | 0 | 54.55% | 100.00% | 33.33% | 20.00% | 100.00% | 0.667 | — | 1.833 |
| phonetic | C | 6 | 6 | 5 | 0 | 54.55% | 100.00% | 33.33% | 20.00% | 100.00% | 0.667 | — | 1.833 |
| phonetic | D | 6 | 6 | 5 | 0 | 54.55% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.833 |
| phonetic | primary | 6 | 6 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| prefix | A | 4 | 4 | 4 | 0 | 50.00% | 100.00% | 75.00% | 20.00% | 100.00% | 0.875 | — | 2.000 |
| prefix | B | 4 | 4 | 5 | 0 | 44.44% | 100.00% | 75.00% | 20.00% | 100.00% | 0.875 | — | 2.250 |
| prefix | C | 4 | 4 | 5 | 0 | 44.44% | 100.00% | 75.00% | 20.00% | 100.00% | 0.875 | — | 2.250 |
| prefix | D | 4 | 4 | 5 | 0 | 44.44% | 100.00% | 75.00% | 20.00% | 100.00% | 0.875 | — | 2.250 |
| prefix | primary | 4 | 4 | 4 | 0 | 50.00% | 100.00% | 75.00% | 20.00% | 100.00% | 0.875 | — | 2.000 |
| substring | A | 4 | 4 | 2 | 0 | 66.67% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 1.500 |
| substring | B | 4 | 4 | 8 | 0 | 33.33% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 3.000 |
| substring | C | 4 | 4 | 8 | 0 | 33.33% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 3.000 |
| substring | D | 4 | 4 | 8 | 0 | 33.33% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 3.000 |
| substring | primary | 4 | 2 | 2 | 2 | 50.00% | 50.00% | 50.00% | 10.00% | 50.00% | 0.500 | — | 1.000 |
| transposition | A | 6 | 0 | 3 | 6 | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.500 |
| transposition | B | 6 | 6 | 8 | 0 | 42.86% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 2.333 |
| transposition | C | 6 | 6 | 8 | 0 | 42.86% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 2.333 |
| transposition | D | 6 | 6 | 8 | 0 | 42.86% | 100.00% | 50.00% | 20.00% | 100.00% | 0.722 | — | 2.333 |
| transposition | primary | 6 | 0 | 3 | 6 | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.500 |
| typing | A | 7 | 0 | 3 | 7 | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.429 |
| typing | B | 7 | 7 | 14 | 0 | 33.33% | 100.00% | 42.86% | 20.00% | 100.00% | 0.667 | — | 3.000 |
| typing | C | 7 | 7 | 14 | 0 | 33.33% | 100.00% | 42.86% | 20.00% | 100.00% | 0.667 | — | 3.000 |
| typing | D | 7 | 7 | 14 | 0 | 33.33% | 100.00% | 14.29% | 20.00% | 100.00% | 0.548 | — | 3.000 |
| typing | primary | 7 | 1 | 4 | 6 | 20.00% | 14.29% | 14.29% | 2.86% | 14.29% | 0.143 | — | 0.714 |

### Held-Out

| Category | Policy | Q | TP | FP | FN | Precision | Recall | Top-1 | P@5 | R@5 | MRR | No-match rejection | Avg candidates |
|---|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| ambiguous | A | 5 | 2 | 1 | 5 | 66.67% | 28.57% | 20.00% | 8.00% | 20.00% | 0.200 | — | 0.600 |
| ambiguous | B | 5 | 7 | 7 | 0 | 50.00% | 100.00% | 100.00% | 28.00% | 100.00% | 1.000 | — | 2.800 |
| ambiguous | C | 5 | 7 | 7 | 0 | 50.00% | 100.00% | 100.00% | 28.00% | 100.00% | 1.000 | — | 2.800 |
| ambiguous | D | 5 | 7 | 7 | 0 | 50.00% | 100.00% | 80.00% | 28.00% | 100.00% | 0.867 | — | 2.800 |
| ambiguous | primary | 5 | 4 | 0 | 3 | 100.00% | 57.14% | 40.00% | 16.00% | 40.00% | 0.400 | — | 0.800 |
| crossScript | A | 8 | 0 | 8 | 8 | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 1.000 |
| crossScript | B | 8 | 7 | 10 | 1 | 41.18% | 87.50% | 25.00% | 17.50% | 87.50% | 0.479 | — | 2.125 |
| crossScript | C | 8 | 7 | 10 | 1 | 41.18% | 87.50% | 25.00% | 17.50% | 87.50% | 0.500 | — | 2.125 |
| crossScript | D | 8 | 7 | 10 | 1 | 41.18% | 87.50% | 75.00% | 17.50% | 87.50% | 0.812 | — | 2.125 |
| crossScript | primary | 8 | 6 | 2 | 2 | 75.00% | 75.00% | 75.00% | 15.00% | 75.00% | 0.750 | — | 1.000 |
| exactFull | A | 4 | 4 | 4 | 0 | 50.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 2.000 |
| exactFull | B | 4 | 4 | 4 | 0 | 50.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 2.000 |
| exactFull | C | 4 | 4 | 4 | 0 | 50.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 2.000 |
| exactFull | D | 4 | 4 | 4 | 0 | 50.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 2.000 |
| exactFull | primary | 4 | 4 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| exactToken | A | 4 | 4 | 15 | 0 | 21.05% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 4.750 |
| exactToken | B | 4 | 4 | 18 | 0 | 18.18% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 5.500 |
| exactToken | C | 4 | 4 | 18 | 0 | 18.18% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 5.500 |
| exactToken | D | 4 | 4 | 18 | 0 | 18.18% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 5.500 |
| exactToken | primary | 4 | 4 | 9 | 0 | 30.77% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 3.250 |
| mixedScript | A | 2 | 0 | 0 | 2 | — | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.000 |
| mixedScript | B | 2 | 2 | 1 | 0 | 66.67% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 1.500 |
| mixedScript | C | 2 | 2 | 1 | 0 | 66.67% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 1.500 |
| mixedScript | D | 2 | 2 | 1 | 0 | 66.67% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 1.500 |
| mixedScript | primary | 2 | 1 | 1 | 1 | 50.00% | 50.00% | 50.00% | 10.00% | 50.00% | 0.500 | — | 1.000 |
| noMatch | A | 54 | 0 | 0 | 0 | — | — | — | 0.00% | — | — | 100.00% | 0.000 |
| noMatch | B | 54 | 0 | 45 | 0 | 0.00% | — | — | 0.00% | — | — | 62.96% | 0.833 |
| noMatch | C | 54 | 0 | 45 | 0 | 0.00% | — | — | 0.00% | — | — | 62.96% | 0.833 |
| noMatch | D | 54 | 0 | 45 | 0 | 0.00% | — | — | 0.00% | — | — | 62.96% | 0.833 |
| noMatch | primary | 54 | 0 | 14 | 0 | 0.00% | — | — | 0.00% | — | — | 75.93% | 0.259 |
| phonetic | A | 6 | 0 | 0 | 6 | — | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.000 |
| phonetic | B | 6 | 6 | 6 | 0 | 50.00% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 2.000 |
| phonetic | C | 6 | 6 | 6 | 0 | 50.00% | 100.00% | 50.00% | 20.00% | 100.00% | 0.750 | — | 2.000 |
| phonetic | D | 6 | 6 | 6 | 0 | 50.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 2.000 |
| phonetic | primary | 6 | 6 | 0 | 0 | 100.00% | 100.00% | 100.00% | 20.00% | 100.00% | 1.000 | — | 1.000 |
| prefix | A | 4 | 4 | 5 | 0 | 44.44% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 2.250 |
| prefix | B | 4 | 4 | 6 | 0 | 40.00% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 2.500 |
| prefix | C | 4 | 4 | 6 | 0 | 40.00% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 2.500 |
| prefix | D | 4 | 4 | 6 | 0 | 40.00% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 2.500 |
| prefix | primary | 4 | 4 | 5 | 0 | 44.44% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 2.250 |
| substring | A | 4 | 4 | 3 | 0 | 57.14% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 1.750 |
| substring | B | 4 | 4 | 8 | 0 | 33.33% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 3.000 |
| substring | C | 4 | 4 | 8 | 0 | 33.33% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 3.000 |
| substring | D | 4 | 4 | 8 | 0 | 33.33% | 100.00% | 50.00% | 20.00% | 100.00% | 0.708 | — | 3.000 |
| substring | primary | 4 | 2 | 3 | 2 | 40.00% | 50.00% | 50.00% | 10.00% | 50.00% | 0.500 | — | 1.250 |
| transposition | A | 6 | 0 | 4 | 6 | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.667 |
| transposition | B | 6 | 6 | 6 | 0 | 50.00% | 100.00% | 33.33% | 20.00% | 100.00% | 0.667 | — | 2.000 |
| transposition | C | 6 | 6 | 6 | 0 | 50.00% | 100.00% | 33.33% | 20.00% | 100.00% | 0.667 | — | 2.000 |
| transposition | D | 6 | 6 | 6 | 0 | 50.00% | 100.00% | 33.33% | 20.00% | 100.00% | 0.667 | — | 2.000 |
| transposition | primary | 6 | 2 | 4 | 4 | 33.33% | 33.33% | 33.33% | 6.67% | 33.33% | 0.333 | — | 1.000 |
| typing | A | 7 | 0 | 1 | 7 | 0.00% | 0.00% | 0.00% | 0.00% | 0.00% | 0.000 | — | 0.143 |
| typing | B | 7 | 7 | 11 | 0 | 38.89% | 100.00% | 71.43% | 20.00% | 100.00% | 0.833 | — | 2.571 |
| typing | C | 7 | 7 | 11 | 0 | 38.89% | 100.00% | 71.43% | 20.00% | 100.00% | 0.833 | — | 2.571 |
| typing | D | 7 | 7 | 11 | 0 | 38.89% | 100.00% | 14.29% | 20.00% | 100.00% | 0.500 | — | 2.571 |
| typing | primary | 7 | 1 | 1 | 6 | 50.00% | 14.29% | 14.29% | 2.86% | 14.29% | 0.143 | — | 0.286 |

## 7. Error analysis

The synthetic fixture deliberately contains close but different people.

- Held-out typing Top-1 falls from 5/7 to 1/7. Viditx and Maulikx
  rank same-length substitutions ahead of the intended deletion variant;
  Brjesh is led by a distractor prefix. The length tie-break addresses
  one type of transposition ambiguity while penalizing deletion targets.
  Same-length evidence alone cannot determine the desired identity.
- Cross-script held-out Top-1 improves 2/8 to 6/8. Exact cross-script
  equivalence can outrank partial Latin distractors. For अवनीश, two
  cross-script token windows collide and the earlier lexical spelling
  wins. मयूर Bansode has two full cross-script alignments; the target is
  second. Strong alignment does not establish identity.
- Phonetic held-out Top-1 improves 3/6 to 6/6. On development it improves
  2/6 to 6/6. The narrow key helps where the competing small edit distance
  has no corresponding key match.
- Transposition Top-1 remains 2/6 held-out and 3/6 development versus B.
  A prefix distractor can still outrank the intended transposition.
  Ambiguous held-out Top-1 declines from 5/5 to 4/5. Distinct contacts
  with the same name are still returned.
- Substring and prefix queries can match multiple people; on held-out
  each category gives only 2/4 correct first matches. A short spelling
  cannot always distinguish identities. Direct coverage also suppresses
  approximate evidence for the same ID by historical design.
- The one combined false negative in development is Shaarda → शारदा
  (development-c120); the one held-out miss is Udayan Naidu →
  उदयन नायडू (held-out-c108). The standalone transliteration stage
  fails to produce those identities under its finite key rules and
  no other stage retrieves them. These are retrieval misses that ranking
  cannot repair. Review supported Romanization and nukta/vowel aliases
  in a future independently labeled experiment.
- Development has 111 combined FP pairs and held-out 122; 102 and 103
  respectively are explicitly designated hard negatives. Counts by
  winning reason are below. FP counts are identity-label outcomes,
  even when the evidence is technically correct (e.g. a shared token).

| Reason | Dev combined FP | Dev primary FP | Held-out combined FP | Held-out primary FP |
|---|---:|---:|---:|---:|
| exactToken | 2 | 2 | 9 | 9 |
| osaAdditional | 36 | 0 | 39 | 0 |
| osaPreferred | 38 | 19 | 38 | 14 |
| phonetic | 2 | 0 | 2 | 0 |
| phoneticAndOSA | 1 | 0 | 0 | 0 |
| substring | 3 | 0 | 2 | 0 |
| tokenPrefix | 29 | 13 | 30 | 14 |
| transliterationFullName | 0 | 0 | 1 | 1 |
| transliterationTokenWindow | 0 | 0 | 1 | 1 |

## 8. Historical regression results

The existing standalone evaluator's seven JSON reports (legacy, fuzzy
development/held-out, phonetic development/held-out, transliteration
development/held-out) reproduced byte-for-byte against the Phase 2C,
3A and 4A local artifacts. All 153 historical tests remained unchanged
and passed. The table below uses the existing eligible-query labels
for unified retrospective comparison. Historical fuzzy and phonetic
fixtures use stage-specific labels: exact/direct or other-stage results
can be labeled negative. Do not interpret these as fresh end-to-end
validation or compare their precision directly with fresh mixed fixtures.
Transliteration fixtures already include full lookup intent.

| Fixture | Contacts | Eligible queries | A top-1 | B top-1 | C top-1 | D top-1 | D precision | D recall | D MRR | Primary precision | Primary recall | OSA extra pairs (all queries) |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| fuzzy-legacy | 74 | 64 | 0.00% | 77.08% | 77.08% | 70.83% | 41.32% | 96.15% | 0.818 | 67.35% | 63.46% | 4 |
| fuzzy-development | 307 | 166 | 0.00% | 95.38% | 95.38% | 96.92% | 62.69% | 97.60% | 0.981 | 83.24% | 89.22% | 19 |
| fuzzy-held-out | 311 | 177 | 0.00% | 97.12% | 97.12% | 94.24% | 62.17% | 98.22% | 0.968 | 79.89% | 89.35% | 22 |
| phonetic-development | 199 | 76 | 0.00% | 58.82% | 58.82% | 79.41% | 33.33% | 92.11% | 0.842 | 46.88% | 78.95% | 1 |
| phonetic-held-out | 190 | 66 | 0.00% | 60.71% | 60.71% | 89.29% | 25.21% | 90.91% | 0.911 | 43.08% | 84.85% | 0 |
| transliteration-development | 180 | 114 | 37.10% | 41.94% | 46.77% | 46.77% | 42.59% | 94.85% | 0.683 | 34.91% | 38.14% | 4 |
| transliteration-held-out | 180 | 114 | 37.10% | 43.55% | 54.84% | 54.84% | 47.72% | 96.91% | 0.738 | 43.16% | 42.27% | 1 |

Phase 4A transliteration held-out eligible B reproduces 94/97 relevant
pairs, precision 47.72%, recall 96.91% and Top-1 27/62 (43.55%).
C and D both reach 34/62 (54.84%) with unchanged recall. The machine-readable
summary includes overall, eligible, per-category, primary, all candidate
and no-match statistics for every regression suite. The original
per-query JSON reports are generated by the documented commands.

### Original Dharmendra/Dharmender (legacy q09)

The query is Dharmendra with intended identity Dharmender Sethi. These
are synthetic contacts and the other three are explicitly labeled
negatives. Here is the frozen D ordering.

| Rank | Display name | Reason | OSA distance | OSA similarity | OSA classification | Group |
|---:|---|---|---:|---:|---|---|
| 1 | Dharmendra Das | exactToken | — | — | — | Primary |
| 2 | Dharmendri Gill | osaPreferred | 1 | 0.900 | preferred | Additional |
| 3 | Dharamendra Basu | osaPreferred | 1 | 0.909 | preferred | Additional |
| 4 | Dharmender Sethi | osaPreferred | 2 | 0.800 | preferred | Additional |

A returns Dharmendra Das only. B/C order Dharmendra Das, Dharamendra Basu,
Dharmendri Gill, Dharmender Sethi. D switches the two one-edit alternatives
under the length rule, but the intended identity remains fourth. The
query has an exact token belonging to a different contact, so the exact
priority invariant gives that result first. When Dharmender is the sole
candidate it is primary (covered by the new test). No name-specific
ranking exception is implemented.

## 9. Build, testing and environment

- Apple M4, 16 GiB unified memory, macOS 26.2 (25C56), Swift 6.3.3,
  Apple Command Line Tools at /Library/Developer/CommandLineTools.
- Manifest Swift tools 6.0, provisional minimum iOS 18/macOS 14.
  Full Xcode, iOS SDK/simulator and XCTest remain unavailable.
  `xcrun --sdk iphoneos --show-sdk-path` fails to locate the SDK.
- Existing README local cache/Frameworks/rpath commands reused.
  `--disable-xctest --enable-swift-testing` selects the existing Swift
  Testing suite on this CLT setup, which lacks XCTest. All tests are
  Swift Testing, and no test case was disabled.
- Debug build and release build successful. Debug 175/175 and release
  175/175, zero failed, 13 suites each; no warnings/errors in final
  build/test logs or release evaluator build. Baseline debug/release
  153/153, unchanged. 22 new tests cover the requested scenarios.
- Test-first run initially failed to compile because unified API was
  absent. The later length tie-break test explicitly failed the initial
  implementation before correction. Both histories are retained in
  local build logs.
- No dependency install, contact access, system modifications, UI,
  remote writes, commit or push.

## 10. Release performance and memory

Each separate process runs 12 fixed mixed queries across a common
synthetic snapshot. Two warmup rounds and five measured rounds produce
60 timings per mode. Synthetic population uses a fixture prefix and
seeded combinations to grow larger sizes. Stage costs are standalone
calls (including their own normalization/coverage); unified shares
those operations. Timing includes creation of returned result values
and a scoped autorelease pool. Rank-only input lists are prepared
outside its timed loop. All timings in milliseconds.

| Contacts | Mode | Snapshot prep | Rank input prep | Median | P95 | Avg candidates | Max candidates | Peak RSS MiB | Peak increase MiB |
|---:|---|---:|---:|---:|---:|---:|---:|---:|---:|
| 100 | unified | 1.417 | 0.000 | 2.160 | 2.818 | 1.58 | 3 | 8.41 | 1.56 |
| 100 | retrieve | 1.178 | 0.000 | 2.136 | 2.343 | 1.58 | 3 | 8.38 | 1.53 |
| 100 | rank | 1.202 | 25.135 | 0.014 | 0.022 | 1.58 | 3 | 8.31 | 1.47 |
| 100 | exact | 1.183 | 0.000 | 0.109 | 0.166 | 0.67 | 2 | 7.77 | 0.92 |
| 100 | osa | 1.340 | 0.000 | 0.603 | 0.827 | 0.75 | 3 | 8.22 | 1.38 |
| 100 | phonetic | 1.313 | 0.000 | 1.011 | 1.987 | 0.25 | 1 | 8.22 | 1.38 |
| 100 | transliteration | 1.366 | 0.000 | 1.142 | 2.465 | 0.00 | 0 | 8.16 | 1.31 |
| 100 | preparedUnified | 7.956 | 0.000 | 2.385 | 4.919 | 1.58 | 3 | 8.50 | 1.62 |
| 1,000 | unified | 8.783 | 0.000 | 22.922 | 27.830 | 10.75 | 31 | 9.11 | 2.22 |
| 1,000 | retrieve | 4.664 | 0.000 | 23.424 | 27.481 | 10.75 | 31 | 8.94 | 2.05 |
| 1,000 | rank | 5.165 | 252.142 | 0.097 | 0.265 | 10.75 | 31 | 9.11 | 2.20 |
| 1,000 | exact | 4.982 | 0.000 | 1.261 | 1.982 | 3.75 | 20 | 8.23 | 1.34 |
| 1,000 | osa | 5.208 | 0.000 | 5.777 | 11.302 | 4.42 | 15 | 8.72 | 1.83 |
| 1,000 | phonetic | 4.904 | 0.000 | 10.457 | 12.355 | 1.58 | 9 | 8.58 | 1.69 |
| 1,000 | transliteration | 5.251 | 0.000 | 10.700 | 11.998 | 1.33 | 11 | 8.59 | 1.69 |
| 1,000 | preparedUnified | 14.258 | 0.000 | 19.176 | 20.834 | 10.75 | 31 | 9.61 | 2.72 |
| 10,000 | unified | 41.539 | 0.000 | 226.877 | 257.536 | 142.17 | 513 | 14.20 | 7.05 |
| 10,000 | retrieve | 45.525 | 0.000 | 220.783 | 253.725 | 142.17 | 513 | 13.59 | 6.44 |
| 10,000 | rank | 40.138 | 2375.167 | 1.114 | 4.015 | 142.17 | 513 | 14.52 | 7.36 |
| 10,000 | exact | 43.223 | 0.000 | 12.386 | 20.430 | 44.83 | 241 | 12.23 | 5.08 |
| 10,000 | osa | 39.653 | 0.000 | 49.288 | 78.308 | 61.50 | 182 | 12.73 | 5.58 |
| 10,000 | phonetic | 40.758 | 0.000 | 94.574 | 109.140 | 11.67 | 62 | 12.41 | 5.25 |
| 10,000 | transliteration | 41.171 | 0.000 | 98.907 | 110.741 | 27.25 | 272 | 12.58 | 5.42 |
| 10,000 | preparedUnified | 121.591 | 0.000 | 185.089 | 205.844 | 142.17 | 513 | 16.44 | 9.28 |

Repeated-query latency (median of each measured round, after warmups).
No query-result cache was introduced.

| Contacts | Mode | Round 1 | Round 2 | Round 3 | Round 4 | Round 5 |
|---:|---|---:|---:|---:|---:|---:|
| 100 | unified | 2.773 | 2.158 | 2.159 | 2.114 | 2.123 |
| 100 | preparedUnified | 2.905 | 2.354 | 2.258 | 2.267 | 2.546 |
| 1,000 | unified | 25.217 | 23.269 | 21.413 | 25.048 | 22.408 |
| 1,000 | preparedUnified | 19.349 | 19.304 | 20.446 | 18.988 | 18.933 |
| 10,000 | unified | 225.818 | 228.900 | 227.249 | 220.684 | 227.913 |
| 10,000 | preparedUnified | 185.089 | 184.776 | 186.191 | 184.351 | 184.272 |

At 10,000 contacts, plain unified median/p95 are 226.88/257.54 ms.
Rank-only costs 1.11/4.01 ms, with 142.17 mean and 513 maximum candidates.
Phonetic and transliteration stages each approach 100 ms standalone
median. Repeated plain queries remain near 221–229 ms after warmups;
there is no evidence of a large repeated-query speedup. The existing
optional prepared fuzzy tokens yield 185.09/205.84 ms, at 121.59 ms
snapshot preparation versus 41.54 ms and 16.44 versus 14.20 MiB process
peak RSS. Candidate counts agree with the plain index. Prepared
tokens are still opt-in. At 100 contacts their prep cost outweighs
the measured benefit. Process peak RSS is a high-water mark including
runtime, fixture data and allocations; it is not retained index heap
size. Separate processes and timer noise prevent exact subtraction of
stage medians or interpretation as a device memory budget.

## 11. Limitations and recommended immediate task

The ranking foundation is implemented and verified on macOS; internal
evidence APIs and primary/additional contracts are ready for review.
The remaining relevance issues are significant for interactive lookup.
No calibrated confidence is supplied. Direct search handles scripts
that approximate stages cannot. Approximate fuzzy/phonetic search
remains predominantly eligible single Latin tokens. Cross-script key
rules are finite and best-per-ID/token selection loses alternate
alignments. Names cannot uniquely identify people. The synthetic
dataset is narrowly constructed and does not establish population-level
accuracy, real address-book prevalence, device latency or privacy of
future integrations.

Before a SwiftUI or Contacts integration, approve a focused Phase 5B
relevance experiment. Preserve the exact full/token invariants and
complete recall; compare a distinct edit-operation classification
(insertion/deletion, substitution, transposition) and partial-versus-
approximate ordering on a new labeled development set and a new independent
holdout. Include natural typing errors and ambiguous/no-match probes.
Assess primary precision/recall jointly. Decide with the product owner
what trade-off in primary abstention and typing accuracy is acceptable.

A later device performance pass should measure release builds on iPhone
with local synthetic data and Instruments. Evaluate immutable
precomputed phonetic/transliteration token keys and equivalence buckets
on representative 10,000-contact workloads, measuring snapshot rebuild
and memory before deciding on a cache. Keep interactive query execution
responsive in the future UI; cancellation/debouncing can be designed
when the UI exists. Avoid concurrency or new caches absent measurement.
Full Xcode, iOS SDK, simulator/device verification, the Contacts
adapter, SwiftUI, accessibility, and launch readiness remain pending.

Engineering approval is required for accepting the Phase 5A ranking
policy with its typing regression and primary trade-off, committing
the reviewed changes, and commencing Phase 5B. No implementation
beyond Phase 5A has been undertaken.

See [the evaluation instructions](README.md), [the research freeze](ResearchPlan.md),
and [the complete numeric summary](Phase5AMetrics.json).

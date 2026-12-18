# Phase 5A unified ranking protocol

## Frozen data and baseline definition

The synthetic lookup intention, target IDs, explicit distinct hard negatives
and absent-person probes were written before implementing ranking. Each
partition has 400 synthetic contact records and 104 queries. Fifty queries
have designated intended identities and 54 (including three gated controls)
have none. The partitions cover exact full name, exact token, prefix,
substring, typing, transposition, phonetic, cross-script, mixed-script,
ambiguous and no-match cases. Explicit duplicates have distinct IDs, and
target reuse for full-name and token lookup retains the same ID. The
generator adds 250 background combinations independent of query targets.
Literal contact and query tokens are checked for split disjointness;
held-out stored tokens also avoid all prior fixture contact and query tokens.
These checks preserve declared name-family separation and do not prove
every possible linguistic family relation. Fresh held-out scores are
reserved until the proposed ranking rules are selected and frozen.

Full lookup intent is measured, including explicit same-script identities.
Every unlisted ID is negative for that query. Different plausible contacts
can be false positives, particularly for ambiguous/absent queries.
The historical fuzzy, phonetic and cross-script fixtures have previously
observed results and are regression data. Their earlier stage-specific
labels remain unchanged; direct matches may therefore be labeled negative
even when the spelling is exact. Report this limitation when scoring
historical end-to-end unions.

A is direct exact/partial search. B is the Phase 4A ordered union: direct
results, raw OSA, phonetic, transliteration with stable ID deduplication.
C uses identical unified membership and simple match-category ordering:
direct full/token/prefix/substring, transliteration, OSA, phonetic.
Use original stage order in each category. D is the proposed explicit
lexicographic ranking and primary/additional contract.

## Evidence and invariant design

An exact full-name result must precede every approximate result. Exact
tokens precede prefix and substring. Full or contiguous token-window
cross-script equivalence precedes prefix/substring (with direct full and
token matches retaining priority). Prefix precedes substring. No extra
candidate is deleted. OSA adds a unit transposition operation to the
Levenshtein edit operations under the same limits/gates and direct
coverage policy, so raw OSA should include all Levenshtein IDs.
Test this inclusion across all fixtures, then use only OSA in production
unified retrieval. Phonetic and OSA evidence can support the same
candidate, but different best tokens are not corroboration. Evidence
associated with repeated records of the same ID retains its source
records. Direct coverage follows the existing approximate-stage
exclusion by identifier; no new rejection gate restricts direct search
of unsupported scripts.

## Proposed ranking for development

Prior experiments show reliable exact classifications, substantial
cross-script recall, and higher precision for narrow phonetic keys
than broad edit-distance retrieval on its challenge. Use categorical
evidence rather than additive scores:

1. Direct exact full name.
2. Direct exact token.
3. Full-name cross-script alignment.
4. Cross-script contiguous token-window alignment.
5. Direct prefix (full-name prefix before a later token prefix).
6. Direct substring.
7. Corroborated phonetic and OSA evidence for the same matched token.
8. Phonetic equivalence.
9. OSA preferred.
10. OSA additional.

For cross matches prefer fewer transliteration adjustments; full coverage
already has its own category. For phonetic and fuzzy evidence prefer a
whole single-token display-name match within the tier, then for relevant
OSA evidence prefer higher normalized similarity, smaller distance, and
preferred ambiguity status as a remaining tie-break. Use normalized
name, ID, and original display bytes for deterministic remaining ties.
The display record follows the winning evidence source, while each
evidence record retains its source identity and name.

Primary results are the strongest evidence tier only. Direct full or
token matches can always be primary; full-name/token prefixes need at
least three normalized Characters, substrings at least four. The short
partial-query thresholds limit presentation of broad low-specificity
results while retaining all candidates. Within cross-script, phonetic,
corroborated or OSA-preferred tiers, present the strongest structural/
similarity tie group as primary only if it shares one matched token/window
spelling. Distinct IDs with the same spelling remain accessible together.
OSA additional-only and unresolved equal-quality differing spellings
produce empty primary lists, with all results additional. Do not skip a
higher-ranked ambiguous tier in order to force a lower primary.

This is an ordering and presentation heuristic, not a probability,
confidence score, or cross-stage identity decision. Compare D against B
and C on the development fixtures first. The intended acceptance
criterion is no candidate recall regression and at least a two-point
Top-1 improvement over B with no material loss versus C on development,
while checking MRR and primary false-positive/candidate trade-offs.
If D falls short, inspect development failures and explicitly document
any selection change before measuring the fresh holdout once. If no
meaningful improvement is established, report it. Do not change labels
or tune against held-out results.

The Dharmendra stress case deliberately targets Dharmender in the
legacy fixture while different exact/closer names also exist. Report
the actual ranking and keep the exact-match invariant; no name may
receive a hand-coded exception.

## Selection and freeze before fresh held-out scoring

The initial D policy met the development acceptance criterion: Top-1
74% versus 60% for B and C, identical combined recall of 51/52
(98.08%), and MRR 0.850 versus 0.771 and 0.774. However, it reduced
transposition Top-1 from 3/6 to 0/6. In the three equal-distance cases
Nmaita, Smaarth and Vritkia, the normalized similarity denominator
favored the longer distractor. A test-first correction compares absolute
edit distance, then absolute token/query length difference, then normalized
similarity within the OSA-bearing tier. All other tiers and primary
gates remain as specified. It also avoids rewarding a larger denominator
at the same edit distance.

The revised D has Top-1 74%, MRR 0.8533 and unchanged 98.08% combined
recall on development. Transposition Top-1 recovers to 3/6; typing
Top-1 falls from the initial D's 4/7 to 1/7 (B and C 3/7).
Primary TP remains 34, primary FP rises from 33 to 34. This is a
trade-off between insertion/deletion and same-length error cases;
the ranking cannot infer intended spelling from edit evidence alone.
Select the revised policy for its explicit distance-first tie-break
and marginally higher overall MRR, with the typing and primary FP
regressions recorded. The acceptance criterion is satisfied overall.
The policy is frozen here before the first fresh held-out evaluation.
No labels have been changed after development scoring.

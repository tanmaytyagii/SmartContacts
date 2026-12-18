# Phase 5B evaluation protocol

## Frozen relevance labels

The new development and held-out specifications were written before
scoring any new fixture. Both have 523 records and 116 queries:
56 intended-contact queries, 56 labeled absent identities, and four
empty, unsupported or unrelated controls. Twenty-four intended queries
are typing-error cases, and eight are adjacent-transposition cases.
The remaining categories include exact, partial, phonetic, collision,
cross-script, multiword and ambiguous lookups. Distinct IDs can have
identical labels; all unlisted IDs are negative for each identity
intention. Three hundred fifty deterministic background combinations
are added to each split. Literal name/query tokens are disjoint across
new splits. Synthetic label intentions are fixed; variant realism and
family separation are imperfect and cannot establish population accuracy.

The Phase 5A retrospective analysis uses its unchanged labels and previous
B/C and D rankings. Earlier fuzzy/phonetic fixtures use stage-specific
labels, so the end-to-end union can include correct string matches labeled
irrelevant. These are regression fixtures.

## Isolated hypotheses

All policies rank exactly the same output of SearchEngine.retrieve.
Compare the frozen Phase 5A baseline, then:

- **neutral**: remove absolute-length and normalized-similarity tie-breaks
  within the OSA tier, retaining distance, coverage and lexical ordering.
  Query-relative distance divided by query length has the same ordering
  as absolute distance for one query. This tests whether the biased
  denominator and length rule are unnecessary.
- **editStructure**: same as neutral, but for a known one-edit OSA match,
  give priority to an adjacent swap, excess trailing query Character or
  excess adjacent repeated Character in the query. These are specific
  plausible keystroke structures; generic equal-distance alternatives
  retain equal structural priority and lexical ordering. These are
  classifications of existing evidence, with no retrieval expansion.
- **promoteStructure**: allow that structural one-edit tier to precede
  partial and phonetic categories, below exact full/token and cross-script
  equivalence. Distinct spellings remain accessible. Test the risk that
  an intended partial completion or phonetic variation may be outranked.
- **conservativeStructure**: editStructure plus primary abstention when
  an equally close distinct OSA spelling competes with an OSA-only
  winner, when a direct partial winner has a plausible structured
  one-edit alternative, or when a phonetic winner has a different
  matched spelling sharing its key. Keep exact groups, cross-script
  evidence and corroborated same-token OSA/phonetic group policy.
- **precisionStructure**: promoteStructure plus the conservative
  primary contract. A promoted OSA-only primary candidate still needs
  preferred OSA status and cannot displace a direct partial alternative
  to become an unambiguous primary. An additional OSA-only candidate
  continues to abstain.

All policies protect exact full-name and exact-token priority and preserve
cross-script priority and original evidence. Coverage, cross-script
adjustments and same-token corroboration remain distinct; Levenshtein
and OSA are correlated, so no separate Levenshtein score is used.
No confidence percentages or name-specific rules are involved.

## Development selection and held-out decision

Select only on new development labels. Required: combined membership
unchanged, exact full/token Top-1 unchanged, at least three additional
correct typing first results out of 24, at least two additional correct
first results overall, no more than one lost correct first result in
any non-typing category, and primary precision at least the baseline
with primary recall no more than ten percentage points below baseline.
Prefer the highest overall Top-1, then MRR, then primary precision
among qualifying policies; simpler policy breaks any remaining tie.
Record the selection and source/fixture SHA-256 before scoring the new
held-out split. Held-out confirmation requires at least two additional
correct typing first results, at least one additional correct result
overall, exact full/token unchanged, no more than one lost non-typing
correct first result per category, unchanged combined recall and primary
precision at least baseline with primary recall within ten points.
If confirmation fails, leave Phase 5A production ranking in place.
Run historical regressions with the frozen selection and disclose any
regressions; material losses outside the intended category warrant
retaining the baseline. Do not change labels or tune on held-out results.

Before any scoring, independent edit-structure inspection corrected two
malformed held-out transposition query/target pairs (the previous text
described an insertion or two changes). The final labels are now frozen.
The experiment comparator breaks ties between different promoted
evidence reasons using their original reason order, keeping equal-signal
groups contiguous.

## Development selection and freeze

The baseline obtains 15/56 correct first results overall and 2/24 on
typing. Neutral gives 22/56 and 8/24, MRR 0.64881. EditStructure and
conservativeStructure both give 22/56 and 8/24, MRR 0.65179. The
conservative variant has the higher primary precision (17/48 = 35.42%
versus 22/81 = 27.16% for editStructure), with primary recall 17/62 =
27.42% versus baseline 18/62 = 29.03%. Both promoteStructure variants
achieve 31/56 overall and 11/24 typing, but lose both correct-first results
in the four-query phonetic category. That exceeds the predeclared non-typing
category gate; they are rejected. The selected policy is
**conservativeStructure** under the predeclared selection order.
Its retrieval membership is unchanged and it loses no development
correct-first result outside typing (indeed no correct-first loss in
any category). The primary gate favors reliability with a small
development recall trade-off. This is a selection on synthetic
development data; held-out confirmation and regression tests remain.

Freeze all six experiments, the chosen policy and the fixture labels
here before first fresh held-out scoring. No further policy or label
tuning against the new holdout is permitted.

## Confirmation and decision

The frozen conservativeStructure policy passes the predeclared fresh
held-out gates: 27/56 vs 17/56 overall (+10), 13/24 vs 4/24 typing (+9),
no lost correct first results, primary precision 18/52 = 34.62% vs
21/76 = 27.63%, primary recall 18/62 = 29.03% vs 21/62 = 33.87%,
and equal combined membership. MRR rises from 0.56548 to 0.69048.
The other hypotheses were scored once on the same frozen holdout;
no policy was reselected based on those results.

Across the previously scored suites, Phase 5A typing held-out recovers
from 1/7 to 5/7 and overall from 32/50 to 37/50 with equal primary
recall. Phonetic and transliteration suite Top-1 and primary metrics
are unchanged. Fuzzy-development Top-1 declines by two net correct
first results (126/130 to 124/130); fuzzy-held-out gains four (131/139
to 135/139); fuzzy-legacy gains two net (34/48 to 36/48).
The fuzzy-development loss is a real regression on stage-specific
labels, but small overall, and the broader evidence supports adopting
the frozen policy for engineering review. Exact priority, raw retrieval
and standalone APIs remain fixed. Implement the selected experiment
unchanged, with test-first verification and per-query parity checks.

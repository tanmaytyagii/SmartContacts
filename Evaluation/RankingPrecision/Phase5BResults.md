# SmartContacts Phase 5B engineering review

Verified December 18, 2026, on the local macOS development environment.

## 1. Executive summary and verified baseline

Phase 5A unified architecture remains intact. The selected
`conservativeStructure` ranker improves the typing challenges while
retaining the entire retrieved candidate set. On the fresh held-out
fixture, combined Top-1 improves from 17/56 (30.36%) to 27/56 (48.21%),
typing Top-1 from 4/24 (16.67%) to 13/24 (54.17%), and MRR from 0.56548
to 0.69048. Combined recall remains 59/62 (95.16%) and precision 59/243
(24.28%). Primary precision improves from 21/76 (27.63%) to 18/52
(34.62%); primary recall decreases from 21/62 (33.87%) to 18/62
(29.03%). The three displaced relevant primary pairs remain additional.
This is meaningful relative improvement on the predefined synthetic
challenge. Absolute relevance, particularly primary-only typing
accuracy and the persistent prefix/transposition conflict, remains poor.

The verified Git checkpoint was clean `main` at
`c005ed53bcf21807e45e4faa9f93f8c0757db327`
(`feat: add unified contact search engine and experimental relevance ranking`),
matching local tracking reference `origin/main`. Configured remote
`https://github.com/tanmaytyagii/SmartContacts.git`. The preceding
checkpoint was `95efb193` (bidirectional transliteration). All 175
baseline tests passed in debug and release. Both Phase 5A fixture
reports reproduced byte-for-byte. Its held-out metrics were:

| Metric | Verified Phase 5A | Phase 5B on same historical fixture |
|---|---:|---:|
| Combined Top-1 | 32/50 (64%) | 37/50 (74%) |
| Typing Top-1 | 1/7 (14.29%) | 5/7 (71.43%) |
| Combined precision | 51/173 (29.48%) | 51/173 (29.48%) |
| Combined recall | 51/52 (98.08%) | 51/52 (98.08%) |
| Combined MRR | 0.790 | 0.850 |
| Primary precision | 34/73 (46.58%) | 34/69 (49.28%) |
| Primary recall | 34/52 (65.38%) | 34/52 (65.38%) |

The old unranked stage union achieved 5/7 on Phase 5A held-out typing.
Phase 5B restores that count while keeping Phase 5A's gains for
phonetic/cross-script ranking. This is a regression comparison because
the dataset was already scored and informed the investigation.

## 2. Detailed Phase 5A ranking regression investigation

Phase 5A rank order was exact full name, exact token, full/window
cross-script, prefix, substring, corroborated phonetic/OSA, phonetic,
preferred OSA and additional OSA. Within an OSA-bearing reason it
used full-name coverage, distance, absolute query/token length
difference, normalized similarity, preferred status, normalized
name and ID. The raw Phase 4A union B emitted edit candidates in
distance/name order. The Phase 5A D length-difference rule moved
equally close substitutions above targets with an excess query
character. These are verified ranking-policy failures on the
labels. The bounded edit-distance candidate generation succeeded.

All 14 Phase 5A typing queries follow, including six worsened
first-relevant positions. Position is one-based in the combined list.

| Split | Query | Intended | B position | Phase 5A D position | Phase 5B position | Phase 5A primary display(s) | Phase 5B primary display(s) |
|---|---|---|---:|---:|---:|---|---|
| development | Sambitx | Sambit Thakkar | 1 | 2 | 1 | Abstain | Abstain |
| development | Puneet | Punnet Purohit | 3 | 2 | 3 | Puneeta Reddy | Abstain |
| development | Keshan | Keshav Naskar | 3 | 3 | 3 | Keshana Reddy | Keshana Reddy |
| development | Ranshixa | Ranshika Tandon | 1 | 1 | 1 | Ranshika Tandon | Ranshika Tandon |
| development | Mrunl | Mrunal Borah | 2 | 2 | 2 | Abstain | Abstain |
| development | Abhijatx | Abhijat Reddy | 1 | 2 | 1 | Abhijata Thakkar | Abstain |
| development | Yuvranex | Yuvranee Purohit | 2 | 2 | 2 | Yuvranexa Borah | Yuvranexa Borah |
| held-out | Viditx | Vidit Sutar | 1 | 2 | 1 | Abstain | Abstain |
| held-out | Brjesh | Brijesh Datar | 3 | 3 | 3 | Brjesha Buch | Brjesha Buch |
| held-out | Anupma | Anupama Bisht | 2 | 2 | 2 | Abstain | Abstain |
| held-out | Rishvantx | Rishvant Buch | 1 | 3 | 1 | Abstain | Abstain |
| held-out | Maulikx | Maulik Sutar | 1 | 2 | 1 | Abstain | Abstain |
| held-out | Vatsxl | Vatsal Bhalerao | 1 | 1 | 1 | Vatsal Bhalerao | Vatsal Bhalerao |
| held-out | Dhirvanx | Dhirvan Sutar | 1 | 3 | 1 | Abstain | Abstain |

Development B was 3/7 correct first, D 1/7 and selected 3/7. Held-out
B was 5/7, D 1/7 and selected 5/7. On all six actual rank losses,
the intended shorter token and each incorrectly prioritized token
have OSA distance one. The earlier union favored the intended target
on its lexical tie-break. Phase 5A instead prioritized length difference
zero over one, even though the query's trailing Character can be the
accidental keystroke. All six have multiword display names, with
single-token edit coverage. None has direct, phonetic or transliteration
evidence for these returned candidates. The original OSA assessment
(preferred or additional) is listed below. The analysis-only reference
Levenshtein distance is one for both intended and competing tokens.

### Complete evidence for the six rank losses

The tables include every retrieved identity for each affected query.
B/D/5B are combined positions. P/A denotes primary/additional in D
and 5B. Similarity is the original max-length normalized OSA similarity;
query-relative similarity uses query length as denominator.

#### development — Sambitx → Sambit Thakkar

| Display / OSA token | Relevant | B | D | 5B | OSA / Lev | OSA similarity / query relative | Assessment | Structure | D / 5B group |
|---|---|---:|---:|---:|---|---|---|---|---|
| Sambita Borah / sambita | No | 2 | 1 | 2 | 1 / 1 | 0.857 / 0.857 | additional | generic | A / A |
| Sambit Thakkar / sambit | Yes | 1 | 2 | 1 | 1 / 1 | 0.857 / 0.857 | additional | extraTrailingCharacter | A / A |
| Sambix Naskar / sambix | No | 3 | 3 | 3 | 1 / 1 | 0.857 / 0.857 | additional | generic | A / A |

#### development — Abhijatx → Abhijat Reddy

| Display / OSA token | Relevant | B | D | 5B | OSA / Lev | OSA similarity / query relative | Assessment | Structure | D / 5B group |
|---|---|---:|---:|---:|---|---|---|---|---|
| Abhijata Thakkar / abhijata | No | 2 | 1 | 2 | 1 / 1 | 0.875 / 0.875 | preferred | generic | P / A |
| Abhijat Reddy / abhijat | Yes | 1 | 2 | 1 | 1 / 1 | 0.875 / 0.875 | preferred | extraTrailingCharacter | A / A |
| Abhijit Naskar / abhijit | No | 3 | 3 | 3 | 2 / 2 | 0.750 / 0.750 | additional | generic | A / A |

#### held-out — Viditx → Vidit Sutar

| Display / OSA token | Relevant | B | D | 5B | OSA / Lev | OSA similarity / query relative | Assessment | Structure | D / 5B group |
|---|---|---:|---:|---:|---|---|---|---|---|
| Vidita Bhalerao / vidita | No | 2 | 1 | 2 | 1 / 1 | 0.833 / 0.833 | additional | generic | A / A |
| Vidit Sutar / vidit | Yes | 1 | 2 | 1 | 1 / 1 | 0.833 / 0.833 | additional | extraTrailingCharacter | A / A |
| Vidix Bisht / vidix | No | 3 | 3 | 3 | 1 / 1 | 0.833 / 0.833 | additional | generic | A / A |

#### held-out — Rishvantx → Rishvant Buch

| Display / OSA token | Relevant | B | D | 5B | OSA / Lev | OSA similarity / query relative | Assessment | Structure | D / 5B group |
|---|---|---:|---:|---:|---|---|---|---|---|
| Rishvanta Palekar / rishvanta | No | 2 | 1 | 2 | 1 / 1 | 0.889 / 0.889 | preferred | generic | A / A |
| Rishvanty Datar / rishvanty | No | 3 | 2 | 3 | 1 / 1 | 0.889 / 0.889 | preferred | generic | A / A |
| Rishvant Buch / rishvant | Yes | 1 | 3 | 1 | 1 / 1 | 0.889 / 0.889 | preferred | extraTrailingCharacter | A / A |

#### held-out — Maulikx → Maulik Sutar

| Display / OSA token | Relevant | B | D | 5B | OSA / Lev | OSA similarity / query relative | Assessment | Structure | D / 5B group |
|---|---|---:|---:|---:|---|---|---|---|---|
| Maulika Bisht / maulika | No | 2 | 1 | 2 | 1 / 1 | 0.857 / 0.857 | additional | generic | A / A |
| Maulik Sutar / maulik | Yes | 1 | 2 | 1 | 1 / 1 | 0.857 / 0.857 | additional | extraTrailingCharacter | A / A |

#### held-out — Dhirvanx → Dhirvan Sutar

| Display / OSA token | Relevant | B | D | 5B | OSA / Lev | OSA similarity / query relative | Assessment | Structure | D / 5B group |
|---|---|---:|---:|---:|---|---|---|---|---|
| Dhirvani Palekar / dhirvani | No | 2 | 1 | 2 | 1 / 1 | 0.875 / 0.875 | preferred | generic | A / A |
| Dhirvant Buch / dhirvant | No | 3 | 2 | 3 | 1 / 1 | 0.875 / 0.875 | preferred | generic | A / A |
| Dhirvan Sutar / dhirvan | Yes | 1 | 3 | 1 | 1 / 1 | 0.875 / 0.875 | preferred | extraTrailingCharacter | A / A |


In Sambitx, Viditx and Maulikx, the competing one-edit tokens are
additional OSA candidates due to ambiguity among multiple spellings
of a short query. In Abhijatx the baseline incorrectly promotes the
same-length spelling to primary; the corrected order puts the labeled
target first and abstains. Rishvantx and Dhirvanx also have multiple
preferred spellings, so the original and corrected primary group is
empty. The new ordering repairs the six first-relevant rank losses
with ambiguity retained.

Other findings:

- **Exact/partial priorities.** Exact full/token matching remains strong
  evidence, even when a distinct intended identity has an edit match.
  Direct coverage suppresses approximate evidence for the same stable
  ID as in Phase 5A. Prefix and substring may outrank intended
  corrections (Puneet, Keshan, Brjesh, Spandan). The selected policy
  keeps those combined priorities and abstains on a competing structured edit.
- **Distance interpretation.** Unit OSA and Levenshtein costs do not
  encode the intended mistake. The OSA operation set includes
  transposition; Levenshtein treats it as two edits. Dividing distance
  by query length gives the same ordering as raw distance for a fixed
  query. Dividing by the greater length can favor a longer distractor.
  The old similarity remains exposed and used in existing OSA ambiguity
  assessment.
- **Phonetic evidence.** The phonetic tier can override closer edit
  spellings. Elevating structured edits above phonetic candidates
  caused two lost correct-first phonetic results on new development
  (2/4 to 0/4), despite improving transpositions. The selected ranker
  keeps the tier. Narrow keys collide, and competing equal-key different
  phonetic spellings now cause phonetic-only primary abstention.
- **Cross-script evidence.** Full or contiguous cross-script alignment
  precedes partial spelling; fewer adjustments break ties within each
  coverage tier. Direct exact full/token remains above it. No change
  to Unicode/script eligibility, alignment or adjustment evidence.
- **Query length and coverage.** OSA requires an eligible Latin token
  of at least five Characters; budget one below eight, two thereafter.
  Phonetic keys have a four-Character minimum. Direct and cross-script
  multiword alignment remain supported. Longer queries permit more
  edit candidates while preferred status depends on similarity and
  the existing ambiguity rule. Full-display coverage remains a
  separate intra-category signal.
- **Ambiguity and correlation.** The preferred OSA group can contain
  several different spellings for longer one-edit queries. Phase 5A
  primary accepted its best equal-signal group even when another
  equally close spelling remained. The selected gate tests every
  equally close OSA candidate. Only OSA is executed by unified search.
  Same-token phonetic and OSA corroboration remains an ordinal
  evidence category; correlated evidence is never summed as confidence.
- **Lexical tie-break.** Stable normalized name/ID/display-byte ordering
  contains no information about intended identity. Removing the
  length rule can help or harm individual cases.

The original implementation was consistent with its Phase 5A
specification. The verified deficiency is relevance on labeled queries.
Existing randomized/exhaustive tests and identical standalone reports
provide no evidence of a new mathematical distance defect.

## 3. Original Dharmendra/Dharmender startup problem

The historical q09 query Dharmendra targets Dharmender Sethi. It is
a two-edit OSA/Levenshtein spelling relative to the normalized query.
A separate exact token and closer one-edit plausible names exist.
The following are the measured legacy results.

| Saved display name | Relevant | Direct / OSA evidence | Lev distance | OSA similarity | OSA preference | 5A rank | 5B rank | 5B group |
|---|---|---|---:|---:|---|---:|---:|---|
| Dharmendra Das | No | exactToken | — | — | — | 1 | 1 | Primary |
| Dharamendra Basu | No | dharamendra / 1 | 1 | 0.909 | preferred | 3 | 2 | Additional |
| Dharmendri Gill | No | dharmendri / 1 | 1 | 0.900 | preferred | 2 | 3 | Additional |
| Dharmender Sethi | Yes | dharmender / 2 | 2 | 0.800 | preferred | 4 | 4 | Additional |

Dharmendra Das is an exact token and leads. Dharmendri Gill is a
one-character substitution and Dharamendra Basu is a one-character
length difference; both are closer than Dharmender Sethi. The selected
ranker ties the two generic one-edits structurally, using normalized
name order. Dharmender is fourth before and after. The saved-contact-only
case produces Dharmender as primary, covered by the Phase 5A test.
With three approximate records and no exact competitor, the new test
verifies primary abstention and preservation of all three. Available
name evidence cannot uniquely disambiguate these identities.

## 4. Proposed policies, independent evaluation and selection

See [ResearchPlan.md](ResearchPlan.md) for the label freeze and selection
protocol. Experiments are isolated in
[RankingResearch.swift](../FuzzyPrecision/Sources/FuzzyPrecision/RankingResearch.swift).
All consume SearchEngine.retrieve and retain identical membership.

| Policy | Ordering | Primary |
|---|---|---|
| baseline | Phase 5A distance then length difference and similarity in each OSA tier | Phase 5A |
| neutral | Remove length/similarity tie-break; use distance, preferred status, lexical ordering | Baseline gate |
| editStructure | Neutral plus adjacent swap, excess trailing/repeated query Character priority for known one-edit OSA | Baseline gate |
| promoteStructure | Structured one-edit ahead of partial/phonetic categories, below exact and cross-script | Baseline gate |
| conservativeStructure | editStructure; preserve category order | Stronger OSA, phonetic and partial ambiguity gate |
| precisionStructure | promoteStructure | Stronger ambiguity gate |

Each new fixture has 523 synthetic records (350 background combinations),
116 queries, 56 answerable, 62 relevant identity pairs and 60 absent
probes (56 distinct absent intentions and four controls). Typing cases
(24/split) include extra, missing, duplicate or substituted Characters,
and limited multi-edit cases. Eight adjacent-transposition cases per
split deliberately compete with direct prefixes. Exact full/token,
prefix, substring, phonetic collisions, cross-script, multiword and
ambiguous identities are covered. These are dense synthetic challenge
fixtures whose results do not estimate address-book prevalence.

The new splits have disjoint literal contact/query tokens. Comparing
against historical fixtures, 31/220 development and 15/215 held-out
stored name tokens recur (often common surnames); no full stored
display names recur. Development shares one eligible query text
(Vedant); fresh held-out shares no exact eligible query text.
These are newly labeled scenarios with imperfect linguistic family
independence. Labels and SHA-256 were frozen before scoring, with two
malformed transposition rows corrected before any scoring. All
hypotheses were isolated and evaluated on development first.

Predeclared gates required identical combined recall, no exact loss,
at least three additional correct-first typing results and two overall
on development, no more than one correct-first loss in each other
category, primary precision at least baseline and primary recall within
ten points. Among qualifying policies, select by overall Top-1 then
MRR then primary precision. Held-out confirmation used the separately
recorded thresholds.

The promotion variants achieved 31/56 overall development results, but
reduced phonetic Top-1 from 2/4 to 0/4 and were rejected by the category
gate. Neutral, editStructure and conservativeStructure all achieved
22/56 overall and 8/24 typing. The latter two tied on MRR (0.65179),
with conservativeStructure winning on primary precision (35.42% versus
27.16%). This frozen policy subsequently passed all fresh held-out gates.
Other hypotheses were scored as frozen comparisons without reselection.

## 5. Overall development and fresh held-out metrics

Pair precision/recall use returned identity pairs, P@5 uses five slots
per query, R@5 and MRR use answerable queries, no-match rejection is
zero returned identities for absent probes. Improved and worsened count
first relevant positions versus baseline on answerable queries; gained
and lost count only transitions into/out of first position. Primary-only
metrics treat abstention as absence of a match. All policies preserve the
raw union. TP/FP/FN refer to true positive, false positive and false
negative identity pairs.

### Development (116 queries, 56 answerable)

| Policy | Combined Top-1 | MRR | P@5 | R@5 | Combined P | Combined R | Combined TP/FP/FN | Combined no-match rejection | Primary P | Primary R | Primary Top-1 | Primary TP/FP/FN | Primary no-match rejection | Improved/worsened ranks | Gained/lost Top-1 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| baseline | 15/56 (26.79%) | 0.565 | 10.52% | 98.21% | 25.10% | 98.39% | 61/182/1 | 41.67% | 25.35% | 29.03% | 14/56 (25.00%) | 18/53/44 | 78.33% | 0/0 | 0/0 |
| neutral | 22/56 (39.29%) | 0.649 | 10.52% | 98.21% | 25.10% | 98.39% | 61/182/1 | 41.67% | 26.09% | 29.03% | 14/56 (25.00%) | 18/51/44 | 80.00% | 10/3 | 7/0 |
| editStructure | 22/56 (39.29%) | 0.652 | 10.52% | 98.21% | 25.10% | 98.39% | 61/182/1 | 41.67% | 27.16% | 35.48% | 17/56 (30.36%) | 22/59/40 | 70.00% | 10/2 | 7/0 |
| promoteStructure | 31/56 (55.36%) | 0.735 | 10.52% | 98.21% | 25.10% | 98.39% | 61/182/1 | 41.67% | 36.36% | 38.71% | 20/56 (35.71%) | 24/42/38 | 70.00% | 19/6 | 18/2 |
| conservativeStructure | 22/56 (39.29%) | 0.652 | 10.52% | 98.21% | 25.10% | 98.39% | 61/182/1 | 41.67% | 35.42% | 27.42% | 14/56 (25.00%) | 17/31/45 | 80.00% | 10/2 | 7/0 |
| precisionStructure | 31/56 (55.36%) | 0.735 | 10.52% | 98.21% | 25.10% | 98.39% | 61/182/1 | 41.67% | 32.61% | 24.19% | 12/56 (21.43%) | 15/31/47 | 80.00% | 19/6 | 18/2 |

### Fresh held-out (116 queries, 56 answerable)

| Policy | Combined Top-1 | MRR | P@5 | R@5 | Combined P | Combined R | Combined TP/FP/FN | Combined no-match rejection | Primary P | Primary R | Primary Top-1 | Primary TP/FP/FN | Primary no-match rejection | Improved/worsened ranks | Gained/lost Top-1 |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| baseline | 17/56 (30.36%) | 0.565 | 10.17% | 96.43% | 24.28% | 95.16% | 59/184/3 | 41.67% | 27.63% | 33.87% | 16/56 (28.57%) | 21/55/41 | 76.67% | 0/0 | 0/0 |
| neutral | 27/56 (48.21%) | 0.687 | 10.17% | 96.43% | 24.28% | 95.16% | 59/184/3 | 41.67% | 28.00% | 33.87% | 16/56 (28.57%) | 21/54/41 | 78.33% | 11/0 | 10/0 |
| editStructure | 27/56 (48.21%) | 0.690 | 10.17% | 96.43% | 24.28% | 95.16% | 59/184/3 | 41.67% | 27.71% | 37.10% | 18/56 (32.14%) | 23/60/39 | 68.33% | 12/0 | 10/0 |
| promoteStructure | 34/56 (60.71%) | 0.753 | 10.17% | 96.43% | 24.28% | 95.16% | 59/184/3 | 41.67% | 35.21% | 40.32% | 22/56 (39.29%) | 25/46/37 | 68.33% | 20/7 | 19/2 |
| conservativeStructure | 27/56 (48.21%) | 0.690 | 10.17% | 96.43% | 24.28% | 95.16% | 59/184/3 | 41.67% | 34.62% | 29.03% | 15/56 (26.79%) | 18/34/44 | 78.33% | 12/0 | 10/0 |
| precisionStructure | 34/56 (60.71%) | 0.753 | 10.17% | 96.43% | 24.28% | 95.16% | 59/184/3 | 41.67% | 33.33% | 27.42% | 14/56 (25.00%) | 17/34/45 | 78.33% | 20/7 | 19/2 |

## 6. Typing-error and per-category performance

Typing combined and primary-only results require separate evaluation.

| Split | Policy | Typing combined Top-1 | Typing MRR | Primary P | Primary R | Primary Top-1 | Primary TP/FP/FN | Improved/worsened ranks |
|---|---|---:|---:|---:|---:|---:|---:|---:|
| development | baseline | 2/24 (8.33%) | 0.451 | 15.00% | 12.50% | 2/24 (8.33%) | 3/17/21 | 0/0 |
| development | neutral | 8/24 (33.33%) | 0.625 | 15.79% | 12.50% | 2/24 (8.33%) | 3/16/21 | 9/2 |
| development | editStructure | 8/24 (33.33%) | 0.618 | 22.73% | 20.83% | 4/24 (16.67%) | 5/17/19 | 8/2 |
| development | promoteStructure | 11/24 (45.83%) | 0.681 | 37.50% | 25.00% | 6/24 (25.00%) | 6/10/18 | 10/3 |
| development | conservativeStructure | 8/24 (33.33%) | 0.618 | 20.00% | 8.33% | 2/24 (8.33%) | 2/8/22 | 8/2 |
| development | precisionStructure | 11/24 (45.83%) | 0.681 | 20.00% | 8.33% | 2/24 (8.33%) | 2/8/22 | 10/3 |
| held-out | baseline | 4/24 (16.67%) | 0.465 | 33.33% | 29.17% | 4/24 (16.67%) | 7/14/17 | 0/0 |
| held-out | neutral | 13/24 (54.17%) | 0.722 | 33.33% | 29.17% | 4/24 (16.67%) | 7/14/17 | 10/0 |
| held-out | editStructure | 13/24 (54.17%) | 0.722 | 39.13% | 37.50% | 6/24 (25.00%) | 9/14/15 | 10/0 |
| held-out | promoteStructure | 12/24 (50.00%) | 0.688 | 30.00% | 25.00% | 5/24 (20.83%) | 6/14/18 | 10/3 |
| held-out | conservativeStructure | 13/24 (54.17%) | 0.722 | 26.67% | 16.67% | 3/24 (12.50%) | 4/11/20 | 10/0 |
| held-out | precisionStructure | 12/24 (50.00%) | 0.688 | 26.67% | 16.67% | 3/24 (12.50%) | 4/11/20 | 10/3 |

Selected held-out typing primary precision decreases from 7/21 (33.33%)
to 4/15 (26.67%) and recall from 7/24 (29.17%) to 4/24 (16.67%).
Rekhav, Nivash and Shrutim intentionally represent omitted-character
lookups; prefix targets compete with shorter extra-character
interpretations. The stricter primary group abstains, losing three
relevant primary pairs and removing three false positives. Overall
primary precision improves because more weak false positives are
removed across other categories. The category-specific primary
deterioration remains a limitation.

### Per-category Top-1, every policy

#### Development

| Category | Answerable | baseline | neutral | editStructure | promoteStructure | conservativeStructure | precisionStructure |
|---|---:|---:|---:|---:|---:|---:|---:|
| ambiguous | 4 | 2/4 (50.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) |
| crossScript | 4 | 2/4 (50.00%) | 2/4 (50.00%) | 2/4 (50.00%) | 2/4 (50.00%) | 2/4 (50.00%) | 2/4 (50.00%) |
| exactFull | 1 | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) |
| exactToken | 2 | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) |
| multiword | 3 | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) |
| noMatch | 0 | — | — | — | — | — | — |
| phonetic | 4 | 2/4 (50.00%) | 2/4 (50.00%) | 2/4 (50.00%) | 0/4 (0.00%) | 2/4 (50.00%) | 0/4 (0.00%) |
| phoneticCollision | 2 | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) |
| prefix | 2 | 1/2 (50.00%) | 1/2 (50.00%) | 1/2 (50.00%) | 1/2 (50.00%) | 1/2 (50.00%) | 1/2 (50.00%) |
| substring | 2 | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) |
| transposition | 8 | 0/8 (0.00%) | 0/8 (0.00%) | 0/8 (0.00%) | 8/8 (100.00%) | 0/8 (0.00%) | 8/8 (100.00%) |
| typing | 24 | 2/24 (8.33%) | 8/24 (33.33%) | 8/24 (33.33%) | 11/24 (45.83%) | 8/24 (33.33%) | 11/24 (45.83%) |

#### Held-Out

| Category | Answerable | baseline | neutral | editStructure | promoteStructure | conservativeStructure | precisionStructure |
|---|---:|---:|---:|---:|---:|---:|---:|
| ambiguous | 4 | 2/4 (50.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) |
| crossScript | 4 | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) | 3/4 (75.00%) |
| exactFull | 1 | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) | 1/1 (100.00%) |
| exactToken | 2 | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) |
| multiword | 3 | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) | 1/3 (33.33%) |
| noMatch | 0 | — | — | — | — | — | — |
| phonetic | 4 | 1/4 (25.00%) | 1/4 (25.00%) | 1/4 (25.00%) | 0/4 (0.00%) | 1/4 (25.00%) | 0/4 (0.00%) |
| phoneticCollision | 2 | 1/2 (50.00%) | 1/2 (50.00%) | 1/2 (50.00%) | 2/2 (100.00%) | 1/2 (50.00%) | 2/2 (100.00%) |
| prefix | 2 | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) | 2/2 (100.00%) |
| substring | 2 | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) | 0/2 (0.00%) |
| transposition | 8 | 0/8 (0.00%) | 0/8 (0.00%) | 0/8 (0.00%) | 8/8 (100.00%) | 0/8 (0.00%) | 8/8 (100.00%) |
| typing | 24 | 4/24 (16.67%) | 13/24 (54.17%) | 13/24 (54.17%) | 12/24 (50.00%) | 13/24 (54.17%) | 12/24 (50.00%) |

### Baseline versus selected per-category evidence quality

#### Development

| Category | Relevant retrieved / expected | Combined FP | MRR 5A → 5B | P@5 5A → 5B | R@5 5A → 5B | Primary precision 5A → 5B | Primary recall 5A → 5B | Improved/worsened |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| ambiguous | 8/8 | 6 | 0.708 → 0.875 | 40.00% → 40.00% | 100.00% → 100.00% | 66.67% → 66.67% | 25.00% → 25.00% | 1/0 |
| crossScript | 4/4 | 6 | 0.750 → 0.750 | 20.00% → 20.00% | 100.00% → 100.00% | 50.00% → 50.00% | 50.00% → 50.00% | 0/0 |
| exactFull | 1/1 | 1 | 1.000 → 1.000 | 20.00% → 20.00% | 100.00% → 100.00% | 100.00% → 100.00% | 100.00% → 100.00% | 0/0 |
| exactToken | 2/2 | 4 | 1.000 → 1.000 | 20.00% → 20.00% | 100.00% → 100.00% | 100.00% → 100.00% | 100.00% → 100.00% | 0/0 |
| multiword | 2/3 | 3 | 0.500 → 0.500 | 13.33% → 13.33% | 66.67% → 66.67% | 50.00% → 50.00% | 66.67% → 66.67% | 0/0 |
| noMatch | 0/0 | 81 | — → — | 0.00% → 0.00% | — → — | 0.00% → 0.00% | — → — | 0/0 |
| phonetic | 4/4 | 8 | 0.750 → 0.750 | 20.00% → 20.00% | 100.00% → 100.00% | 50.00% → 66.67% | 50.00% → 50.00% | 0/0 |
| phoneticCollision | 4/4 | 4 | 1.000 → 1.000 | 40.00% → 40.00% | 100.00% → 100.00% | 100.00% → 100.00% | 50.00% → 50.00% | 0/0 |
| prefix | 2/2 | 3 | 0.667 → 0.667 | 20.00% → 20.00% | 100.00% → 100.00% | 40.00% → 40.00% | 100.00% → 100.00% | 0/0 |
| substring | 2/2 | 4 | 0.417 → 0.417 | 20.00% → 20.00% | 100.00% → 100.00% | 0.00% → 0.00% | 0.00% → 0.00% | 0/0 |
| transposition | 8/8 | 16 | 0.417 → 0.438 | 20.00% → 20.00% | 100.00% → 100.00% | 0.00% → — | 0.00% → 0.00% | 1/0 |
| typing | 24/24 | 46 | 0.451 → 0.618 | 20.00% → 20.00% | 100.00% → 100.00% | 15.00% → 20.00% | 12.50% → 8.33% | 8/2 |

#### Held-Out

| Category | Relevant retrieved / expected | Combined FP | MRR 5A → 5B | P@5 5A → 5B | R@5 5A → 5B | Primary precision 5A → 5B | Primary recall 5A → 5B | Improved/worsened |
|---|---:|---:|---:|---:|---:|---:|---:|---:|
| ambiguous | 6/8 | 5 | 0.583 → 0.750 | 30.00% → 30.00% | 75.00% → 75.00% | 100.00% → 100.00% | 25.00% → 25.00% | 1/0 |
| crossScript | 4/4 | 5 | 0.875 → 0.875 | 20.00% → 20.00% | 100.00% → 100.00% | 75.00% → 75.00% | 75.00% → 75.00% | 0/0 |
| exactFull | 1/1 | 1 | 1.000 → 1.000 | 20.00% → 20.00% | 100.00% → 100.00% | 100.00% → 100.00% | 100.00% → 100.00% | 0/0 |
| exactToken | 2/2 | 4 | 1.000 → 1.000 | 20.00% → 20.00% | 100.00% → 100.00% | 100.00% → 100.00% | 100.00% → 100.00% | 0/0 |
| multiword | 3/3 | 4 | 0.667 → 0.667 | 20.00% → 20.00% | 100.00% → 100.00% | 40.00% → 40.00% | 66.67% → 66.67% | 0/0 |
| noMatch | 0/0 | 81 | — → — | 0.00% → 0.00% | — → — | 0.00% → 0.00% | — → — | 0/0 |
| phonetic | 4/4 | 8 | 0.625 → 0.625 | 20.00% → 20.00% | 100.00% → 100.00% | 25.00% → 100.00% | 25.00% → 25.00% | 0/0 |
| phoneticCollision | 4/4 | 4 | 0.667 → 0.667 | 40.00% → 40.00% | 100.00% → 100.00% | 33.33% → 100.00% | 25.00% → 25.00% | 0/0 |
| prefix | 2/2 | 4 | 1.000 → 1.000 | 20.00% → 20.00% | 100.00% → 100.00% | 33.33% → 33.33% | 100.00% → 100.00% | 0/0 |
| substring | 2/2 | 4 | 0.333 → 0.333 | 20.00% → 20.00% | 100.00% → 100.00% | 0.00% → 0.00% | 0.00% → 0.00% | 0/0 |
| transposition | 8/8 | 15 | 0.396 → 0.417 | 20.00% → 20.00% | 100.00% → 100.00% | 0.00% → — | 0.00% → 0.00% | 1/0 |
| typing | 23/24 | 49 | 0.465 → 0.722 | 19.17% → 19.17% | 95.83% → 95.83% | 33.33% → 26.67% | 29.17% → 16.67% | 10/0 |


All eight transposition queries in both splits have target spellings
behind direct prefix competitors. Top-1 remains 0/8 in each set.
Cross-category promotion would rank all eight targets first but caused
the phonetic regression on development, so the selected policy preserves
the category order. Its primary gate abstains on competing structured
interpretations. Phonetic/cross-script combined Top-1 remains unchanged.
Exact full and token queries keep 100% Top-1. Multiword and true prefix
use cases are preserved, with ambiguous partial/substring queries
still sometimes ranking alternate identities first.

Complete per-category metrics for every policy (combined/primary TP,
FP, FN, MRR, P@5, R@5, no-match rejection, counts and improved/worsened)
are in [Phase5BMetrics.json](Phase5BMetrics.json). The documented
evaluator commands also generate all per-query ID lists and evidence.

## 7. Primary/additional quality and remaining false positives / negatives

Primary-only recall is lower because it offers the strongest eligible
group; the remaining candidates are accessible as additional.
Development primary true pairs change 18 to 17 and FP 53 to 31.
Fresh held-out primary true pairs change 21 to 18 and FP 55 to 34.
Additional retains 44 development and 41 held-out relevant pairs,
leaving only the one/three combined false negatives. Primary-only
held-out Top-1 declines from 16/56 to 15/56; the full-list gain is much
larger than the primary gain. On the Phase 5A held-out regression
primary precision increases from 46.58% to 49.28% with primary recall
unchanged (65.38%).

On both new splits, only 25/60 absent-person queries reject in the raw
union (41.67%). Primary rejection improves on development from 47/60
to 48/60 (78.33% to 80%) and held-out from 46/60 to 47/60 (76.67%
to 78.33%). Thirteen absent held-out probes still produce a primary
candidate. The primary gate distinguishes evidence strength and
ambiguity through the eligible strongest group and keeps other
plausible or weak candidates additional. It abstains with no strong
primary, including additional-only OSA.

Combined FP counts are 182 development and 184 held-out. All policies
retrieve the same IDs, so ranking cannot eliminate FP pairs or
recover the existing false negatives. These misses are:

- development `Dhanur राव` — Synthetic lookup intention: धनुर Rao (1 missed).
- held-out `Ridhmn` — Synthetic lookup intention: Ridhiman Kulkarni (1 missed).
- held-out `अमृता` — Synthetic lookup intention: Amruta Joshi, Amruta Shah (2 missed).

Dhanur राव requires a mixed-script alignment outside current
transliteration key equivalence. Ridhmn has two missing Characters
relative to Ridhiman and is below the two-edit query-length budget.
अमृता → Amruta is outside current finite cross-script equivalence;
both intended identities are missed. These are retrieval limitations.

## 8. Historical regression evaluation

All nine previously scored fixtures are regression data. Fuzzy and
phonetic labels describe the original matcher-specific intent, so
direct or other-stage results can be counted negative. The scores
below cover all queries with original labels (Top-1 uses answerable).
The numeric report also includes eligible and per-category metrics.

| Fixture | Queries | Answerable | Baseline | Neutral | Edit structure | Promote structure | Conservative structure | Precision structure | Selected gained/lost | Selected improved/worsened |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| unified-development | 104 | 50 | 37/50 (74.00%) | 39/50 (78.00%) | 39/50 (78.00%) | 37/50 (74.00%) | 39/50 (78.00%) | 37/50 (74.00%) | 2/0 | 2/1 |
| unified-held-out | 104 | 50 | 32/50 (64.00%) | 37/50 (74.00%) | 37/50 (74.00%) | 38/50 (76.00%) | 37/50 (74.00%) | 38/50 (76.00%) | 5/0 | 5/0 |
| fuzzy-legacy | 72 | 48 | 34/48 (70.83%) | 37/48 (77.08%) | 36/48 (75.00%) | 36/48 (75.00%) | 36/48 (75.00%) | 36/48 (75.00%) | 5/3 | 5/4 |
| fuzzy-development | 181 | 130 | 126/130 (96.92%) | 124/130 (95.38%) | 124/130 (95.38%) | 124/130 (95.38%) | 124/130 (95.38%) | 124/130 (95.38%) | 1/3 | 1/3 |
| fuzzy-held-out | 194 | 139 | 131/139 (94.24%) | 135/139 (97.12%) | 135/139 (97.12%) | 136/139 (97.84%) | 135/139 (97.12%) | 136/139 (97.84%) | 4/0 | 4/0 |
| phonetic-development | 79 | 34 | 27/34 (79.41%) | 27/34 (79.41%) | 27/34 (79.41%) | 27/34 (79.41%) | 27/34 (79.41%) | 27/34 (79.41%) | 0/0 | 0/0 |
| phonetic-held-out | 69 | 28 | 25/28 (89.29%) | 25/28 (89.29%) | 25/28 (89.29%) | 25/28 (89.29%) | 25/28 (89.29%) | 25/28 (89.29%) | 0/0 | 0/0 |
| transliteration-development | 119 | 62 | 29/62 (46.77%) | 29/62 (46.77%) | 29/62 (46.77%) | 29/62 (46.77%) | 29/62 (46.77%) | 29/62 (46.77%) | 0/0 | 0/0 |
| transliteration-held-out | 119 | 62 | 34/62 (54.84%) | 34/62 (54.84%) | 34/62 (54.84%) | 34/62 (54.84%) | 34/62 (54.84%) | 34/62 (54.84%) | 0/0 | 0/0 |

| Fixture | Combined P | Combined R | P@5 5A → 5B | R@5 5A → 5B | MRR 5A → 5B | Primary P 5A → 5B | Primary R 5A → 5B | Primary no-match rejection 5A → 5B | Selected primary TP/FP/FN |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| unified-development | 31.48% | 98.08% | 9.81% → 9.81% | 98.00% → 98.00% | 0.853 → 0.870 | 50.00% → 53.97% | 65.38% → 65.38% | 72.22% → 72.22% | 34/29/18 |
| unified-held-out | 29.48% | 98.08% | 9.81% → 9.81% | 98.00% → 98.00% | 0.790 → 0.850 | 46.58% → 49.28% | 65.38% → 65.38% | 75.93% → 75.93% | 34/35/18 |
| fuzzy-legacy | 40.32% | 96.15% | 13.89% → 13.89% | 95.83% → 95.83% | 0.818 → 0.839 | 63.46% → 64.00% | 63.46% → 61.54% | 45.83% → 45.83% | 32/18/20 |
| fuzzy-development | 61.74% | 97.60% | 18.01% → 18.01% | 98.46% → 98.46% | 0.981 → 0.973 | 81.87% → 83.15% | 89.22% → 88.62% | 49.02% → 52.94% | 148/30/19 |
| fuzzy-held-out | 60.81% | 98.22% | 17.11% → 17.11% | 98.56% → 98.56% | 0.968 → 0.982 | 79.06% → 80.65% | 89.35% → 88.76% | 45.45% → 45.45% | 150/36/19 |
| phonetic-development | 33.33% | 92.11% | 8.61% → 8.61% | 88.24% → 88.24% | 0.842 → 0.842 | 46.88% → 46.88% | 78.95% → 78.95% | 51.11% → 51.11% | 30/34/8 |
| phonetic-held-out | 25.00% | 90.91% | 8.70% → 8.70% | 92.86% → 92.86% | 0.911 → 0.911 | 42.42% → 42.42% | 84.85% → 84.85% | 39.02% → 39.02% | 28/38/5 |
| transliteration-development | 42.59% | 94.85% | 15.46% → 15.46% | 94.62% → 94.62% | 0.683 → 0.683 | 34.91% → 34.91% | 38.14% → 38.14% | 66.67% → 66.67% | 37/69/60 |
| transliteration-held-out | 47.72% | 96.91% | 15.80% → 15.80% | 96.24% → 96.24% | 0.738 → 0.738 | 43.16% → 43.16% | 42.27% → 42.27% | 71.93% → 71.93% | 41/54/56 |

Historical fuzzy-development has three lost correct-first spelling
variant queries and one gain, amounting to two net fewer correct first
results (126/130 → 124/130). Fuzzy-legacy has three losses and five
gains; fuzzy-held-out gains four with zero losses. All lost targets
remain retrieved. The complete lost-correct-first audit for the
selected policy follows. The three older fuzzy-development losses show
how the extra trailing-character preference can favor a shorter but
different name or surname. The legacy Rahel case changes due to neutral
lexical tie-breaking among generic one-edit spellings.

| Fixture | Query | Intended | 5A first | 5B first | 5B intended rank |
|---|---|---|---|---|---:|
| fuzzy-legacy | Rahel | Rahil Mehta, Rahil Mehta | Rahil Mehta | Raheel Rana | 2 |
| fuzzy-legacy | Bhatx | Yash Bhatt | Yash Bhatt | Ira Bhat | 2 |
| fuzzy-legacy | Krishnamurtiy | Leela Krishnamurthy | Leela Krishnamurthy | Ravi Krishnamurti | 2 |
| fuzzy-development | Anurada | Anuradha Kale | Anuradha Kale | Anurad Jain | 2 |
| fuzzy-development | Kulkarny | Hemant Kulkarni | Hemant Kulkarni | Avinash Kulkarn | 2 |
| fuzzy-development | Trivedy | Vinay Trivedi, Vinay Trivedi | Vinay Trivedi | Dinesh Trived | 2 |

Phonetic and transliteration suite Top-1, primary precision/recall
and combined membership are unchanged. The selected policy recovers
the original Phase 5A held-out typing count from 1/7 to 5/7.
The fuzzy-development loss is an explicit trade-off. The frozen
selection is supported by new development/holdout and regressions
collectively; deployment-quality claims need broader samples.

## 9. Selected production implementation and tests

Only [SearchRanker.swift](../../Sources/SmartContactsCore/SearchRanker.swift)
changes in production. SearchEngine, candidate model, immutable index,
normalization, direct/fuzzy/OSA/phonetic/transliteration and standalone
ambiguity assessment are unchanged.

The existing lexicographic reason, coverage and transliteration
adjustments remain leading signals. Within an OSA-bearing reason,
compare absolute distance, then the structural interpretation of
an already-confirmed distance-one alignment: adjacent swapped
Characters, one excess trailing query Character, or one excess
repeated query Character adjacent to its duplicate. Other alternatives
have equal structural priority. Existing preferred status, normalized
name, stable ID and original display bytes complete the ordering.
The classifier checks existing matching evidence without creating
candidates or recalculating distance.

Primary logic retains the strongest group and exact, cross-script and
same-token corroborated policy. Partial winners with a structured
one-edit alternative, phonetic-only winners with different matched
tokens sharing the key, and preferred OSA-only winners with equally
close distinct OSA spellings abstain. Additional OSA-only cannot be
primary. All raw candidate IDs, display records and evidence remain
available.

The evaluator replica of the Phase 5A baseline was compared with
the actual baseline production ranker on all eleven fixtures. After
implementation, each query's selected combined/primary ID ordering
was compared with the frozen conservativeStructure output. All eleven
reports reproduced byte-for-byte (including the frozen fresh held-out
report) in this implementation parity check. The seven standalone
reports reproduced byte-for-byte against earlier evaluation artifacts.
Frozen experiment and fixture SHA-256 verified after implementation.

[SearchRankerPrecisionTests.swift](../../Tests/SmartContactsCoreTests/SearchRankerPrecisionTests.swift)
adds 13 focused tests for excess trailing and repeated characters,
equal-distance ambiguity, partial-vs-structured ambiguity, exact/cross
priority, generic-neutral ordering, phonetic collision, duplicate
identities/evidence, deterministic snapshots and Dharmender ambiguity.
The test-first run before production change produced the expected
eight failing tests (ten recorded issues), including length preference
and primary gates. A refined ambiguity test also demonstrated the
preferred-OSA gate failure before correction. Final verification
includes the added no-exact Dharmender scenario.

| Configuration | Baseline | Selected |
|---|---:|---:|
| Debug build | succeeded | succeeded |
| Release build | succeeded | succeeded |
| Debug tests | 175/175 | 188/188 |
| Release tests | 175/175 | 188/188 |
| Failed final tests | 0 | 0 |

Fourteen Swift Testing suites. No final build/test or release evaluator
warnings/errors. Exact commands are in [the root README](../../README.md)
and [evaluation README](README.md). The CLT environment requires
`--disable-xctest --enable-swift-testing` for the existing Swift Testing
suite; all cases ran. The Apple M4 has 16 GiB unified memory, macOS
26.2 (25C56), Swift 6.3.3, active developer directory
/Library/Developer/CommandLineTools. Full Xcode and iOS SDK/simulator
remain unavailable/unverified; the iphoneos SDK lookup fails locally.

## 10. Performance measurements

Matched baseline and selected release binaries use the prior Phase 5A
workload, identical snapshots and 12 fixed synthetic queries. Each
mode runs separately with two warmup rounds and five measured rounds
(60 timings). Rank-only inputs are precomputed and their memory
includes candidate arrays. Snapshot prep excludes construction of input
contacts. Process peak RSS includes runtime and input allocations.
Timings in milliseconds and memory in MiB.

| Contacts | Mode | Policy | Snapshot prep | Median | P95 | Avg candidates | Max candidates | Peak RSS | Peak increase |
|---:|---|---|---:|---:|---:|---:|---:|---:|---:|
| 100 | unified | baseline | 3.107 | 2.172 | 2.409 | 1.58 | 3 | 8.42 | 1.61 |
| 100 | unified | selected | 1.195 | 2.282 | 2.926 | 1.58 | 3 | 8.62 | 1.72 |
| 100 | rank | baseline | 1.330 | 0.019 | 0.029 | 1.58 | 3 | 8.31 | 1.47 |
| 100 | rank | selected | 1.309 | 0.016 | 0.028 | 1.58 | 3 | 8.53 | 1.62 |
| 1,000 | unified | baseline | 4.930 | 22.126 | 28.380 | 10.75 | 31 | 9.16 | 2.27 |
| 1,000 | unified | selected | 4.667 | 22.021 | 27.263 | 10.75 | 31 | 9.33 | 2.39 |
| 1,000 | rank | baseline | 5.250 | 0.093 | 0.239 | 10.75 | 31 | 9.11 | 2.22 |
| 1,000 | rank | selected | 4.669 | 0.093 | 0.251 | 10.75 | 31 | 9.19 | 2.25 |
| 10,000 | unified | baseline | 39.114 | 220.998 | 258.083 | 142.17 | 513 | 14.17 | 7.02 |
| 10,000 | unified | selected | 45.060 | 224.594 | 254.845 | 142.17 | 513 | 14.27 | 7.05 |
| 10,000 | rank | baseline | 40.505 | 1.092 | 3.963 | 142.17 | 513 | 14.53 | 7.38 |
| 10,000 | rank | selected | 41.456 | 1.141 | 4.000 | 142.17 | 513 | 14.81 | 7.59 |

| 10,000-contact selected mode | Median ms | P95 ms | Peak RSS MiB |
|---|---:|---:|---:|
| retrieve | 219.944 | 257.876 | 13.77 |
| exact | 12.383 | 22.810 | 12.41 |
| osa | 49.287 | 78.133 | 12.95 |
| phonetic | 94.682 | 109.705 | 12.59 |
| transliteration | 97.897 | 112.977 | 12.81 |

At 10,000 contacts, end-to-end median changes 221.00 to 224.59 ms,
p95 258.08 to 254.85 ms (historical Phase 5A p95 257.54 ms), peak RSS
14.17 to 14.27 MiB. Isolated rank median 1.09 to 1.14 ms, p95 3.96
to 4.00 ms. Candidate counts are identical at every size. Separate
process measurements include run-to-run variation, with no demonstrated
meaningful latency or memory regression. Phonetic/transliteration
dominate standalone stage costs (94.68/97.90 ms median); OSA 49.29 ms.
Stages repeat some normalization/coverage independently, so their
medians cannot be summed to estimate unified latency. No new cache
or index was introduced.

Later iPhone verification should measure release latency, snapshot
refresh, memory and interactive cancellation/debounce requirements.
Evaluate prepared token/key buckets with representative synthetic
large address books while measuring build cost and RSS. The existing
opt-in fuzzy preparation was evaluated in Phase 5A; phonetic/transliteration
key preparation remains a separate prospective optimization.

## 11. Known limitations and recommended next step

- The selected policy improves full-list typing accuracy, but
  insertions/deletions/substitutions/transpositions can point to
  different people. Older Anurada, Kulkarny and Trivedy regress because
  a shorter spelling ranks first. Generic lexical ties also move an
  intended spelling down (Rahel).
- Strong exact matches are protected; Dharmendra/Dharmender competing
  identities remain unresolved at rank one.
- Absolute fresh performance is low in the difficult challenge
  (48.21% combined Top-1, 24.28% combined precision, 34.62% primary
  precision). Typing primary precision declines and the transposition
  prefix conflicts still lead with the wrong identity.
- Primary abstention produces only 29.03% held-out recall; additional
  candidates remain essential for discovery.
- Manual synthetic samples have dense similar-name competitors and
  excess trailing-character cases by construction. These are not
  population estimates. Literal token separation cannot prove
  linguistic independence from all historic families.
- Approximate eligibility remains single Latin tokens and finite
  orthographic rules. Direct/cross-script multiword search remains
  available. Ranking cannot repair retrieval misses.
- macOS CLT verification only. Full iOS builds, simulator/device
  performance, Contacts integration, SwiftUI and launch readiness
  remain pending.

**Recommended next development task:** after engineering review, evaluate
the partial-versus-transposition conflict and primary/additional
presentation contract using broader, independent synthetic autocomplete
and typo scenarios. Define acceptable primary abstention and
false-positive trade-offs with the product owner. Preserve exact
priority and complete candidate recall. Approval is required to accept
Phase 5B's measured trade-offs, commit the reviewed changes and start
the next phase.

## 12. Git and scope verification

Branch `main` remains at `c005ed53bcf21807e45e4faa9f93f8c0757db327`.
Production change is limited to SearchRanker, with the isolated
evaluator, fixture generator/data, focused test suite, numeric report
and evaluation/project documentation added or updated. Existing public
matcher APIs and test cases remain present. Tracked and new-file
whitespace checks passed. No dependency installation, personal-contact
access, Contacts Framework, SwiftUI, cloud service, LLM, remote Git
write or destructive Git action. No commit or push; Phase 5B is stopped
at engineering review.

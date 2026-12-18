# Phase 3A research protocol

The labels in the two generated JSON fixtures are established by the written
synthetic identity intent before selecting an encoder. All other contact IDs
are negative, including different identities whose spellings could represent
the same sound. Short Latin queries stay in the scoring population even when
one or more algorithms abstain. Empty, multiword and unsupported-script
controls are separate. The development set includes requested examples and
earlier name families; the fresh held-out partition has disjoint declared
family tokens and no exact token overlap with any earlier fuzzy dataset
contact or Latin query. The generator has fixed seeds and no external data.
Both partitions are saved before preliminary scoring; only development is
used for selecting rules.

## Linguistic motivation and candidate approaches

The U.S. National Archives' Soundex guide describes an English-oriented
surname indexing method using the initial letter followed by three consonant
class digits, padding and truncation. Vowels and several consonants are
omitted. This can miss initial-letter alternatives such as Vikram/Wikram,
and can conflate unrelated names through grouping and truncation.
Use standard Soundex, with the same minimum four normalized token
characters as the proposed approach, as an evaluation-only baseline.
[National Archives Soundex guide](https://www.archives.gov/research/census/soundex).

The Library of Congress distinguishes diacritic-based technical South Asian
Romanization from varied conventional spelling, including doubled vowels.
The Hindi ALA-LC table distinguishes vowel lengths, consonant aspiration,
and dental/retroflex forms. These distinguish sounds; ordinary Latin name
spellings and the existing accent-folding search normalization can obscure
them. [Romanization guide](https://guides.loc.gov/south-asian-collection/romanization-and-search-strategies),
[Hindi table](https://www.loc.gov/catdir/cpso/romanization/hindi.pdf).
The UN geographical-name working group also documents vowel and aspirated
consonant distinctions and mentions v/w alternate conventions.
[Hindi Romanization report](https://arhiiv.eki.ee/wgrs/v2_2/rom1_hi.htm).

These sources motivate a small spelling-equivalence experiment, not an
attempt to infer phonemes, pronounce every language, or implement cross-script
transliteration. A matching key provides candidate evidence only.

## Preliminary strategies and acceptance criteria

All candidate-key experiments require a single Latin token of at least four
normalized characters and an encoded key of at least four characters (Soundex
always returns four). For this ASCII fixture, normalize with lowercase and
trim; exact/partial coverage uses contiguous substrings of the complete
normalized display name, including any record sharing the same identifier.

1. Length-only: runs of at least two identical a, e, i, o, u characters map
   to a, i, i, u, u respectively. Preserve other vowels and all consonants.
2. Conservative: length-only plus w → v in any position and terminal ay → ai.
   Preserve single e and o, other vowel qualities, all remaining consonants,
   h in aspirated digraphs, sh versus s, and doubled consonants.
3. Broad stress comparison: conservative plus single e → i and o → u,
   removal of h after k/g/c/j/t/d/p/b/s, and collapse adjacent repeated
   characters. These mergers are intentionally examined for false collisions.

The reference OSA scorer for preliminary development work uses an independent
unbounded matrix and the existing Latin budget (disabled below 5, one edit
at 5–7, two at 8+). This reference provides a check of incremental recovery.
Production OSA results will be compared in the final Swift evaluator.

The gate for a production candidate generator is development precision of
at least 65%, greater precision than Soundex, five or more additional
relevant query/ID pairs beyond OSA, more additional relevant pairs than
additional false positives, and zero admissions of the explicitly named
hard negatives in the preserved-distinction probes. Among passing candidates,
choose the one with the largest incremental relevant recovery, then higher
precision. These are exploratory engineering gates for synthetic candidate
retrieval; final search ranking and product-wide approval require broader
independent judgments. If no strategy passes, stop rather than implement it.

The collision statistic counts distinct normalized stored tokens that
encode into the same key. Report colliding pairs divided by all unordered
pairs of encoded distinct tokens, and the fraction of distinct tokens in
multi-token buckets. Repeated identical surnames/first names are excluded
from distinct-token collision counts. Identity-level false positives and
incremental OSA errors are measured separately by written query intent.

## Frozen selection (before implementing the encoder)

Development-only preliminary results selected the conservative key. Source
metrics are in `.build/phase3a/preliminary.json`.

| Strategy | Precision | Recall | Extra TP over OSA | Extra FP over OSA | Distinction violations |
|---|---:|---:|---:|---:|---:|
| Soundex | 10.42% | 71.05% | 17 | 188 | 3 |
| Length-only | 84.00% | 55.26% | 16 | 3 | 0 |
| Conservative | 89.19% | 86.84% | 19 | 3 | 0 |
| Broad | 50.79% | 84.21% | 18 | 18 | 3 |

The conservative key satisfies every frozen gate and retrieves more relevant
pairs beyond OSA than the other passing strategy. It creates three colliding
distinct-token pairs (0.04498%), the same as length-only; broad creates 22
(0.36036%), and Soundex creates 84 (1.21686%). Freeze conservative rules,
including the minimum four-character input/key and preservation of aspiration.
The held-out data will be scored once using the selected production algorithm.

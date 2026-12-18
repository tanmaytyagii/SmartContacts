# Phase 4A: Cross-script name retrieval research protocol

The fixtures are generated from explicitly labeled fictional lookup
intentions before selecting any algorithm. Separate development and fresh
held-out declared name-family/token sets are enforced. They include target
cross-script identities, some group lookups that also intend direct
same-script IDs, standalone direct controls, distinct near-name identities,
absent intents, mixed-script names and multiword searches. All other IDs
are negative. CrossExpectedIDs identifies the intended cross-script
supplement. The held-out fixture is reserved until the strategy is fixed.

## Foundation and orthographic research

Apple's [StringTransform.toLatin](https://developer.apple.com/documentation/foundation/stringtransform/tolatin)
uses a native script-to-Latin transform, and
[ICU's transforms documentation](https://unicode-org.github.io/icu/userguide/transforms/general/)
describes Indic Romanization based on ISO 15919. These are character
transliterations; they do not implement all pronunciation conventions of a
particular language. The [Unicode Devanagari specification](https://www.unicode.org/versions/Unicode16.0.0/core-spec/chapter-12/)
and [Indic technical overview](https://www.unicode.org/notes/tn10/indic-overview-2.pdf)
distinguish independent/dependent vowels, inherent vowels, virama and nukta.
[Narasimhan, Sproat and Kiraz's Hindi schwa research](https://www.mpi.nl/publications/item59025/schwa-deletion-hindi-text-to-speech-synthesis)
describes pronunciation-dependent omission of inherent vowels. A general
schwa predictor is outside the initial lexical retrieval scope.

Probe the actual macOS Foundation transforms using the provided Swift script.
A generic native transform followed by the existing Latin accent-folding
normalization produces keys including rahula, amita, puja, sivama, krsna and
sarma. These miss informal spellings Rahul, Amit, Pooja, Shivam, Krishna and
Sharma; folding long-vowel marks also makes राम and रम both rama.
An orthographic scalar parser can retain the source's explicit vowel,
halant, nukta and nasal evidence and selectively generate informal aliases.
Compared with full reverse transliteration, one Latin key domain avoids
inventing a Devanagari spelling for an underspecified Latin string.

## Predeclared development experiments

Native is Foundation Devanagari-Latin plus Latin normalization; Latin tokens
themselves use the existing normalization. Explicitly gated supported
single-script tokens only. All experiments align contiguous whole-token
windows, require a cross-script aligned pair, and exclude already covered
direct exact/partial IDs. Same-script aligned pairs require normalized
token equality.

The custom character mapping uses ordinary Hindi consonants and dependent
or independent vowels. In the written Latin key, long a/i/u are aa/ee/oo;
e, ai, o, au remain distinct. Vocalic r is ri. ch/chh, sh/s and
aspirated consonants retain their explicit spelling. The ordinary dental
and retroflex consonants have the same informal ASCII letters; the original
normalized Devanagari token still distinguishes them. Common visible
nuktas q, z, f, r, rh, x are separate from plain k, j, ph, d, dh, kh where
applicable. Unsupported nukta combinations (including ghain) abstain.
Virama removes the inherent a; optional ZWJ/ZWNJ is accepted only in a
virama-linked consonant context. ज्ञ uses the conventional gy spelling,
क्ष parses as ksh, त्र as tr. Anusvara/chandrabindu use m before labials
and n otherwise; visarga uses h. Only supported orthographic sequences
can produce keys.

- Literal: use the written key, with all inherent vowels retained.
- Bounded: literal plus optional final inherent-a omission (when there
  is another vowel), and all independent masks of explicit aa/ee/oo
  length spelling (aa→a, ee→i, oo→u). The input itself and explicit vowels
  are preserved. Result is at most 16 keys per token. No general Latin
  phonetic or edit-distance expansion is included.
- Medial stress extension: bounded plus deletion of the rightmost
  eligible single medial inherent a before a consonant with an explicit
  vowel, only after another vowel. It can increase candidate count; this
  research-only alternative has a maximum of 32 keys per token.

Score crossExpectedIDs, not the entire direct-plus-cross intention, for
preselection. A strategy must deliver at least 70% precision over eligible
development queries, recover at least 70% of the intended cross-script
pairs, and retrieve all nine required name pairs in both directions using
the same rules. It must preserve source-script normalization, aspiration
and explicit nukta distinctions; the inherent-vowel aliases are evaluated
separately from written keys. Prefer bounded if it qualifies. The medial
extension is considered only if it adds at least five relevant pairs,
adds fewer false positives than relevant pairs, and maintains the
precision gate. This conservative threshold prevents introducing a
pronunciation heuristic for marginal gains on the challenge set. If no
strategy qualifies, do not implement a production matcher.

The held-out labels are frozen and its scores are withheld until the
selected production rules are verified on development. The evaluation
reports both complete intent and cross-stage quality, with mixed queries
and controls separated. No hardcoded name dictionary or external
runtime service is used.

## Frozen selection

| Strategy | Cross precision | Cross recall | TP | FP | FN | Required pairs (both ways) |
|---|---:|---:|---:|---:|---:|---:|
| Native Foundation + accent folding | 50.00% | 15.63% | 10 | 10 | 54 | 2/9 |
| Literal scalar mapping | 62.50% | 15.63% | 10 | 6 | 54 | 2/9 |
| Bounded final/length aliases | 68.75% | 85.94% | 55 | 25 | 9 | 9/9 |
| **Bounded + single medial omission** | **70.59%** | **93.75%** | **60** | **25** | **4** | **9/9** |

The bounded final/length strategy misses the precision gate. Adding the
single rightmost medial inherent-vowel omission meets the predeclared
thresholds, recovering five additional relevant pairs with zero additional
false positives on development. All nine required pairs work in both
directions. This selects the bounded medial strategy with up to 32 keys
per token; precision is close to the exploratory minimum, so broad
consonant mergers, general schwa prediction and edit/phonetic expansion
remain excluded. Common spellings such as Singh and Verma may still fall
outside the small rules. Both mixed development queries are expected
misses because Verma/वर्मा requires an additional single-vowel substitution.
The production rules are frozen here before writing tests or implementing
the engine. The held-out set will be scored only after development
reproduction.

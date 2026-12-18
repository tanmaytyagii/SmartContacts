# Phase 4A Hindi–English transliteration evaluation

The production engine and matcher are in
`Sources/SmartContactsCore/TransliterationEngine.swift` and
`Sources/SmartContactsCore/TransliterationMatcher.swift`. The existing
FuzzyPrecision executable provides local research commands, using the same
ranking metrics as prior phases. No external packages or services are used
at runtime.

[ResearchPlan.md](ResearchPlan.md) records the label freeze, official
research references, preselection gates, native Foundation comparison and
frozen selected strategy. [Phase4AResults.md](Phase4AResults.md) contains
the full technical report, and [Phase4AMetrics.json](Phase4AMetrics.json)
preserves exact scores, incremental identities, ambiguous token pairs and
benchmark observations.

## Reproduce synthetic datasets and development exploration

From the package root, use the existing local toolchain in zsh or Bash.

```sh
set -e
out="$PWD/.build/phase4a"
mkdir -p "$PWD/.build/module-cache" "$out/regenerated" "$out/quality" "$out/benchmarks-scoped"
python3 Evaluation/TransliterationPrecision/Datasets/generate.py --output "$out/regenerated"
cmp Evaluation/TransliterationPrecision/Datasets/development.json "$out/regenerated/development.json"
cmp Evaluation/TransliterationPrecision/Datasets/held-out.json "$out/regenerated/held-out.json"

/usr/bin/swift -module-cache-path "$PWD/.build/module-cache" \
  Evaluation/TransliterationPrecision/Datasets/NativeProbe.swift \
  Evaluation/TransliterationPrecision/Datasets/development.json "$out/native-development-keys.json"
python3 Evaluation/TransliterationPrecision/Datasets/preliminary.py \
  "$out/native-development-keys.json" "$out/preliminary.json"
```

Example local raw Foundation probe, separate from the production engine:

```sh
/usr/bin/swift -module-cache-path "$PWD/.build/module-cache" -e \
'import Foundation; for s in ["धर्मेंद्र","राहुल","अमित","पूजा","शिवम","कृष्ण","शर्मा","राम","रम","क़मर","क्ष"] { print(s, s.applyingTransform(.toLatin, reverse: false) ?? "<nil>", s.applyingTransform(StringTransform("Devanagari-Latin"), reverse: false) ?? "<nil>") }'
```

The fixtures document synthetic lookup intent and distinct contact IDs
before scoring. `expectedIDs` reflects the complete lookup, and
`crossExpectedIDs` is its explicitly intended cross-script supplement.
A group lookup may intend both a direct and a cross-script identity; an
identity elsewhere with the same name can be a labeled negative.
Contiguous multiword and mixed-token cases, direct controls, near-name
absent identities and unsupported inputs are included. The Python
preliminary program loads only the development fixture and implements a
separate scalar-rule reference. All rules are fixed before held-out
evaluation.

## Quality and benchmark commands

```sh
set -e
run_dir="$PWD/.build/fuzzy-precision"
out="$PWD/.build/phase4a"
mkdir -p "$run_dir/module-cache" "$out/quality" "$out/benchmarks-scoped"

env SWIFTPM_MODULECACHE_OVERRIDE="$run_dir/module-cache" /usr/bin/swift build -c release \
  --package-path "$PWD/Evaluation/FuzzyPrecision" \
  --scratch-path "$run_dir/build" \
  --cache-path "$run_dir/cache" \
  --config-path "$run_dir/config" \
  --security-path "$run_dir/security"

binary="$run_dir/build/release/FuzzyPrecision"
"$binary" transliteration Evaluation/TransliterationPrecision/Datasets/development.json "$out/quality/development.json"
# After verifying the frozen development result:
"$binary" transliteration Evaluation/TransliterationPrecision/Datasets/held-out.json "$out/quality/held-out.json"

for size in 100 1000 10000; do
  for mode in exact existing native proposed cached combined nativeEncoding proposedEncoding; do
    "$binary" transliterationBenchmark Evaluation/TransliterationPrecision/Datasets/development.json \
      "$size" "$mode" "$out/benchmarks-scoped/$size-$mode.json"
  done
done
```

Five quality policies are A exact/partial, B existing raw OSA plus phonetic
union, C native Foundation Devanagari-Latin plus Latin normalization with
the same cross-script window rules, D production transliteration, and E
offline ordered union of A, B and D with evidence retention. The evaluation
uses the same full-intent labels for all five policies, plus a separate
cross-only view for the intended cross-script supplement. E is an ordered
candidate union, pending relevance ranking. Precision and recall pool
query/ID pairs; top-1 and macro recall@5 are measured on answerable
queries, and precision@5 uses five slots including empty slots. Rejection
is measured over empty expectations. Results are grouped by query
direction and mixed/control cases, with additional relevant identities
and false positives measured against the union of A and B.

Cross-script lexical collision rate counts distinct Latin–Devanagari stored
token pairs with any identical key, divided by all pairs of eligible
distinct tokens across those scripts. It includes correct spelling
equivalences. Ambiguous tokens map to multiple distinct tokens of the
other script; identity-level false positives are measured through the
written labels, separately from these lexical counts.

The benchmark uses identical synthetic populations, a fixed 12-query
workload in both directions, two warm-up rounds and five measured rounds
(60 search latency samples). Each configuration runs in its own release
process. Encoding-only modes time the whole normalized corpus per round
and include each exposed encoder's normalizing/representation conversion
cost. The native and prepared comparison prototypes keep their own
normalized names as part of their preparation cost. Snapshot preparation,
median and nearest-rank p95 search latency, candidate counts, process peak
RSS and high-water increase are recorded. The corrected measurements use
a scoped autorelease pool per query and per encoding batch, including
pool drainage in elapsed time, to avoid Foundation transient objects
accumulating across the entire command-line workload.

The prepared-key prototype uses the public production encoder and verifies
complete result/evidence equality against the production matcher for every
fixture and benchmark query. The optional cache remains evaluation-only.

## Debug and release regression commands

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
  for configuration in debug release; do
    env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift build \
      -c "$configuration" "${swiftpm_paths[@]}"
    env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift test \
      -c "$configuration" "${swiftpm_paths[@]}" --disable-xctest --enable-swift-testing \
      -Xswiftc -F -Xswiftc "$clt_developer/Frameworks" \
      -Xlinker -rpath -Xlinker "$clt_developer/Frameworks" \
      -Xlinker -rpath -Xlinker "$clt_developer/usr/lib"
  done
)
```

All previous and new test cases are Swift Testing tests. The documented
Command Line Tools configuration executes the complete suite. Full Xcode,
XCTest, iOS SDK, simulator and real-device verification remain pending.

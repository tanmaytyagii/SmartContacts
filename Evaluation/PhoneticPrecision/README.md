# Phase 3A phonetic precision research

The production key is implemented in `Sources/SmartContactsCore/PhoneticEncoder.swift`,
with independent token-level candidate retrieval in `PhoneticMatcher.swift`.
The existing local FuzzyPrecision executable hosts the offline comparison
and benchmarks by reusing its fixture, ranking metrics and synthetic workload
helpers. No external packages, contact data, or services are needed at runtime.

[ResearchPlan.md](ResearchPlan.md) records the preselection criteria, published
linguistic/Soundex references, frozen strategy and development-only exploration.
[Phase3AResults.md](Phase3AResults.md) records the full quality and performance
results and [Phase3AMetrics.json](Phase3AMetrics.json) carries exact metrics,
collision buckets and incremental candidate evidence.

## Reproduce the labeled datasets and preliminary selection

From the SmartContacts package root:

```sh
set -e
out="$PWD/.build/phase3a"
mkdir -p "$out/regenerated" "$out/quality" "$out/benchmarks"
python3 Evaluation/PhoneticPrecision/Datasets/generate.py --output "$out/regenerated"
cmp Evaluation/PhoneticPrecision/Datasets/development.json "$out/regenerated/development.json"
cmp Evaluation/PhoneticPrecision/Datasets/held-out.json "$out/regenerated/held-out.json"
python3 Evaluation/PhoneticPrecision/Datasets/preliminary.py "$out/preliminary.json"
```

The generator defines explicit synthetic identity labels, near-but-unrelated
identities and absent queries before any scoring. The partitions use distinct
declared family tokens and background rosters. Fresh held-out tokens are
checked against all previously evaluated fuzzy contact tokens and Latin
queries. Short Latin probes remain eligible in metrics even if an algorithm
abstains. Exact/partial controls have empty fuzzy expectations. Unsupported
scripts, empty and multiword inputs are separately scored. The preliminary
script uses only the development fixture and an independent full-matrix OSA
reference over these ASCII inputs.

## Quality and benchmark commands

```sh
set -e
run_dir="$PWD/.build/fuzzy-precision"
out="$PWD/.build/phase3a"
mkdir -p "$run_dir/module-cache" "$out/quality" "$out/benchmarks"

env SWIFTPM_MODULECACHE_OVERRIDE="$run_dir/module-cache" /usr/bin/swift build -c release \
  --package-path "$PWD/Evaluation/FuzzyPrecision" \
  --scratch-path "$run_dir/build" \
  --cache-path "$run_dir/cache" \
  --config-path "$run_dir/config" \
  --security-path "$run_dir/security"

binary="$run_dir/build/release/FuzzyPrecision"
"$binary" phonetic Evaluation/PhoneticPrecision/Datasets/development.json "$out/quality/development.json"
# Run the frozen, already selected production strategy on the fresh holdout.
"$binary" phonetic Evaluation/PhoneticPrecision/Datasets/held-out.json "$out/quality/held-out.json"

for size in 100 1000 10000; do
  for mode in levenshtein osa soundex phonetic cachedPhonetic combined encoding; do
    "$binary" phoneticBenchmark Evaluation/PhoneticPrecision/Datasets/development.json \
      "$size" "$mode" "$out/benchmarks/$size-$mode.json"
  done
done
```

The five quality policies are existing Levenshtein, existing raw OSA,
traditional American Soundex with a four-character input gate, conservative
production phonetic keys, and an evaluation-only ordered union of OSA then
unseen phonetic identifiers. Overlapping IDs carry both OSA and phonetic
evidence. The union is a measurement of additional retrieval, with no
production cross-stage ranking implementation.

Metrics use micro precision/recall over query/contact pairs, top-1 on
answerable queries, five-slot precision@5 (including empty slots), macro
recall@5 on answerable queries and rejection across empty fuzzy expectations.
Key collisions count pairs of different normalized stored tokens sharing
a key, divided by all unordered pairs of encoded distinct tokens. Identical
tokens shared by unrelated contact records are excluded from that lexical
collision rate and can still produce query-level false positives.

All search benchmarks use the same plain index (normalized names), synthetic
contacts and 12-query stream, two warm-up rounds and five measured rounds
(60 per-query samples). Cached Soundex and key-bucket phonetic experiments
add their explicitly timed key preparation; the latter is evaluation-only.
The cached prototype is checked against production results for all fixture
queries and benchmark queries. The encoding-only workload times five rounds
over all normalized tokens (after two warm-ups) using the public encoder,
including its normalization call. Its median and p95 describe the batch,
and median microseconds per token is batch median divided by token count.
RSS is process peak high-water including runtime and temporary allocations,
with an increase since before snapshot preparation. Each configuration is
a separate release process.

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

The available Command Line Tools runner executes every Swift Testing case.
The iOS SDK, full Xcode, XCTest, simulator and device checks remain pending.

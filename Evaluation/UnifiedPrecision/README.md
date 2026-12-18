# Phase 5A unified search evaluation

[Research protocol and freeze](ResearchPlan.md) · [Engineering results](Phase5AResults.md) · [Machine-readable results](Phase5AMetrics.json)

The two synthetic partitions each contain 400 records and 104 queries.
Their query intentions and hard negatives preceded implementation. Generate
into a separate output directory to verify both fixture files.

```sh
out="$PWD/.build/phase5a"
mkdir -p "$out/regenerated" "$out/quality" "$out/regression" "$out/benchmarks"
python3 Evaluation/UnifiedPrecision/Datasets/generate.py --output "$out/regenerated"
cmp Evaluation/UnifiedPrecision/Datasets/development.json "$out/regenerated/development.json"
cmp Evaluation/UnifiedPrecision/Datasets/held-out.json "$out/regenerated/held-out.json"
```

Use a release build of the existing offline evaluation executable from
the package root. The paths below are local to the checkout.

```sh
run_dir="$PWD/.build/fuzzy-precision"
env SWIFTPM_MODULECACHE_OVERRIDE="$run_dir/module-cache" /usr/bin/swift build -c release \
  --package-path "$PWD/Evaluation/FuzzyPrecision" \
  --scratch-path "$run_dir/build" \
  --cache-path "$run_dir/cache" \
  --config-path "$run_dir/config" \
  --security-path "$run_dir/security"
binary="$run_dir/build/release/FuzzyPrecision"
"$binary" unified Evaluation/UnifiedPrecision/Datasets/development.json "$out/quality/development.json"
# Reproduce the already-frozen evaluation.
"$binary" unified Evaluation/UnifiedPrecision/Datasets/held-out.json "$out/quality/held-out.json"
```

A is exact/partial only, B is the Phase 4A ordered stage union,
C is basic match-category ranking, and D is the frozen SearchRanker.
Every D candidate remains reachable through primary or additional.
The evaluator checks B's exact ordered union and each returned evidence
value against the standalone APIs, verifies OSA contains all Levenshtein
IDs, and verifies equivalent B/C/D membership. Every query is reported
with its rankings, evidence, false positives and false negatives.

Pair precision is TP/(TP+FP), recall is TP/(TP+FN), and P@5 averages
the number of relevant identities in the first five positions divided
by five, including absent-person queries. R@5 and mean reciprocal rank
average over answerable queries, with zero for a missed target; Top-1
uses the same answerable-query denominator. No-match rejection is
the proportion of queries with no labeled target that return zero results.
An undefined metric is omitted in JSON and shown as an em dash in tables.
All unlisted IDs are negative. Combined recall and primary-only recall
measure different presentation surfaces. The primary-only counts include
abstention as a missed relevant identity when the query has a target.

## Historical regressions

```sh
for split in legacy development held-out; do
  if [ "$split" = legacy ]; then
    fixture=Evaluation/FuzzyPrecision/fixtures.json
  else
    fixture="Evaluation/FuzzyPrecision/Datasets/$split.json"
  fi
  "$binary" research "$fixture" "$out/regression/fuzzy-$split.json" \
    current optimalStringAlignment conservativeAmbiguity preferredPlusAdditional
  "$binary" unified "$fixture" "$out/quality/fuzzy-$split.json"
done
for split in development held-out; do
  fixture="Evaluation/PhoneticPrecision/Datasets/$split.json"
  "$binary" phonetic "$fixture" "$out/regression/phonetic-$split.json"
  "$binary" unified "$fixture" "$out/quality/phonetic-$split.json"
  fixture="Evaluation/TransliterationPrecision/Datasets/$split.json"
  "$binary" transliteration "$fixture" "$out/regression/transliteration-$split.json"
  "$binary" unified "$fixture" "$out/quality/transliteration-$split.json"
done
```

Compare these standalone JSON files with previously generated Phase 2C,
3A and 4A reports if available. Historical fuzzy and phonetic labels
measure their stage-specific tasks. The unified results retain those
labels for longitudinal comparison; exact or cross-stage discoveries
can be labeled negative. Their results are regression observations.

## Performance

```sh
for size in 100 1000 10000; do
  for mode in unified retrieve rank exact osa phonetic transliteration preparedUnified; do
    "$binary" unifiedBenchmark Evaluation/UnifiedPrecision/Datasets/development.json \
      "$size" "$mode" "$out/benchmarks/$size-$mode.json"
  done
done
```

Each mode runs in a separate release process against the same synthetic
population and 12 repeated queries. Two warmup rounds precede five
measured rounds (60 timings). Index preparation excludes contact
construction. The rank-only mode precomputes retrieved candidate lists;
its memory includes those lists, and its separate input preparation
time is reported. Individual standalone stage measurements include
their own normalization and direct-coverage work. Unified retrieval
shares that work, so standalone medians cannot be summed to estimate
end-to-end latency. Prepared unified uses the existing optional fuzzy
token preparation. Process peak RSS includes Swift runtime, executable,
inputs and temporary allocations; its increase is relative to the
high-water mark measured before building the snapshot. These are macOS
synthetic workloads and device performance remains pending.

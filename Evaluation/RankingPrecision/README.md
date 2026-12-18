# Phase 5B ranking precision research

[Research plan and freeze](ResearchPlan.md) · [Engineering report](Phase5BResults.md) · [Numeric results](Phase5BMetrics.json)

The evaluator tests five ranking hypotheses against the Phase 5A
baseline using identical candidate membership, matching evidence and
identity labels. The production comparison asserts the combined and
primary ID order agrees with the specified experimental policy for each
query. The baseline replica was checked against the original production
ranker before any policy was implemented. The selected policy
`conservativeStructure` was selected and frozen on development data,
then confirmed on the held-out data. The production parity verification
merely reproduces that frozen report.

## Reproduce the fixtures

Run from the repository root in zsh or Bash.

```sh
out="$PWD/.build/phase5b"
mkdir -p "$out/regenerated" "$out/quality" "$out/regression" "$out/benchmarks"
python3 Evaluation/RankingPrecision/Datasets/generate.py --output "$out/regenerated"
cmp Evaluation/RankingPrecision/Datasets/development.json "$out/regenerated/development.json"
cmp Evaluation/RankingPrecision/Datasets/held-out.json "$out/regenerated/held-out.json"
```

Both splits contain 523 records, including 350 distractor combinations.
The 116 queries include 56 answerable (24 typing and eight transpositions),
56 absent-person challenges and four controls. Each relevant identity
is explicitly labeled and every unlisted ID is regarded as negative.
The splits have disjoint literal contact and eligible query tokens.
Some commonly used name tokens appear in earlier research fixtures.
These are new query/identity scenarios, with no claim of complete
independence from every historical name family.

## Evaluate all frozen policies

```sh
run_dir="$PWD/.build/fuzzy-precision"
env SWIFTPM_MODULECACHE_OVERRIDE="$run_dir/module-cache" /usr/bin/swift build -c release \
  --package-path "$PWD/Evaluation/FuzzyPrecision" \
  --scratch-path "$run_dir/build" \
  --cache-path "$run_dir/cache" \
  --config-path "$run_dir/config" \
  --security-path "$run_dir/security"
binary="$run_dir/build/release/FuzzyPrecision"
for split in development held-out; do
  "$binary" ranking "Evaluation/RankingPrecision/Datasets/$split.json" \
    "$out/quality/$split.json" conservativeStructure
  "$binary" ranking "Evaluation/UnifiedPrecision/Datasets/$split.json" \
    "$out/quality/unified-$split.json" conservativeStructure
done
for split in legacy development held-out; do
  if [ "$split" = legacy ]; then
    fixture=Evaluation/FuzzyPrecision/fixtures.json
  else
    fixture="Evaluation/FuzzyPrecision/Datasets/$split.json"
  fi
  "$binary" ranking "$fixture" "$out/quality/fuzzy-$split.json" conservativeStructure
  "$binary" research "$fixture" "$out/regression/fuzzy-$split.json" \
    current optimalStringAlignment conservativeAmbiguity preferredPlusAdditional
done
for split in development held-out; do
  fixture="Evaluation/PhoneticPrecision/Datasets/$split.json"
  "$binary" ranking "$fixture" "$out/quality/phonetic-$split.json" conservativeStructure
  "$binary" phonetic "$fixture" "$out/regression/phonetic-$split.json"
  fixture="Evaluation/TransliterationPrecision/Datasets/$split.json"
  "$binary" ranking "$fixture" "$out/quality/transliteration-$split.json" conservativeStructure
  "$binary" transliteration "$fixture" "$out/regression/transliteration-$split.json"
done
```

Each ranking JSON contains combined and primary metrics for all six
policies, including per-category breakdowns, counts of improved/worsened
first relevant ranks, counts of gained/lost Top-1 results, and per-query
rankings, evidence, false positives and false negatives. Query-relative
similarity and independently computed Levenshtein distance are available
for analysis of existing OSA hits. The production engine performs neither
extra distance calculation nor additional candidate retrieval.

Precision/recall use identity pairs, P@5 uses five slots for every query,
R@5 and MRR use answerable queries, and absent-person rejection uses the
queries with no labeled target. Improved/worsened compares the first
relevant position against the Phase 5A policy on answerable queries.
Report counts for primary alone and combined; when no primary exists,
the combined results still contain every retrieved identity. Legacy,
fuzzy, phonetic and transliteration fixtures retain their original labels.
The historical fuzzy/phonetic stage-specific labels can mark valid direct
matches as negatives.

## Reproduce the baseline executable and benchmark

The Phase 5A checkpoint was built before the ranking changes and its
executable retained locally under `.build/phase5b/baseline/FuzzyPrecision`.
To recreate that executable without switching the working tree, extract
the original committed tree to a new, empty generated build directory.

```sh
baseline_root="$out/reproduce-checkpoint"
mkdir -p "$baseline_root"
git archive c005ed53bcf21807e45e4faa9f93f8c0757db327 | tar -xf - -C "$baseline_root"
baseline_run="$out/reproduce-checkpoint-build"
mkdir -p "$baseline_run/module-cache"
env SWIFTPM_MODULECACHE_OVERRIDE="$baseline_run/module-cache" /usr/bin/swift build -c release \
  --package-path "$baseline_root/Evaluation/FuzzyPrecision" \
  --scratch-path "$baseline_run/build" \
  --cache-path "$baseline_run/cache" \
  --config-path "$baseline_run/config" \
  --security-path "$baseline_run/security"
baseline="$baseline_run/build/release/FuzzyPrecision"
for split in development held-out; do
  "$baseline" unified "Evaluation/UnifiedPrecision/Datasets/$split.json" "$out/regression/phase5a-$split.json"
done
fixture=Evaluation/UnifiedPrecision/Datasets/development.json
for size in 100 1000 10000; do
  for mode in unified rank; do
    "$baseline" unifiedBenchmark "$fixture" "$size" "$mode" "$out/benchmarks/baseline-$size-$mode.json"
    "$binary" unifiedBenchmark "$fixture" "$size" "$mode" "$out/benchmarks/selected-$size-$mode.json"
  done
done
for mode in retrieve exact osa phonetic transliteration; do
  "$binary" unifiedBenchmark "$fixture" 10000 "$mode" "$out/benchmarks/selected-10000-$mode.json"
done
```

The benchmark reuses the Phase 5A synthetic workload (12 repeated
queries, two warmups and five measured rounds, separate release
processes). Rank-only time has precomputed candidate arrays. The
standalone matching-stage measurements include their own normalization
and coverage checks, making their medians unsuitable for direct
summation. Process peak RSS includes runtime and fixture allocations.

Root package debug/release build and test commands appear in the
[project README](../../README.md).

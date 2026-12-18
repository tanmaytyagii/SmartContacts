# Fuzzy precision evaluation

This local evaluation calls the production `FuzzyMatcher` against one immutable synthetic contact snapshot. The fixture contains invented display names and unique contact identifiers, including two records with the same display name. The queries deliberately include closely spelled unrelated names, so the rates describe this challenge set.

## Judgments

Each query has a written intent, an explicit `expectedIDs` list for relevant fuzzy-stage results, and a separate `hardNegativeIDs` list of hand-selected distractors. Every other identifier in the fixed contact set is also labeled negative for that query. The JSON report materializes the full negative list. Named distractors can fall inside or outside the threshold. The report includes their closest whole-token reference distance so reviewers can identify the distance-one and distance-two cases.

The expected IDs used for scoring were chosen before running the matcher. The labels describe an invented lookup intent. They include plausible spelling variants that the configured budget may miss. Existing exact or partial controls can have an empty fuzzy expectation because that stage already serves their intent. A separate diagnostic checks whether any missed labeled ID was covered by the exact/partial stage. The evaluator scores fuzzy results alone.

## Scoring

- Primary scores use the eligible Latin queries. Short, empty, punctuation-only and multiword controls are reported separately as policy gates and included in an additional workflow summary. Unsupported and mixed-script controls have their own summary and are excluded from both Latin summaries.
- The confusion matrix scores each query/contact-ID pair once. A relevant returned ID is a true positive. A relevant omitted ID is a false negative. The negative pairs are split into false positives and true negatives according to whether their IDs were returned.
- Micro rates pool the counts. Macro precision averages per-query precision over queries that returned at least one result. Macro recall averages over queries with relevant IDs. Macro false-positive rate averages each query’s false positives divided by its negative labels. A ratio with a zero denominator is undefined.
- Top-1 accuracy uses queries with at least one relevant ID and counts a hit when the first returned ID is relevant. No-match rejection uses queries with empty positive labels and counts a hit when the output is empty. The report also includes first-result-or-correct-abstention accuracy across all queries in each group.
- The reported distances are checked with an independent unbounded Levenshtein calculation. The false-positive audit groups by normalized query character count and edit distance. Each row identifies the returned contact and its matching token.

## Policy comparisons

The evaluator replays two policies by filtering the current ordered output. `capAtOne` retains distance-one results. `uniqueDistanceTwoToken` keeps distance-one results when present. In their absence it keeps distance-two results only when they share a single normalized token, preserving distinct IDs in that group. Both policies can be simulated by filtering because they only narrow the current budgets. The production matcher and thresholds stay as committed.

## Run locally

Run from the SmartContacts package root in zsh or Bash. All SwiftPM caches are local to the checkout.

```sh
run_dir="$PWD/.build/fuzzy-precision"
output_dir="$PWD/.build/fuzzy-precision/reports"
mkdir -p "$run_dir/module-cache" "$output_dir"
env SWIFTPM_MODULECACHE_OVERRIDE="$run_dir/module-cache" /usr/bin/swift run -c release \
  --package-path "$PWD/Evaluation/FuzzyPrecision" \
  --scratch-path "$run_dir/build" \
  --cache-path "$run_dir/cache" \
  --config-path "$run_dir/config" \
  --security-path "$run_dir/security" \
  FuzzyPrecision "$PWD/Evaluation/FuzzyPrecision/fixtures.json" \
  "$output_dir/fuzzy-precision-report.json" "$output_dir/fuzzy-precision-false-positives.txt"
```

Run the main package’s Swift Testing suite for the isolated threshold and edit-operation checks.

## Phase 2B research protocol

The following protocol fixes the policy definitions and selection rules before scoring
the expanded development fixtures. The held-out fixture is only scored after a
candidate has been recorded. Legacy challenge cases are development diagnostics,
including the required Dharmendra to Dharmender lookup.

- A (current) uses the committed production matcher.
- B (capAtOne) and C (uniqueDistanceTwoToken) use the existing output filters.
- D (normalizedSimilarity) filters production results by
  `1 - distance / max(query length, token length) >= 0.80`, ordering by this
  similarity and preserving production order in ties. Production's best token
  per identifier is retained.
- E (optimalStringAlignment) supports an adjacent transposition at cost one.
  It uses the current Latin token gates, length budgets and exact/partial
  exclusion, computes the restricted Damerau-Levenshtein distance and ranks
  by distance, normalized name, identifier and matched token.
- F (conservativeAmbiguity) applies the D similarity rule to E candidates.
  It abstains when a 5–7 character query has multiple distinct winning tokens
  or a two-edit-only result group contains multiple distinct tokens. Multiple
  records sharing a single token remain eligible.

Selection uses only the expanded development eligible queries, legacy
Dharmendra case and development-derived performance workload. A replacement
must increase precision by at least two percentage points, lose at most five
points of recall and two points of top-1 accuracy, maintain no-match rejection,
and preserve the intended Dharmendra result on the legacy challenge. Its
10,000-contact p95 may be up to twice the current policy's p95 for this
experimental run. Among qualifying policies select the highest precision,
breaking ties by recall. If none qualify, retain A. After freezing the
selection, compare it with A on the held-out eligible queries without tuning.
A substantial held-out regression warrants retaining A pending further study.

These margins are research decision rules, pending product-level acceptance
criteria. All policy definitions and the production matcher stay fixed through
held-out evaluation.

### Frozen candidate selection

After scoring the development and legacy datasets and running the release
benchmarks, the selected candidate is F, `conservativeAmbiguity`. It improves
development precision by 14.72 percentage points (64.00% to 78.72%), recall by
2.39 points (86.23% to 88.62%), top-1 by 6.15 points (83.08% to 89.23%), and
no-match rejection by 27.78 points (16.67% to 44.44%). It retrieves the
Dharmender identity in legacy q09 and its 10,000-contact p95 is 16.28 ms
versus 56.08 ms for A. The OSA prototype prepares tokens ahead of queries,
so the measured latency includes a different preparation/space trade-off.
F satisfies the frozen selection rules. The held-out comparison will run
only A and F.

## Expanded datasets and reproducibility

[Datasets/generate.py](Datasets/generate.py) defines synthetic name families,
identity-based judgments, deterministic editing operations and independent
background name rosters. It uses fixed seeds 91827 and 51041 and Python's
standard library. The included JSON files contain 307 development
contacts with 181 queries and 311 held-out contacts with 194 queries.
The generator checks that declared families and exact contact tokens do not
cross partitions and that held-out contact tokens and declared families do
not overlap the legacy challenge's contact tokens.

Each generated contact has a unique synthetic ID. Deliberate duplicate
display names carry separate IDs. A query labels those IDs that its written
lookup intent identifies. Other IDs, including nearby spellings, are negative.
Explicit group lookups can include multiple relevant IDs. A relevant token
that already contains the normalized query is covered by the exact/partial
stage and has no relevant fuzzy result for that ID. Short and non-Latin
queries are controls for the existing fuzzy scope.

Regenerate and compare the fixtures from the repository root.

```sh
python3 Evaluation/FuzzyPrecision/Datasets/generate.py --output .build/phase2b/reproducibility
cmp Evaluation/FuzzyPrecision/Datasets/development.json .build/phase2b/reproducibility/development.json
cmp Evaluation/FuzzyPrecision/Datasets/held-out.json .build/phase2b/reproducibility/held-out.json
```

### Research commands

Run the commands in sequence. The legacy fixture as committed before this
phase can be materialized from Git without modifying the worktree. The
original baseline was reproduced before editing any files. The corrected
legacy evaluation preserves every relevance judgment and every metric.

```sh
set -e
run_dir="$PWD/.build/fuzzy-precision"
out="$PWD/.build/phase2b"
mkdir -p "$run_dir/module-cache" "$out/baseline" "$out/experiments" "$out/benchmarks"

env SWIFTPM_MODULECACHE_OVERRIDE="$run_dir/module-cache" /usr/bin/swift build -c release \
  --package-path "$PWD/Evaluation/FuzzyPrecision" \
  --scratch-path "$run_dir/build" \
  --cache-path "$run_dir/cache" \
  --config-path "$run_dir/config" \
  --security-path "$run_dir/security"

binary="$run_dir/build/release/FuzzyPrecision"
git show 85434f287065effb8ebfe39efdacec3808012e94:Evaluation/FuzzyPrecision/fixtures.json \
  > "$out/baseline/original-fixtures.json"
"$binary" "$out/baseline/original-fixtures.json" "$out/baseline/report.json" "$out/baseline/false-positives.txt"
"$binary" Evaluation/FuzzyPrecision/fixtures.json "$out/experiments/corrected-baseline.json" "$out/experiments/corrected-false-positives.txt"
"$binary" research Evaluation/FuzzyPrecision/fixtures.json "$out/experiments/legacy-research.json"
"$binary" research Evaluation/FuzzyPrecision/Datasets/development.json "$out/experiments/development.json"

for size in 100 1000 10000; do
  for policy in current capAtOne uniqueDistanceTwoToken normalizedSimilarity optimalStringAlignment conservativeAmbiguity; do
    "$binary" benchmark Evaluation/FuzzyPrecision/Datasets/development.json "$size" "$policy" "$out/benchmarks/$size-$policy.json"
  done
done

# Evaluate the frozen candidate and the production baseline on held-out data.
"$binary" research Evaluation/FuzzyPrecision/Datasets/held-out.json "$out/experiments/held-out.json" current conservativeAmbiguity
```

Each research report includes the eligible, gated and unsupported-script
metrics as well as every query's ordered hits, false-positive and false-negative
IDs, and exact/partial coverage. Precision, recall and false-positive rate
pool query/ID pairs. Top-1 is measured on answerable queries. Precision@5
averages relevant results in the first five divided by five across all eligible
queries, so returning fewer candidates leaves empty slots. Recall@5 averages
the fraction of relevant IDs in the first five over answerable queries.
No-match rejection is measured over empty fuzzy expectations, including
exact/partial controls. Average candidate count includes zero-result queries.

Each benchmark runs in a separate release executable process using two
warm-up rounds and five measured rounds of the same 12-query workload (60
measurements). Latencies exclude snapshot preparation. p95 uses the nearest
rank, median averages central samples. Peak RSS is the process-wide macOS
high-water mark, including Swift runtime, datasets and temporary allocations.
The OSA experiments precompute normalized eligible tokens and character
arrays, so their search time reflects that additional memory/preparation.
The benchmark inputs include a prefix of the development fixture and
deterministically generated synthetic name combinations with distinct IDs.

### Regression commands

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
  env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift build "${swiftpm_paths[@]}"
  env SWIFTPM_MODULECACHE_OVERRIDE="$PWD/.build/module-cache" /usr/bin/swift test "${swiftpm_paths[@]}" \
    --disable-xctest --enable-swift-testing \
    -Xswiftc -F -Xswiftc "$clt_developer/Frameworks" \
    -Xlinker -rpath -Xlinker "$clt_developer/Frameworks" \
    -Xlinker -rpath -Xlinker "$clt_developer/usr/lib"
)
```

All existing tests use Swift Testing. The Command Line Tools configuration
selects this available runner. iOS builds, XCTest, simulators and device
testing remain pending full Xcode.

See [Phase2BResults.md](Phase2BResults.md) for the measured baseline,
fixture review, all policy results, benchmarks, limitations and engineering
recommendation. No production matching behavior has been changed.

## Phase 2C production OSA evaluation and matched preparation benchmarks

The Phase 2B comparisons above document the historical protocol and benchmark
results at checkpoint `9337d93e0a712c4f8eee08c96842c3055ebf31f5`.
The current evaluator calls the opt-in production OSA matcher and its separate
ambiguity assessment. The six historical policy names still work. The new
`preferredPlusAdditional` policy returns every OSA candidate with preferred
candidates first. The previously scored held-out fixture is a reused
regression dataset for Phase 2C.

### Reproduction commands

From the package root, build the evaluator in release mode and run the four
approved comparisons. A = `current`, B = `optimalStringAlignment`,
C = `conservativeAmbiguity`, D = `preferredPlusAdditional`.
The JSON reports include ordered results and false-positive and false-negative
IDs. The evaluator asserts that the B and D identifier sets match and that
C forms the prefix of D. The independent full matrix OSA oracle also
verifies the production distance across 14,641 short word pairs at budgets
0–4 before scoring.

```sh
set -e
run_dir="$PWD/.build/fuzzy-precision"
out="$PWD/.build/phase2c"
mkdir -p "$run_dir/module-cache" "$out/quality" "$out/benchmarks"

env SWIFTPM_MODULECACHE_OVERRIDE="$run_dir/module-cache" /usr/bin/swift build -c release \
  --package-path "$PWD/Evaluation/FuzzyPrecision" \
  --scratch-path "$run_dir/build" \
  --cache-path "$run_dir/cache" \
  --config-path "$run_dir/config" \
  --security-path "$run_dir/security"

binary="$run_dir/build/release/FuzzyPrecision"
for split in legacy development held-out; do
  if [ "$split" = legacy ]; then
    fixture=Evaluation/FuzzyPrecision/fixtures.json
  else
    fixture="Evaluation/FuzzyPrecision/Datasets/$split.json"
  fi
  "$binary" research "$fixture" "$out/quality/$split.json" \
    current optimalStringAlignment conservativeAmbiguity preferredPlusAdditional
done

for size in 100 1000 10000; do
  for preparation in plain prepared; do
    for policy in current optimalStringAlignment conservativeAmbiguity preferredPlusAdditional; do
      "$binary" benchmark Evaluation/FuzzyPrecision/Datasets/development.json "$size" "$policy" \
        "$out/benchmarks/$size-$preparation-$policy.json" "$preparation"
    done
  done
done
```

The same synthetic snapshot, fixed 12-query workload, two warm-up rounds and
five measured rounds (60 measurements) apply to every combination. `plain`
stores normalized names; `prepared` additionally stores Latin tokens and
Character arrays using the shared index initializer. Run benchmarks sequentially
to reduce cross-process contention. The report records snapshot preparation
time separately, median and nearest-rank p95 search latency, candidate
counts, process peak RSS and its increase since before snapshot construction.
The two strategies isolate the preprocessing contribution from the comparison
of the two matching algorithms. Peak RSS includes process and temporary
allocation overhead.

### Debug and release regression commands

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

See [Phase2CResults.md](Phase2CResults.md) and [Phase2CMetrics.json](Phase2CMetrics.json)
for the measured comparison, deferred relevant identities, limitations, and
test results. The default Levenshtein matcher behavior and all fixture labels
remain unchanged. The new production API is opt-in.

## Phase 3A phonetic evaluation

The evaluator also supports the `phonetic` and `phoneticBenchmark` commands,
described in [the phonetic evaluation README](../PhoneticPrecision/README.md).
The existing Phase 2C policy reports reproduce byte-for-byte.

## Phase 4A cross-script evaluation

The evaluator also supports `transliteration` and
`transliterationBenchmark`. See the
[transliteration evaluation README](../TransliterationPrecision/README.md)
for independent cross-script fixtures, the native Foundation baseline,
directional quality metrics, and the prepared-key prototype benchmarks.
The Phase 2C and Phase 3A reports reproduce byte-for-byte.

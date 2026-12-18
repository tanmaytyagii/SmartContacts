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
output_dir="$PWD/../../outputs"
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

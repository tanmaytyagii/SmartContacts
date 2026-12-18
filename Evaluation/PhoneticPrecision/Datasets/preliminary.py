"""Development-only exploration, independent of future production Swift code."""
import argparse
import json
import re
from collections import defaultdict
from pathlib import Path

GROUPS = {letter: digit for digit, group in enumerate(("", "bfpv", "cgjkqsxz", "dt", "l", "mn", "r"))
          for letter in group}


def valid(token):
    return len(token) >= 4 and token.isascii() and token.isalpha()


def soundex(token):
    if not valid(token):
        return None
    previous = GROUPS.get(token[0], 0)
    digits = []
    for letter in token[1:]:
        if letter in "hw":
            continue
        code = GROUPS.get(letter, 0)
        if code and code != previous:
            digits.append(str(code))
        previous = code
    return token[0].upper() + ("".join(digits) + "000")[:3]


def length_only(token):
    if not valid(token):
        return None
    mapped = {"a": "a", "e": "i", "i": "i", "o": "u", "u": "u"}
    return re.sub(r"([aeiou])\1+", lambda m: mapped[m[1]], token)


def key(token, strategy):
    if strategy == "soundex":
        return soundex(token)
    encoded = length_only(token)
    if encoded is None:
        return None
    if strategy != "lengthOnly":
        encoded = encoded.replace("w", "v")
        if encoded.endswith("ay"):
            encoded = encoded[:-2] + "ai"
    if strategy == "broad":
        encoded = encoded.translate(str.maketrans("eo", "iu"))
        encoded = re.sub(r"([kgcjtdpbs])h", r"\1", encoded)
        encoded = re.sub(r"(.)\1+", r"\1", encoded)
    return encoded if len(encoded) >= 4 else None


def osa(a, b):
    matrix = [[0] * (len(b) + 1) for _ in range(len(a) + 1)]
    for i in range(len(a) + 1):
        matrix[i][0] = i
    for j in range(len(b) + 1):
        matrix[0][j] = j
    for i, x in enumerate(a, 1):
        for j, y in enumerate(b, 1):
            matrix[i][j] = min(matrix[i-1][j]+1, matrix[i][j-1]+1, matrix[i-1][j-1]+(x != y))
            if i > 1 and j > 1 and a[i-2] == y and b[j-2] == x:
                matrix[i][j] = min(matrix[i][j], matrix[i-2][j-2]+1)
    return matrix[-1][-1]


def evaluate(fixture):
    contacts = [(c["id"], c["displayName"].lower()) for c in fixture["contacts"]]
    words = {t for _, name in contacts for t in name.split()}
    strategies = ["soundex", "lengthOnly", "conservative", "broad"]
    stats = {s: dict(tp=0, fp=0, fn=0, extraTP=0, extraFP=0, violatedDistinctions=0) for s in strategies}
    for q in fixture["queries"]:
        if q["scope"] != "eligible":
            continue
        query = q["query"].strip().lower()
        expected = set(q["expectedIDs"])
        uncovered = [(identifier, name.split()) for identifier, name in contacts if query not in name]
        budget = 0 if len(query) < 5 else (1 if len(query) < 8 else 2)
        osa_ids = {identifier for identifier, tokens in uncovered if budget and any(
            abs(len(query)-len(t)) <= budget and 0 < osa(query, t) <= budget for t in tokens)}
        for strategy in strategies:
            query_key = key(query, strategy)
            hits = {identifier for identifier, tokens in uncovered if query_key and any(
                key(t, strategy) == query_key for t in tokens)}
            values = stats[strategy]
            values["tp"] += len(hits & expected)
            values["fp"] += len(hits - expected)
            values["fn"] += len(expected - hits)
            values["extraTP"] += len((hits - osa_ids) & expected)
            values["extraFP"] += len((hits - osa_ids) - expected)
            if q["kind"] == "preserved distinction":
                values["violatedDistinctions"] += len(hits & set(q["hardNegativeIDs"]))
    for strategy, values in stats.items():
        groups = defaultdict(set)
        for word in words:
            encoded = key(word, strategy)
            if encoded:
                groups[encoded].add(word)
        total = sum(map(len, groups.values()))
        pairs = sum(len(g) * (len(g)-1) // 2 for g in groups.values())
        values.update(precision=values["tp"] / (values["tp"] + values["fp"]),
                      recall=values["tp"] / (values["tp"] + values["fn"]),
                      encodedDistinctTokens=total, collidingPairs=pairs,
                      collisionPairRate=pairs/(total*(total-1)/2),
                      tokensInCollisionBuckets=sum(len(g) for g in groups.values() if len(g)>1))
    soundex_precision = stats["soundex"]["precision"]
    qualified = [s for s in strategies[1:] if stats[s]["precision"] >= .65
                 and stats[s]["precision"] > soundex_precision and stats[s]["extraTP"] >= 5
                 and stats[s]["extraTP"] > stats[s]["extraFP"] and stats[s]["violatedDistinctions"] == 0]
    selected = max(qualified, key=lambda s: (stats[s]["extraTP"], stats[s]["precision"])) if qualified else None
    return {"dataset": "development", "strategies": stats, "selected": selected}


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("report", type=Path)
    args = parser.parse_args()
    fixture = json.loads((Path(__file__).parent / "development.json").read_text(encoding="utf-8"))
    report = evaluate(fixture)
    args.report.write_text(json.dumps(report, indent=2, sort_keys=True) + "\n")
    print(json.dumps(report, indent=2, sort_keys=True))

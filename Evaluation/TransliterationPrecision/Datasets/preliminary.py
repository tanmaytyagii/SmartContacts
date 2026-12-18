"""Development-only orthographic rule experiment; no held-out access."""
import argparse
import json
import unicodedata
from pathlib import Path

CONSONANTS = dict(zip("कखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसहळ",
                      "k kh g gh n ch chh j jh n t th d dh n t th d dh n p ph b bh m y r l v sh sh s h l".split()))
NUKTAS = dict(zip("कखजडढफ", "q x z r rh f".split()))
INDEPENDENT = dict(zip("अआइईउऊऋएऐओऔ", "a aa i ee u oo ri e ai o au".split()))
DEPENDENT = dict(zip("ािीुूृेैोौ", "aa i ee u oo ri e ai o au".split()))
LABIALS = set("पफबभम")
LONG = {"aa": (1, "a"), "ee": (2, "i"), "oo": (4, "u")}
JOINERS = {"\u200c", "\u200d"}


def normalize(value):
    return unicodedata.normalize("NFC", value.lower().strip())


def units(token):
    chars = list(unicodedata.normalize("NFD", token))
    result = []
    i = 0
    while i < len(chars):
        ch = chars[i]
        i += 1
        consonant, vowel, inherent = "", None, False
        if ch in INDEPENDENT:
            vowel = INDEPENDENT[ch]
        elif ch in CONSONANTS:
            consonant = CONSONANTS[ch]
            if i < len(chars) and chars[i] == "़":
                if ch not in NUKTAS:
                    return None
                consonant = NUKTAS[ch]
                i += 1
            elif ch == "ज" and i < len(chars) and chars[i] == "्":
                j = i + 1
                if j < len(chars) and chars[j] in JOINERS:
                    j += 1
                if j < len(chars) and chars[j] == "ञ":
                    consonant, i = "gy", j + 1
            if i < len(chars) and chars[i] == "्":
                i += 1
                if i < len(chars) and chars[i] in JOINERS:
                    i += 1
                    if i == len(chars) or chars[i] not in CONSONANTS:
                        return None
                if i < len(chars) and chars[i] not in CONSONANTS:
                    return None
            elif i < len(chars) and chars[i] in DEPENDENT:
                vowel, i = DEPENDENT[chars[i]], i + 1
            else:
                vowel, inherent = "a", True
        else:
            return None
        suffix = ""
        if i < len(chars) and chars[i] in "ंँः":
            if vowel is None:
                return None
            mark = chars[i]
            i += 1
            suffix = "h" if mark == "ः" else ("m" if i < len(chars) and chars[i] in LABIALS else "n")
        result.append((consonant, vowel, inherent, suffix))
    return result or None


def keys(token, strategy):
    items = units(token)
    if items is None:
        return set()
    final = len(items)-1 if items[-1][2] and not items[-1][3] and any(u[1] for u in items[:-1]) else -1
    medial = -1
    for i in range(1, len(items)-1):
        if items[i][2] and not items[i][3] and any(u[1] for u in items[:i]) and items[i+1][0] and items[i+1][1] and not items[i+1][2]:
            medial = i

    def render(mask, remove_final, remove_medial):
        out = []
        for i, (c, v, _, suffix) in enumerate(items):
            if (remove_final and i == final) or (remove_medial and i == medial):
                v = None
            if v in LONG and LONG[v][0] & mask:
                v = LONG[v][1]
            out.append(c+(v or "")+suffix)
        return "".join(out)

    if strategy == "literal":
        return {render(0, False, False)}
    return {render(mask, f, m) for mask in range(8)
            for f in ([False, True] if final >= 0 else [False])
            for m in ([False, True] if medial >= 0 and strategy == "medial" else [False])}


def script(token):
    if token.isascii() and token.isalpha():
        return "latin"
    if token and all(0x0900 <= ord(c) <= 0x097F or c in JOINERS for c in token):
        return "devanagari"
    return None


def token_keys(token, strategy, native):
    sc = script(token)
    if sc == "latin":
        return {token}
    if sc != "devanagari":
        return set()
    if strategy == "native":
        return {native[token]} if native.get(token) else set()
    return keys(token, strategy)


def match(query, name, strategy, native):
    q = query.split()
    n = name.split()
    if not q or len(q) > len(n):
        return False
    for start in range(len(n)-len(q)+1):
        crossed = False
        valid = True
        for a, b in zip(q, n[start:start+len(q)]):
            sa, sb = script(a), script(b)
            if not sa or not sb:
                valid = False
                break
            if sa == sb:
                if a != b or not token_keys(a, strategy, native):
                    valid = False
                    break
            else:
                if not token_keys(a, strategy, native) & token_keys(b, strategy, native):
                    valid = False
                    break
                crossed = True
        if valid and crossed:
            return True
    return False


def score(fixture, native):
    required = [("धर्मेंद्र","dharmendra"), ("राहुल","rahul"), ("अमित","amit"), ("पूजा","pooja"),
                ("शिवम","shivam"), ("कृष्ण","krishna"), ("शर्मा","sharma"), ("गुप्ता","gupta"), ("कुमार","kumar")]
    result = {}
    for strategy in ["native", "literal", "bounded", "medial"]:
        tp = fp = fn = 0
        directions = {}
        for query in fixture["queries"]:
            if query["scope"] != "eligible":
                continue
            q = normalize(query["query"])
            expected = set(query["crossExpectedIDs"])
            hits = {c["id"] for c in fixture["contacts"] if q not in normalize(c["displayName"])
                    and match(q, normalize(c["displayName"]), strategy, native)}
            counts = (len(hits & expected), len(hits - expected), len(expected - hits))
            tp += counts[0]; fp += counts[1]; fn += counts[2]
            d = directions.setdefault(query["direction"], [0, 0, 0])
            for i, v in enumerate(counts):
                d[i] += v
        target = sum(match(normalize(d), l, strategy, native) and match(l, normalize(d), strategy, native) for d, l in required)
        result[strategy] = {"tp":tp, "fp":fp, "fn":fn, "precision":tp/(tp+fp) if tp+fp else 0,
                            "recall":tp/(tp+fn) if tp+fn else 0, "requiredPairs":target,
                            "directions": directions}
    bounded = result["bounded"]
    medial = result["medial"]
    qualifies = lambda s: s["precision"] >= .70 and s["recall"] >= .70 and s["requiredPairs"] == 9
    selected = "bounded" if qualifies(bounded) else None
    if qualifies(medial) and medial["tp"] - bounded["tp"] >= 5 and medial["fp"]-bounded["fp"] < medial["tp"]-bounded["tp"]:
        selected = "medial"
    return {"strategies": result, "selected": selected}


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("native_keys", type=Path)
    p.add_argument("report", type=Path)
    args = p.parse_args()
    development = json.loads((Path(__file__).parent/"development.json").read_text())
    report = score(development, json.loads(args.native_keys.read_text()))
    args.report.write_text(json.dumps(report, indent=2, sort_keys=True)+"\n")
    print(json.dumps(report, indent=2, sort_keys=True))

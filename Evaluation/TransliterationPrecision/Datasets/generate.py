"""Synthetic Hindi/Latin lookup intentions, frozen before algorithm selection."""
import argparse
import json
import random
import unicodedata
from pathlib import Path

# Devanagari spelling, Roman contact spelling, Roman search spelling,
# unrelated Devanagari and Roman near neighbors, absent Roman/Devanagari
# queries, token role. Each row defines fictional identities, not a mapping
# used by the search algorithm.
DEVELOPMENT = [
    ("धर्मेंद्र", "Dharmendra", "Dharmendra", "धर्मेन्द्र", "Dharmendri", "Dharmendro", "धर्मेंद्री", "first"),
    ("राहुल", "Rahul", "Raahul", "राहिल", "Rahil", "Rahool", "राहोल", "first"),
    ("अमित", "Amit", "Amit", "अमीत", "Ameet", "Amito", "अमुत", "first"),
    ("पूजा", "Pooja", "Puja", "पुजा", "Pujha", "Poojaa", "पोजा", "first"),
    ("शिवम", "Shivam", "Shivam", "सिवम", "Sivam", "Shivom", "शिविम", "first"),
    ("कृष्ण", "Krishna", "Krishna", "कृष्णा", "Krishan", "Krishno", "कृष्णि", "first"),
    ("शर्मा", "Sharma", "Sharma", "सरमा", "Sarma", "Sharmi", "शर्मि", "surname"),
    ("गुप्ता", "Gupta", "Gupta", "गुप्त", "Gupt", "Gupto", "गुप्तो", "surname"),
    ("कुमार", "Kumar", "Kumaar", "कुमारी", "Kumari", "Kumor", "कुमोर", "surname"),
    ("राम", "Ram", "Raam", "रम", "Rama", "Room", "रुम", "first"),
    ("सुनील", "Sunil", "Suneel", "सुनिल", "Sunila", "Sunol", "सुनोल", "first"),
    ("अंकित", "Ankit", "Ankit", "अंकिता", "Ankita", "Ankot", "अंकोत", "first"),
    ("ज़ोया", "Zoya", "Zoya", "जोया", "Joya", "Zoyee", "ज़ोयी", "first"),
    ("क़मर", "Qamar", "Qamar", "कमर", "Kamar", "Qamor", "क़मोर", "first"),
    ("फ़ैज़", "Faiz", "Faiz", "फैज", "Phaij", "Faizo", "फ़ैज़ी", "first"),
    ("दीपक", "Deepak", "Dipak", "दिपक", "Deepika", "Deepok", "दीपोक", "first"),
    ("प्रज्ञा", "Pragya", "Pragya", "प्रजा", "Praja", "Pragyi", "प्रज्ञि", "first"),
    ("ऋषि", "Rishi", "Rishi", "रिशी", "Risha", "Rishu", "ऋषु", "first"),
    ("विमला", "Vimla", "Vimla", "विमल", "Vimal", "Vimlo", "विमलो", "first"),
    ("कमला", "Kamala", "Kamla", "कमल", "Kamal", "Kamolo", "कमलो", "first"),
    ("अर्चना", "Archana", "Archna", "अरचना", "Archan", "Archano", "अर्चनो", "first"),
    ("मोहित", "Mohit", "Mohit", "मोहीत", "Moheet", "Muhit", "मुहित", "first"),
    ("शेखर", "Shekhar", "Shekhar", "सेखर", "Sekhar", "Shekhor", "शेखोर", "first"),
    ("शक्ति", "Shakti", "Shakti", "सक्ति", "Sakti", "Shakto", "शक्तो", "first"),
    ("लक्ष्मी", "Lakshmi", "Lakshmi", "लक्ष्मि", "Lakshma", "Lakshmo", "लक्ष्मो", "first"),
    ("सिंह", "Singh", "Singh", "सिन्हा", "Sinha", "Singho", "सिंहो", "surname"),
]
HELD_OUT = [
    ("अनघ", "Anagh", "Anagh", "अनग", "Anag", "Anog", "अनोग", "first"),
    ("इन्दु", "Indu", "Indu", "इन्दू", "Indoo", "Indo", "इन्दो", "first"),
    ("उत्कर्ष", "Utkarsh", "Utkarsh", "उत्कर", "Utkar", "Utkarshi", "उत्कर्षि", "first"),
    ("हर्षित", "Harshit", "Harshit", "हर्षिता", "Harshita", "Harshut", "हर्षुत", "first"),
    ("सौरव", "Saurav", "Saurav", "सुरव", "Surav", "Saurov", "सौरोव", "first"),
    ("भुविका", "Bhuvika", "Bhoovika", "बुविका", "Buvika", "Bhuviko", "भुविको", "first"),
    ("शैला", "Shaila", "Shaila", "शिला", "Shila", "Shailo", "शैलो", "first"),
    ("दैविक", "Daivik", "Daivik", "देविक", "Devik", "Daivok", "दैवोक", "first"),
    ("प्रभाकर", "Prabhakar", "Prabhakar", "प्रबाकर", "Prabakar", "Prabhakor", "प्रभाकोर", "first"),
    ("अपूर्व", "Apurva", "Apoorva", "अपुर्व", "Apurv", "Apoorvi", "अपूर्वि", "first"),
    ("नैना", "Naina", "Naina", "निना", "Nina", "Naino", "नैनो", "first"),
    ("कृतिका", "Kritika", "Kritika", "क्रितिका", "Kritik", "Kritiko", "कृतिको", "first"),
    ("प्राची", "Prachi", "Praachee", "प्रचि", "Prach", "Pracho", "प्राचो", "first"),
    ("वेदांत", "Vedant", "Vedant", "वेदन्त", "Vedanti", "Vedont", "वेदोंत", "first"),
    ("चैतन्य", "Chaitanya", "Chaitanya", "चेतन्य", "Chetanya", "Chaitanyo", "चैतन्यो", "first"),
    ("ध्रुव", "Dhruv", "Dhruv", "द्रुव", "Druv", "Dhrov", "ध्रोव", "first"),
    ("रुक्मिणी", "Rukmini", "Rukminee", "रुक्मिनि", "Rukmina", "Rukmino", "रुक्मिनो", "first"),
    ("मृणाल", "Mrinal", "Mrinaal", "म्रिनल", "Mrinala", "Mrinol", "मृणोल", "first"),
    ("स्वप्निल", "Swapnil", "Svapnil", "सप्निल", "Sapnil", "Svapnol", "स्वप्नोल", "first"),
    ("समीक्षा", "Sameeksha", "Samiksha", "समिक्षा", "Samiksa", "Samiksho", "समीक्षो", "first"),
    ("ज़रीना", "Zareena", "Zarina", "जरीना", "Jarina", "Zarino", "ज़रीनो", "first"),
    ("फ़रीद", "Fareed", "Farid", "फरीद", "Pharid", "Farod", "फ़रोद", "first"),
    ("क़ासिम", "Qasim", "Qaasim", "कासिम", "Kasim", "Qasom", "क़ासोम", "first"),
    ("ठाकुर", "Thakur", "Thaakur", "टाकुर", "Takur", "Thakor", "ठाकोर", "surname"),
    ("यादव", "Yadav", "Yaadav", "यादाव", "Yadava", "Yadov", "यादोव", "surname"),
    ("गोस्वामी", "Goswami", "Gosvaami", "गोसवामी", "Gosvamiya", "Gosvomo", "गोस्वामो", "surname"),
]

# Invented companion and background name combinations; separate literal
# tokens across the two partitions. The rosters are intentionally explicit.
ROSTERS = {
    "development": [
        ("अजय", "Ajay"), ("नीलम", "Neelam"), ("गीता", "Geeta"), ("संदीप", "Sandeep"),
        ("पूषा", "Poosha"), ("तनिषा", "Tanisha"), ("दीपा", "Deepa"), ("रोहन", "Rohan"),
        ("मेहता", "Mehta"), ("कपूर", "Kapoor"), ("राव", "Rao"), ("जैन", "Jain"),
        ("वर्मा", "Verma"), ("भट्ट", "Bhatt"), ("नायर", "Nair"), ("दत्त", "Dutt"),
    ],
    "held-out": [
        ("अंजुम", "Anjum"), ("अभिज्ञा", "Abhigya"), ("कार्तिकेय", "Kartikeya"), ("कनिका", "Kanika"),
        ("रजनीश", "Rajneesh"), ("गौरीश", "Gaurish"), ("त्रिलोचन", "Trilochan"), ("सुरुचि", "Suruchi"),
        ("द्विवेदी", "Dwivedi"), ("पाठक", "Pathak"), ("सिसोदिया", "Sisodia"), ("कुशवाहा", "Kushwaha"),
        ("ओझा", "Ojha"), ("हलधर", "Haldhar"), ("भदौरिया", "Bhadauria"), ("सोलंकी", "Solanki"),
    ],
}


def canonical(text):
    return unicodedata.normalize("NFC", text.strip().lower())


def generate(split, rows, seed):
    rng = random.Random(seed)
    roster = ROSTERS[split]
    contacts, queries = [], []
    seen = set()

    def contact(display):
        identifier = f"{split}-c{len(contacts)+1:03d}"
        contacts.append({"id": identifier, "displayName": display})
        return identifier

    def query(text, direction, kind, intended, cross, negative, explanation):
        key = canonical(text)
        assert key not in seen, (split, text)
        seen.add(key)
        expected = sorted(set(intended))
        assert set(cross) <= set(expected)
        queries.append({
            "id": f"{split}-q{len(queries)+1:03d}", "query": text,
            "scope": "eligible" if direction != "control" else "gated",
            "direction": direction, "kind": kind, "expectedIDs": expected,
            "crossExpectedIDs": sorted(set(cross)),
            "hardNegativeIDs": sorted(set(negative) - set(expected)),
            "intent": explanation,
        })

    for n, (dev, latin, variant, other_dev, other_latin, absent_latin, absent_dev, role) in enumerate(rows):
        # Different companion name in the two scripts; some contacts are mixed.
        companion_pool = roster[:8] if role == "surname" else roster[8:]
        a, b = rng.sample(companion_pool, 2)
        dev_companion = a[1] if n % 5 == 0 else a[0]
        lat_companion = b[0] if n % 5 == 1 else b[1]
        dev_name = f"{dev_companion} {dev}" if role == "surname" else f"{dev} {dev_companion}"
        latin_name = f"{lat_companion} {latin}" if role == "surname" else f"{latin} {lat_companion}"
        dev_ids, latin_ids = [contact(dev_name)], [contact(latin_name)]
        if n % 9 == 0:
            dev_ids.append(contact(dev_name))
        if n % 11 == 0:
            latin_ids.append(contact(latin_name))
        negative = [contact(f"{a[0]} {other_dev}" if role == "surname" else f"{other_dev} {a[0]}"),
                    contact(f"{b[1]} {other_latin}" if role == "surname" else f"{other_latin} {b[1]}")]
        # Mixed intent: some lookups target both sets of synthetic identities;
        # the remainder deliberately target the opposite-script identity only.
        group = n % 3 == 0
        query(variant, "latinToDevanagari", "group lookup" if group else "cross-script variant",
              dev_ids + (latin_ids if group else []), dev_ids, negative + latin_ids,
              f"Roman query for the synthetic Devanagari {role} {dev}; "
              + ("the explicitly grouped Roman identities also matter." if group else "the Roman identities are different people."))
        query(dev, "devanagariToLatin", "group lookup" if group else "cross-script variant",
              latin_ids + (dev_ids if group else []), latin_ids, negative + dev_ids,
              f"Hindi query for the synthetic Roman {role} {latin}; "
              + ("the explicitly grouped Devanagari identities also matter." if group else "the Devanagari identities are different people."))
        query(absent_latin, "latinToDevanagari", "absent identity", [], [], dev_ids + latin_ids + negative,
              f"The query refers to an absent synthetic identity {absent_latin}.")
        query(absent_dev, "devanagariToLatin", "absent identity", [], [], dev_ids + latin_ids + negative,
              f"The query refers to an absent synthetic identity {absent_dev}.")
        if n % 8 == 0:
            query(latin_name, "mixed" if n % 5 == 1 else "latinToDevanagari", "direct control",
                  latin_ids, [], dev_ids + negative, "Direct full-name lookup of only the Roman record(s).")

    # Explicit contiguous multiword and mixed-script searches. The contact
    # names are fixed fictional records independent of any generated key.
    multi = (
        [("राहुल शर्मा", "Rahul Sharma"), ("शिवम कुमार", "Shivam Kumar"),
         ("अमित Verma", "Amit वर्मा")]
        if split == "development" else
        [("ध्रुव पाठक", "Dhruv Pathak"), ("नैना ओझा", "Naina Ojha"),
         ("कृतिका Solanki", "Kritika सोलंकी")]
    )
    for dev, latin in multi:
        d, l = contact(dev), contact(latin)
        mixed = any(ch.isascii() and ch.isalpha() for ch in dev)
        query(latin, "mixed" if mixed else "latinToDevanagari", "multiword group", [d, l], [d], [],
              "Explicitly relevant two synthetic full-name records in different scripts.")
        query(dev, "mixed" if mixed else "devanagariToLatin", "multiword group", [d, l], [l], [],
              "Explicitly relevant two synthetic full-name records in different scripts.")
    # Independent unrelated names in a mixture of scripts.
    combinations = [(f, s) for f in roster[:8] for s in roster[8:]]
    rng.shuffle(combinations)
    for n, (first, last) in enumerate(combinations):
        contact(first[n % 2] + " " + last[(n // 2) % 2])
    for value in ["", "Марина", "محمد", "Rаhul", "राम🙂" if split == "development" else "नैना🙂"]:
        query(value, "control", "unsupported or empty", [], [], [], "Outside supported complete query scripts.")
    return {"contacts": contacts, "queries": queries}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=Path(__file__).parent)
    args = parser.parse_args()
    fixtures = {"development": generate("development", DEVELOPMENT, 4101),
                "held-out": generate("held-out", HELD_OUT, 4102)}
    def tokens(dataset):
        return {canonical(t) for c in dataset["contacts"] for t in c["displayName"].split()}
    assert tokens(fixtures["development"]).isdisjoint(tokens(fixtures["held-out"]))
    def families(rows):
        return {canonical(token) for r in rows for token in r[:-1]}
    assert families(DEVELOPMENT).isdisjoint(families(HELD_OUT))
    assert families(DEVELOPMENT).isdisjoint(tokens(fixtures["held-out"]))
    assert families(HELD_OUT).isdisjoint(tokens(fixtures["development"]))
    args.output.mkdir(parents=True, exist_ok=True)
    for split, fixture in fixtures.items():
        ids = {c["id"] for c in fixture["contacts"]}
        assert len(ids) == len(fixture["contacts"])
        assert all(set(q["expectedIDs"] + q["hardNegativeIDs"] + q["crossExpectedIDs"]) <= ids for q in fixture["queries"])
        (args.output / f"{split}.json").write_text(json.dumps(fixture, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
        print(f"{split}: {len(fixture['contacts'])} contacts, {len(fixture['queries'])} queries")


if __name__ == "__main__":
    main()

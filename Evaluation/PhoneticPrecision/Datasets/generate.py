"""Frozen synthetic lookup intentions for Phase 3A, independent of encoders."""
import argparse
import json
import random
from pathlib import Path

# Stored token, plausible alternate spellings for the intended synthetic ID,
# different synthetic identities, absent identity query, and token role.
DEVELOPMENT = [
    ("Puja", ["Pooja"], ["Pujha", "Poojaa"], "Pujya", "first"),
    ("Shivam", ["Shiwam"], ["Sivam", "Shivani"], "Shivom", "first"),
    ("Vikram", ["Wikram"], ["Vikrant", "Vikaram"], "Vikrem", "first"),
    ("Tanmay", ["Tanmai"], ["Tanmi", "Tanmayi"], "Tanmoy", "first"),
    ("Geeta", ["Gita"], ["Getha", "Goti"], "Geetaa", "first"),
    ("Meera", ["Mira"], ["Mera", "Mihra"], "Moori", "first"),
    ("Akash", ["Aakash"], ["Akhaash", "Akesh"], "Aakosh", "first"),
    ("Sandeep", ["Sandip"], ["Sandhap", "Sandeepa"], "Sandup", "first"),
    ("Neelam", ["Nilam"], ["Nelam", "Nilham"], "Neelom", "first"),
    ("Arti", ["Aarti"], ["Arthi", "Arati"], "Aartu", "first"),
    ("Vijay", ["Vijai"], ["Bijay", "Vijaya"], "Veejay", "first"),
    ("Ajay", ["Ajai"], ["Ajaya", "Ajoy"], "Ajaye", "first"),
    ("Vaani", ["Wani", "Vani"], ["Vanya", "Vaaniqa"], "Voni", "first"),
    ("Veenapani", ["Winapani", "Vinapaani"], ["Vanapani", "Veenaphani"], "Veenaponi", "first"),
    ("Harish", ["Hareesh"], ["Harit", "Harishh"], "Horish", "first"),
    ("Dheeraj", ["Dhiraj"], ["Deeraj", "Dheraj"], "Dhooraj", "first"),
    ("Pritam", ["Preetam"], ["Pratham", "Pritan"], "Pritom", "first"),
    ("Isha", ["Eesha"], ["Isa", "Ishaa"], "Isho", "first"),
    ("Uma", ["Ooma"], ["Umar", "Umaa"], "Umo", "first"),
    ("Karan", ["Karaan"], ["Kharan", "Kiran"], "Karon", "first"),
    ("Bala", ["Baala"], ["Bhala", "Bela"], "Balo", "first"),
    ("Tara", ["Taara"], ["Thara", "Tera"], "Taro", "first"),
    ("Varma", ["Warma", "Verma"], ["Virma", "Vharma"], "Vorma", "surname"),
    ("Chawla", ["Chavla"], ["Chahla", "Chowla"], "Chawli", "surname"),
    ("Kapoor", ["Kapur"], ["Kapor", "Kapoori"], "Kapeer", "surname"),
    ("Pillai", ["Pillay"], ["Pilai", "Pillau"], "Pilloi", "surname"),
    ("Bhat", ["Bhatt"], ["Bat", "Bhatia"], "Bhet", "surname"),
    ("Sood", ["Sud"], ["Sod", "Suhd"], "Sooda", "surname"),
    ("Lakshmi", ["Laxmi"], ["Lakshma", "Lakshmii"], "Lakshmo", "first"),
    ("Vishwanath", ["Vishvanath", "Wishwanaath"], ["Viswanath", "Vishwanat"], "Vishwunath", "first"),
]
HELD_OUT = [
    ("Vishal", ["Wishal"], ["Vishaal", "Vishul"], "Veshal", "first"),
    ("Vimal", ["Wimal"], ["Vimala", "Vimhal"], "Vimol", "first"),
    ("Vasudha", ["Wasudha"], ["Vasuda", "Vasudhi"], "Vasodhu", "first"),
    ("Vasudev", ["Waasudev"], ["Vasudew", "Vasudeep"], "Vasudav", "first"),
    ("Suveer", ["Suvir"], ["Suver", "Suvhir"], "Sover", "first"),
    ("Navneet", ["Navnit"], ["Navnet", "Navnith"], "Navnoot", "first"),
    ("Naveen", ["Navin"], ["Naven", "Naveena"], "Naveenaa", "first"),
    ("Raveena", ["Ravina"], ["Ravena", "Raveen"], "Ravona", "first"),
    ("Ravinder", ["Rawinder"], ["Ravindar", "Ravindher"], "Ravindor", "first"),
    ("Sangeeta", ["Sangita"], ["Sangeta", "Sangeetha"], "Sangeetaa", "first"),
    ("Suneeta", ["Sunita"], ["Suneta", "Suneetha"], "Sunotaa", "first"),
    ("Reema", ["Rima"], ["Rema", "Rihma"], "Reemo", "first"),
    ("Roopa", ["Rupa"], ["Ropa", "Rupha"], "Ropo", "first"),
    ("Roopali", ["Rupali"], ["Ropali", "Ruphaali"], "Roopuli", "first"),
    ("Madhavee", ["Madhavi"], ["Madavi", "Madhava"], "Madhovee", "first"),
    ("Pradeep", ["Pradip"], ["Pradepa", "Pradhiep"], "Pradoop", "first"),
    ("Kaveri", ["Kaaveri", "Cauvery"], ["Kavari", "Khaveri"], "Kavori", "first"),
    ("Narayana", ["Naarayana"], ["Narayan", "Narayhana"], "Norayana", "first"),
    ("Chitra", ["Chithra"], ["Citra", "Chitraa"], "Chitro", "first"),
    ("Rachana", ["Rachna"], ["Rachhana", "Rachani"], "Rochana", "first"),
    ("Ovi", ["Ovee"], ["Ovin", "Ovia"], "Ovo", "first"),
    ("Desai", ["Desay"], ["Desahi", "Desaai"], "Desoi", "surname"),
    ("Vohra", ["Wohra"], ["Vora", "Vohri"], "Vohro", "surname"),
    ("Shetty", ["Setty"], ["Sheti", "Shettya"], "Shotty", "surname"),
    ("Shirodkar", ["Shirodkaar"], ["Shirodker", "Shirodhkar"], "Shirodkaru", "surname"),
    ("Mule", ["Moole"], ["Molle", "Mulhe"], "Mulo", "surname"),
    ("Kohli", ["Kohly"], ["Koli", "Kohla"], "Kohlo", "surname"),
]

# Separate background rosters, made solely from invented name combinations.
ROSTERS = {
    "development": (
        "Bhaskar Chandan Dhanesh Eknath Gopal Hitesh Jayant Kamal Lata Mohit "
        "Nikhil Pradeesha Rajat Saurabh Umesh",
        "Barua Bedi Chavan Ghosh Joshi Kamat Lall Mishra Nanda Patil Rao Sethi Tiwari Vyas",
    ),
    "held-out": (
        "Amol Bhuvanesh Dhananjay Elina Gokul Harshada Indrani Jagruti Keshav "
        "Lehar Manav Navodita Pratik Satyam Tushar Yatin",
        "Apte Bendre Chandna Dixit Gupte Inamdar Joglekar Kaleesh "
        "Khadse Lad Mhatre Pande Ranade Soman Tendulkar",
    ),
}


def generate(split, families, seed):
    rng = random.Random(seed)
    firsts, lasts = (part.split() for part in ROSTERS[split])
    contacts, queries = [], []
    seen = set()

    def add_contact(name):
        identifier = f"{split}-c{len(contacts)+1:03d}"
        contacts.append({"id": identifier, "displayName": name})
        return identifier

    def add(query, kind, intended, negatives, intent):
        normalized = query.strip().lower()
        assert normalized not in seen, (split, query)
        seen.add(normalized)
        eligible = normalized.isascii() and normalized.isalpha()
        # All Latin judgments here use ASCII letters. The same normalized
        # substring is already covered by the earlier exact/partial stage.
        covered = [i for i, name in intended if eligible and normalized in name.lower()]
        expected = [i for i, _ in intended if eligible and i not in covered]
        if covered:
            kind += ", exact/partial covered"
            intent += " The intended ID is already served by exact/partial search."
        queries.append({
            "id": f"{split}-q{len(queries)+1:03d}",
            "query": query,
            "scope": "eligible" if eligible else "gated",
            "kind": kind,
            "expectedIDs": expected,
            "hardNegativeIDs": sorted(set(negatives + covered) - set(expected)),
            "intent": intent,
        })

    for n, (stored, variants, neighbors, absent, role) in enumerate(families):
        companion = rng.choice(firsts if role == "surname" else lasts)
        display = f"{companion} {stored}" if role == "surname" else f"{stored} {companion}"
        targets = [(add_contact(display), display)]
        if n % 8 == 0:
            targets.append((add_contact(display), display))
        negative_ids = []
        for neighbor in neighbors:
            other = rng.choice(firsts if role == "surname" else lasts)
            negative_ids.append(add_contact(f"{other} {neighbor}" if role == "surname" else f"{neighbor} {other}"))
        for variant in variants:
            add(variant, "spelling variant", targets, negative_ids,
                f"Lookup of the synthetic {role} {stored}, relevant IDs: {', '.join(i for i, _ in targets)}. "
                f"Nearby names {', '.join(neighbors)} identify different synthetic people.")
        add(absent, "absent near name", [], [i for i, _ in targets]+negative_ids,
            f"The intent is an absent person {absent}, distinct from stored {stored} and its neighbors.")
        if n % 7 == 0:
            add(stored, "exact control", targets, negative_ids, f"Lookup of stored {stored} already served earlier.")
    # Explicit probes of important preserved distinctions. The query denotes
    # an absent individual; all available neighbors are irrelevant.
    pairs = (
        [("Khara", "Kara"), ("Dhana", "Dana"), ("Shila", "Sila"), ("Bina", "Pina"), ("Rana", "Dana")]
        if split == "development" else
        [("Ghana", "Gana"), ("Phala", "Pala"), ("Dhara", "Dara"), ("Sesha", "Sesa"), ("Lina", "Rina")]
    )
    for query, neighbor in pairs:
        identifier = add_contact(f"{neighbor} {rng.choice(lasts)}")
        add(query, "preserved distinction", [], [identifier],
            f"Absent {query}; {neighbor} is a different synthetic identity.")
    combinations = [(f, l) for f in firsts for l in lasts]
    rng.shuffle(combinations)
    for first, last in combinations[:100]:
        add_contact(f"{first} {last}")
    for query in (["Zorvian", "Florizene"] if split == "development" else ["Quenlora", "Xandrel"]):
        add(query, "absent distant name", [], [], "Invented absent identity.")
    add("", "empty control", [], [], "Empty search input.")
    add(firsts[0] + " " + lasts[0], "multiword control", [], [], "Outside single-token phonetic scope.")
    script_query = "प्रिया" if split == "development" else "Марина"
    queries.append({"id": f"{split}-q{len(queries)+1:03d}", "query": script_query,
                    "scope": "unsupportedScript", "kind": "script control",
                    "expectedIDs": [], "hardNegativeIDs": [], "intent": "Non-Latin query."})
    return {"contacts": contacts, "queries": queries}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=Path(__file__).parent)
    args = parser.parse_args()
    datasets = {
        "development": generate("development", DEVELOPMENT, 3101),
        "held-out": generate("held-out", HELD_OUT, 3102),
    }
    def tokens(fixture):
        return {word.lower() for c in fixture["contacts"] for word in c["displayName"].split()}
    assert tokens(datasets["development"]).isdisjoint(tokens(datasets["held-out"])), tokens(datasets["development"]) & tokens(datasets["held-out"])
    def family_tokens(rows):
        return {s.lower() for stored, variants, neighbors, absent, _ in rows
                for s in [stored, *variants, *neighbors, absent]}
    assert family_tokens(DEVELOPMENT).isdisjoint(family_tokens(HELD_OUT))
    assert family_tokens(DEVELOPMENT).isdisjoint(tokens(datasets["held-out"]))
    assert family_tokens(HELD_OUT).isdisjoint(tokens(datasets["development"]))
    prior = Path(__file__).resolve().parents[2] / "FuzzyPrecision"
    prior_tokens = set()
    for path in (prior / "fixtures.json", prior / "Datasets/development.json", prior / "Datasets/held-out.json"):
        previous = json.loads(path.read_text(encoding="utf-8"))
        prior_tokens.update(tokens(previous))
        prior_tokens.update(q["query"].lower() for q in previous["queries"]
                            if q["query"].isascii() and q["query"].isalpha())
    assert prior_tokens.isdisjoint(tokens(datasets["held-out"]))
    assert prior_tokens.isdisjoint(family_tokens(HELD_OUT))
    args.output.mkdir(parents=True, exist_ok=True)
    for split, fixture in datasets.items():
        ids = {c["id"] for c in fixture["contacts"]}
        assert len(ids) == len(fixture["contacts"])
        assert all(set(q["expectedIDs"]).isdisjoint(q["hardNegativeIDs"]) for q in fixture["queries"])
        path = args.output / f"{split}.json"
        path.write_text(json.dumps(fixture, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"{split}: {len(fixture['contacts'])} contacts, {len(fixture['queries'])} queries")


if __name__ == "__main__":
    main()

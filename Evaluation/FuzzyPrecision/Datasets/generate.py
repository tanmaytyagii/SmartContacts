"""Generate identity-labeled synthetic fixtures using only Python's standard library."""
import argparse
import json
import random
from pathlib import Path

# (stored token, spelling variant, distinct neighboring identity, absent lookup)
# The two partitions deliberately use different name families and background rosters.
DEVELOPMENT = [
    ("Dharmender", "Dharmendra", "Dharmendri", "Dharmendro"),
    ("Sachin", "Sacheen", "Sachi", "Sashin"),
    ("Prakash", "Prakaash", "Prakhar", "Prakaso"),
    ("Ramesh", "Rameesh", "Ramesha", "Ramekh"),
    ("Suresh", "Suresha", "Suresan", "Surexh"),
    ("Mahesh", "Maheesh", "Mahesha", "Maheshx"),
    ("Lakshmi", "Laxmi", "Lakshma", "Lakshmo"),
    ("Deepak", "Dipak", "Deepan", "Deepax"),
    ("Manish", "Maneesh", "Manisha", "Manixh"),
    ("Priyanka", "Prianka", "Priyansha", "Priyanko"),
    ("Pooja", "Puja", "Poorja", "Pooji"),
    ("Aishwarya", "Aishwariya", "Aishwary", "Aishwaryo"),
    ("Harpreet", "Harprit", "Hardeep", "Harpreel"),
    ("Gurpreet", "Gurprit", "Gurjeet", "Gurpreex"),
    ("Anuradha", "Anurada", "Anurad", "Anuradho"),
    ("Pranav", "Pranavh", "Pranay", "Pranax"),
    ("Ajay", "Ajai", "Ajaya", "Ajayo"),
    ("Neha", "Neeha", "Nehal", "Nehax"),
    ("Ashutosh", "Ashuthosh", "Ashutosha", "Ashutoxh"),
    ("Chandrakant", "Chandrakanta", "Chandrakiran", "Chandrakanz"),
    ("Mukherjee", "Mukerjee", "Mukherji", "Mukherjeo"),
    ("Chatterjee", "Chaterjee", "Chatterji", "Chatterjoo"),
    ("Shrivastava", "Srivastava", "Shrivastav", "Shrivastavo"),
    ("Kulkarni", "Kulkarny", "Kulkarn", "Kulkarmi"),
    ("Trivedi", "Trivedy", "Trived", "Trivedo"),
    ("Deshpande", "Deshpandey", "Deshpanda", "Deshpando"),
]
HELD_OUT = [
    ("Siddharth", "Sidharth", "Siddhartha", "Siddharx"),
    ("Abhishek", "Abhishekh", "Abhisik", "Abhishex"),
    ("Abhinav", "Abhinabh", "Abhinad", "Abhinax"),
    ("Vaibhav", "Vibhav", "Vaibhavi", "Vaibhax"),
    ("Akshay", "Akshai", "Akshaya", "Akshax"),
    ("Gaurav", "Gourav", "Gauravi", "Gaurax"),
    ("Nishant", "Nishanth", "Nishanta", "Nishanx"),
    ("Nitish", "Niteesh", "Nitika", "Nitixh"),
    ("Kartik", "Karthik", "Kartika", "Kartix"),
    ("Gayatri", "Gayathri", "Gayatra", "Gayatro"),
    ("Gitanjali", "Geetanjali", "Gitanjala", "Gitanjalu"),
    ("Meenakshi", "Minakshi", "Meenaksha", "Meenaksho"),
    ("Ishita", "Ishitha", "Ishika", "Ishito"),
    ("Rishika", "Rishica", "Rishita", "Rishiko"),
    ("Namrata", "Namratha", "Namrita", "Namrato"),
    ("Soumya", "Saumya", "Soumyajit", "Soumyo"),
    ("Ananya", "Ananyaa", "Ananyaash", "Ananyo"),
    ("Varun", "Varoon", "Varuna", "Varux"),
    ("Uma", "Umah", "Umar", "Umax"),
    ("Asha", "Aasha", "Ashaa", "Ashax"),
    ("Tarun", "Taroon", "Taruna", "Tarux"),
    ("Banerjee", "Bandyopadhyay", "Banerji", "Banerjeo"),
    ("Choudhury", "Chowdhury", "Choudhary", "Choudhuro"),
    ("Chakraborty", "Chakrabarti", "Chakravarty", "Chakraborto"),
    ("Rajagopalan", "Rajagopaalan", "Rajagopal", "Rajagopalun"),
    ("Srinivasan", "Sreenivasan", "Srinivasa", "Srinivasun"),
    ("Upadhyay", "Upadhyaya", "Upadhye", "Upadhyax"),
    ("Viswanathan", "Vishwanathan", "Viswanath", "Viswanathun"),
]

ROSTERS = {
    "development": (
        "Amit Anil Arjun Arvind Avinash Bhavesh Chetan Darshan Dinesh Falguni "
        "Ganesh Hemant Jatin Kanchan Lalit Madhuri Nandini Omkar Parth "
        "Radhika Shweta Tanvi Uday Vinay Yogesh Zubin",
        "Agarwal Ahuja Bajaj Bansal Batra Bedi Chawla Dey Dube Gill Gupta "
        "Jain Joshi Kale Kapoor Kumar Lal Mehta Nair Pal Patel Rao Sen "
        "Sethi Shah Sharma",
    ),
    "held-out": (
        "Aarav Advika Aniket Aparna Bhavna Charu Devika Esha Gautam Hema "
        "Indira Janhavi Kiran Lavanya Mohan Nupur Ojas Pallavi Raghav "
        "Sanjana Tejas Urvashi Vidya Zoya Yuvraj Naman",
        "Acharya Borkar Chitale Dalvi Gaitonde Hegde Iyengar Jadhav "
        "Kamat Luthra Makhija Naik Oberoi Patwardhan Qureshi Ranganathan "
        "Saini Talwar Unni Vaid Wadhwa Yeravdekar Zaveri Bhasin "
        "Chhibber Dandekar",
    ),
}


def generate(split, families, seed, surname_start):
    rng = random.Random(seed)
    first_names, surnames = (part.split() for part in ROSTERS[split])
    contacts, queries = [], []
    seen_queries = set()

    def add_contact(name):
        identifier = f"{split}-c{len(contacts) + 1:03}"
        contacts.append({"id": identifier, "displayName": name})
        return identifier

    def add_query(query, kind, targets, negatives, intent):
        key = query.lower()
        if key in seen_queries:
            return
        seen_queries.add(key)
        eligible = len(query) >= 5 and query.isascii() and query.isalpha()
        expected = [identifier for identifier, token in targets
                    if eligible and key not in token.lower()]
        covered = [identifier for identifier, token in targets
                   if eligible and key in token.lower()]
        if covered:
            intent += " The intended token already containing the query is covered by exact/partial search."
            kind += ", exact/partial covered"
        if not eligible:
            intent += " This query is outside the current fuzzy scope."
        queries.append({
            "id": f"{split}-q{len(queries) + 1:03}",
            "query": query,
            "scope": "eligible" if eligible else "gated",
            "kind": kind,
            "expectedIDs": expected,
            "hardNegativeIDs": sorted(set(negatives + covered) - set(expected)),
            "intent": intent,
        })

    for number, (token, variant, neighbor, absent) in enumerate(families):
        surname = number >= surname_start
        companion = rng.choice(first_names if surname else surnames)
        display = f"{companion} {token}" if surname else f"{token} {companion}"
        target_id = add_contact(display)
        targets = [(target_id, token)]
        if number % 6 == 0:
            targets.append((add_contact(display), token))
        neighbor_companion = rng.choice(first_names if surname else surnames)
        neighbor_display = f"{neighbor_companion} {neighbor}" if surname else f"{neighbor} {neighbor_companion}"
        neighbor_id = add_contact(neighbor_display)
        negative = [neighbor_id]
        role = "surname" if surname else "first name"
        intent = f"Lookup of synthetic {role} {token}, IDs {', '.join(i for i, _ in targets)}."
        if variant.lower() != token.lower():
            add_query(variant, "spelling variant", targets, negative, intent)
        middle = len(token) // 2
        add_query(token[:middle] + token[middle].lower() + token[middle:],
                  "insertion", targets, negative, intent)
        add_query(token[:middle] + token[middle + 1:], "deletion", targets, negative, intent)
        replacement = "x" if token[middle].lower() != "x" else "z"
        add_query(token[:middle] + replacement + token[middle + 1:],
                  "substitution", targets, negative, intent)
        swap = next((i for i in range(1, len(token) - 1)
                     if token[i].lower() != token[i + 1].lower()), None)
        if swap is not None:
            add_query(token[:swap] + token[swap + 1] + token[swap] + token[swap + 2:],
                      "adjacent transposition", targets, negative, intent)
        add_query(absent, "absent near name", [], [target_id, neighbor_id],
                  f"Invented absent identity {absent}, distinct from both {token} and {neighbor}.")
        if number % 4 == 0:
            add_query(token, "exact control", targets, negative, intent)
        if number % 6 == 0:
            add_query(token + "z", "ambiguous duplicate display names", targets, negative,
                      f"Both synthetic records with display name {display} are relevant.")
        if len(neighbor) - len(token) in (-1, 0, 1) and number % 5 == 0:
            # Query spelling is deliberately non-identifying. Both synthetic
            # identities are relevant when this lookup is explicitly a group lookup.
            add_query(token[:-1] + "q", "ambiguous group lookup",
                      targets + [(neighbor_id, neighbor)], [],
                      f"Group lookup intended to find both {token} and {neighbor} identities.")

    # Populate the snapshot with background combinations independent of query labels.
    # No background record uses a family token as its first or last name.
    combinations = [(first, last) for first in first_names for last in surnames]
    rng.shuffle(combinations)
    for first, last in combinations[:250]:
        add_contact(f"{first} {last}")
    for absent in ("Florizenne", "Zorvathian", "Quenlissa", "Xylophon"):
        # Different absent controls in each partition avoid shared query strings.
        add_query(absent if split == "development" else absent[::-1].capitalize(),
                  "absent distant name", [], [], "Invented identity absent from this snapshot.")
    add_query(" ", "empty control", [], [], "Whitespace-only lookup.")
    add_query("—_!", "punctuation control", [], [], "Punctuation-only lookup.")
    add_query(first_names[0] + " " + surnames[0], "multiword control", [], [],
              "A multiword query falls outside this fuzzy stage.")
    for query in (("धर्मेंद्र", "Маринаа") if split == "development" else ("सिद्धार्थ", "Алёнаа")):
        queries.append({"id": f"{split}-q{len(queries) + 1:03}", "query": query,
                        "scope": "unsupportedScript", "kind": "script control",
                        "expectedIDs": [], "hardNegativeIDs": [],
                        "intent": "Non-Latin query outside this Latin fuzzy stage."})
    return {"contacts": contacts, "queries": queries}


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=Path(__file__).parent)
    args = parser.parse_args()
    fixtures = {
        "development": generate("development", DEVELOPMENT, 91827, 20),
        "held-out": generate("held-out", HELD_OUT, 51041, 21),
    }
    tokens = {split: {token.lower() for c in fixture["contacts"]
                      for token in c["displayName"].split()} for split, fixture in fixtures.items()}
    assert tokens["development"].isdisjoint(tokens["held-out"]), tokens["development"] & tokens["held-out"]
    families = [{token.lower() for row in group for token in row} for group in (DEVELOPMENT, HELD_OUT)]
    assert families[0].isdisjoint(families[1])
    assert families[0].isdisjoint(tokens["held-out"])
    assert families[1].isdisjoint(tokens["development"])
    legacy_path = Path(__file__).resolve().parent.parent / "fixtures.json"
    legacy = json.loads(legacy_path.read_text(encoding="utf-8"))
    legacy_tokens = {token.lower() for c in legacy["contacts"]
                     for token in c["displayName"].split()}
    assert tokens["held-out"].isdisjoint(legacy_tokens)
    assert families[1].isdisjoint(legacy_tokens)
    args.output.mkdir(parents=True, exist_ok=True)
    for split, fixture in fixtures.items():
        path = args.output / f"{split}.json"
        path.write_text(json.dumps(fixture, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"{split}: {len(fixture['contacts'])} contacts, {len(fixture['queries'])} queries")


if __name__ == "__main__":
    main()

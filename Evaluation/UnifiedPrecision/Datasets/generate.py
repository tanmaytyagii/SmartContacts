"""Frozen, synthetic end-to-end contact lookup intentions for Phase 5A."""
import argparse
import json
import random
import unicodedata
from pathlib import Path

# Category | query | intended display name(s) | different synthetic contacts |
# absent-person query. A repeated target display creates distinct relevant IDs.
# Each line defines identity intent, never inferred from a matcher.
DEVELOPMENT = """
exactFull|Madhur Naskar|Madhur Naskar|Madhur Nasker;Madhuri Naskar|Madhur Naskin
exactFull|Arnav Tandon|Arnav Tandon|Arnav Tandonkar;Arnava Tandon|Arnov Tandon
exactFull|Nakul Bhatnagar|Nakul Bhatnagar|Nakul Bhatnagari;Nakula Bhatnagar|Nakul Bhatnogar
exactFull|Yukti Purohit|Yukti Purohit|Yukta Purohit;Yukti Purohita|Yukti Purohot
exactToken|Yashpal|Yashpal Reddy|Yashpaul Reddy;Yashpali Naskar|Yashpol
exactToken|Sudhanshu|Sudhanshu Borah|Sudhansha Borah;Sudhanshul Tandon|Sudhansho
exactToken|Bhatnagar|Nakul Bhatnagar|Bhatnagari Reddy;Bhatnager Borah|Bhatnogar
exactToken|Apoorvi|Apoorvi Thakkar|Apoorva Thakkar;Apoorvika Purohit|Apoorvo
prefix|Tanir|Tanirika Thakkar|Tanur Reddy;Tanisha Borah|Tanor
prefix|Satyaj|Satyajeet Naskar|Satyajit Naskar;Satyaji Purohit|Satyax
prefix|Heml|Hemlata Tandon|Hemlatika Reddy;Hema Borah|Hemlx
prefix|Roch|Rochika Thakkar|Rochan Thakkar;Rohika Tandon|Rochx
substring|harani|Maharani Borah|Haranee Thakkar;Harane Reddy|Haranx
substring|naksha|Dhanaksha Naskar|Nakshaa Purohit;Nakshi Borah|Naksho
substring|pinder|Naropinder Reddy|Pindar Naskar;Pindera Tandon|Pindor
substring|shwati|Vishwati Purohit|Shwatee Borah;Shwata Reddy|Shwato
typing|Sambitx|Sambit Thakkar|Sambix Naskar;Sambita Borah|Sambox
typing|Puneet|Punnet Purohit|Puneeta Reddy;Punet Borah|Punot
typing|Keshan|Keshav Naskar|Keshana Reddy;Keshun Borah|Keshox
typing|Ranshixa|Ranshika Tandon|Ransha Reddy;Rinshi Borah|Ranshixo
typing|Mrunl|Mrunal Borah|Mrunel Naskar;Mruna Purohit|Mrunx
typing|Abhijatx|Abhijat Reddy|Abhijata Thakkar;Abhijit Naskar|Abhijot
typing|Yuvranex|Yuvranee Purohit|Yuvranexa Borah;Yuvrana Naskar|Yuvrono
transposition|Spandan|Spadnan Tandon|Spandam Reddy;Spandana Thakkar|Spandon
transposition|Praag|Parag Naskar|Praagh Thakkar;Prag Reddy|Proag
transposition|Mainsh|Manish Borah|Mainsha Tandon;Manixh Reddy|Mainsho
transposition|Nmaita|Namita Purohit|Nmaitha Borah;Nimita Reddy|Namito
transposition|Smaarth|Samarth Thakkar|Smaarath Purohit;Samartha Naskar|Samorth
transposition|Vritkia|Vritika Reddy|Vritkira Tandon;Vritikaq Borah|Vritkio
phonetic|Veejot|Vijot Reddy|Vejot Borah;Vijota Thakkar|Veejox
phonetic|Roohani|Ruhani Naskar|Rohani Borah;Ruhhani Purohit|Roohano
phonetic|Veerani|Virani Thakkar|Verani Reddy;Vhirani Borah|Veerano
phonetic|Wimlesh|Vimlesh Borah|Vimlesha Reddy;Vimleshq Naskar|Wimlosh
phonetic|Sujai|Sujay Tandon|Sujaya Reddy;Sujoi Borah|Sujaix
phonetic|Jeevika|Jivika Purohit|Jevika Naskar;Jivikaq Reddy|Jeeviko
crossScript|Samar|समर|Samarpan Naskar;Asamar Borah|Samor
crossScript|Aruna Deshmukh|अरुणा देशमुख|Aruna Deshmukha;Aruna Deeshmukh|Aruna Deshmokh
crossScript|नन्दन|Nandan Bhatnagar|नन्दना राव;Nandanika Borah|नन्दोन
crossScript|Madhav|माधव तिवारी|Madhava Naskar;Amadhav Reddy|Madhov
crossScript|दिवाकर|Divakar Tandon|दिवाकरा नायर;Divakaran Borah|दिवाकोर
crossScript|Shaarda|शारदा|Shaardaa Borah;Ashaarda Reddy|Shaardo
crossScript|नीता|Neeta Purohit|नीताब तिवारी;Neetaq Naskar|नीतो
crossScript|Keshari|केशरी जैन|Keshariya Reddy;Keshar Borah|Keshoro
mixedScript|Chinmay खन्ना|चिन्मय Khanna|Chinmaya खन्ना;Chinmayi Khanna|Chinmoy खन्ना
mixedScript|सुधीर Varad|Sudhir वरद|सुधीरा Varad;Sudhir Varaad|सुधोर Varad
ambiguous|Ramex|Rames Borah|Ramey Naskar;Ramez Purohit|Rameq
ambiguous|Tivax|Tivas Tandon|Tivay Borah;Tivaz Reddy|Tivaq
ambiguous|Aarohi|Aarohi Thakkar;Aarohi Thakkar|Aarohiq Naskar|Aaroho
ambiguous|Devansx|Devansh Purohit|Devansy Reddy;Devansz Naskar|Devansq
ambiguous|मणि|Mani Borah;Mani Borah|Maani Reddy;Maniq Thakkar|मणो
""".strip()

HELD_OUT = """
exactFull|Prabal Bisht|Prabal Bisht|Prabal Bishta;Prabala Bisht|Prabol Bisht
exactFull|Rachit Buch|Rachit Buch|Rachita Buch;Rachit Buche|Rachot Buch
exactFull|Anvay Palekar|Anvay Palekar|Anvaya Palekar;Anvay Palekara|Anvoy Palekar
exactFull|Shalvi Datar|Shalvi Datar|Shalvi Datara;Shalvia Datar|Shalvo Datar
exactToken|Satyendra|Satyendra Bhalerao|Satyendri Bhalerao;Satyendran Bisht|Satyendro
exactToken|Nimesh|Nimesh Khandekar|Nimesha Buch;Nimeshi Datar|Nimosh
exactToken|Palekar|Anvay Palekar|Palekari Bisht;Palekor Buch|Palekur
exactToken|Maitreyi|Maitreyi Sutar|Maitreyia Datar;Maitreye Bhalerao|Maitreyo
prefix|Santv|Santvana Bhalerao|Santwani Khandekar;Santav Datar|Santx
prefix|Harend|Harendra Bisht|Harendri Datar;Harenda Buch|Harenx
prefix|Ojasv|Ojasvi Sutar|Ojasvita Buch;Ojasava Bhalerao|Ojasx
prefix|Shreyov|Shreyovardhan Khandekar|Shreyovara Bisht;Shreyovar Datar|Shreyox
substring|madini|Chandramadini Datar|Madinee Sutar;Madina Buch|Madinx
substring|bhasha|Prabhasha Bisht|Bhashaa Datar;Bhashi Bhalerao|Bhasho
substring|nakesh|Ritunakesh Palekar|Nakesha Sutar;Nakeshi Buch|Nakesx
substring|rakanti|Hemrakanti Bhalerao|Rakantee Datar;Rakanta Sutar|Rakanto
typing|Viditx|Vidit Sutar|Vidix Bisht;Vidita Bhalerao|Vidot
typing|Brjesh|Brijesh Datar|Brejesh Khandekar;Brjesha Buch|Brjosh
typing|Anupma|Anupama Bisht|Anupima Sutar;Anupam Khandekar|Anupmo
typing|Rishvantx|Rishvant Buch|Rishvanta Palekar;Rishvanty Datar|Rishvont
typing|Maulikx|Maulik Sutar|Maulika Bisht;Mauliq Buch|Maulok
typing|Vatsxl|Vatsal Bhalerao|Vatsla Datar;Vatsali Buch|Vatsol
typing|Dhirvanx|Dhirvan Sutar|Dhirvani Palekar;Dhirvant Buch|Dhirvon
transposition|Ydaunandan|Yadunandan Bisht|Yadunandana Buch;Yadunandani Datar|Yadunandon
transposition|Sraoj|Saroj Datar|Sraoji Bhalerao;Sarojini Buch|Sarox
transposition|Vrian|Viran Buch|Vriana Khandekar;Varin Sutar|Vriom
transposition|Bahrgav|Bhargav Khandekar|Bhargavi Datar;Bhargava Buch|Bhargov
transposition|Arhtav|Arthav Sutar|Arhtava Palekar;Arthavi Bisht|Arhtov
transposition|Ihstiaq|Ishtiaq Bhalerao|Ihstiaqa Palekar;Ishtiaqi Datar|Ihstoaq
phonetic|Siveen|Sivin Sutar|Siven Buch;Sivina Datar|Siveex
phonetic|Veeshnu|Vishnu Bhalerao|Veshnu Bisht;Vishnua Khandekar|Veeshno
phonetic|Wirochan|Virochan Datar|Virochani Sutar;Virochana Buch|Wirochon
phonetic|Oorjita|Urjita Palekar|Orjita Buch;Urjitaq Bisht|Oorjito
phonetic|Maalavi|Malavi Sutar|Melavi Datar;Malavia Bhalerao|Maalavo
phonetic|Nishai|Nishay Bisht|Nishaya Palekar;Nishoi Buch|Nishaix
crossScript|Akshat|अक्षत|Akshata Bisht;Bakshat Datar|Akshot
crossScript|Udayan Naidu|उदयन नायडू|Udayan Naidua;Udayani Naidu|Udayon Naidu
crossScript|अवनीश|Avneesh Bisht|अवनीशा कोठारी;Avneesha Sutar|अवनीशो
crossScript|Nirupa|निरूपा बंसोडे|Nirupaa Buch;Nirupama Datar|Nirupo
crossScript|अर्निमा|Arnima Bhalerao|अर्निमो कोठारी;Arnimak Sutar|अर्निमू
crossScript|Suhas|सुहास|Suhasa Khandekar;Asuhas Datar|Suhos
crossScript|सहज|Sahaj Sutar|सहजा कोठारी;Sahajaq Buch|सहजो
crossScript|Vedika|वेदिका कोठारी|Vedikaa Datar;Veedika Buch|Vediko
mixedScript|Bhavini कोठारी|भाविनी Kothari|Bhavinia कोठारी;Bhavinika Kothari|Bhavino कोठारी
mixedScript|मयूर Bansode|Mayur बंसोडे|मयूरा Bansode;Mayura Bansode|मयूरो Bansode
ambiguous|Sivax|Sivas Bisht|Sivay Buch;Sivaz Datar|Sivaq
ambiguous|Aditx|Adits Sutar|Adity Khandekar;Aditz Datar|Aditq
ambiguous|Pranavi|Pranavi Datar;Pranavi Datar|Pranavika Palekar|Pranavo
ambiguous|Anvishx|Anvish Sutar|Anvishy Buch;Anvishz Bhalerao|Anvishq
ambiguous|मोहिनी|Mohini Buch;Mohini Buch|Mohinika Datar;Mohineeqa Sutar|मोहिनो
""".strip()

ROSTERS = {
    "development": (
        "Amritesh Bhuvan Chitrali Dhaneshwar Eshaan Falguna Gaurangi Hiranya "
        "Jivansh Kanan Lohit Madhulekha Nirmit Omesh Pavanesh Raagin "
        "Saumitra Tejomay Udayika Vraj",
        "Awasthi Chakladar Chaturvedi Dandavate Endrani Gandhi Haldar "
        "Ishwaran Jaiswal Kalele Lalwani Mahajan Nagarkar Pandit Raut Sahu Shastri Tiwari Vaidya",
    ),
    "held-out": (
        "Agnivesh Binal Charushree Damini Evani Gandhali Hemraj "
        "Isvari Janesh Kripal Likhit Mitali Nupura Ojaswini Parimal "
        "Rijul Shounak Taranvi Ujwala Yadavi",
        "Adarkar Ballal Chiplunkar Dighe Ende Gawande Honavar Ingle "
        "Jagtap Katkar Limaye Mundhe Nene Oak Phadke Rajadhyaksha Sathe Telang Vartak",
    ),
}

def parsed(text):
    for line in text.splitlines():
        kind, query, target, negatives, absent = line.split("|")
        yield kind, query, target.split(";"), negatives.split(";"), absent


def normalized(value):
    return unicodedata.normalize("NFC", value.lower().strip())


def generate(split, specification, seed):
    rng = random.Random(seed)
    contacts, queries = [], []
    seen_queries = set()
    by_display = {}

    def add_contact(display, duplicate=False):
        # A repeated name across distinct lookup intentions reuses its ID,
        # except an explicitly repeated target within a row.
        if not duplicate and display in by_display:
            return by_display[display]
        identifier = f"{split}-c{len(contacts)+1:03d}"
        contacts.append({"id": identifier, "displayName": display})
        by_display.setdefault(display, identifier)
        return identifier

    def add_query(text, kind, targets, negatives, intent, scope="eligible"):
        key = normalized(text)
        assert key not in seen_queries, (split, text)
        seen_queries.add(key)
        queries.append({"id": f"{split}-q{len(queries)+1:03d}", "query": text,
                        "scope": scope, "kind": kind, "expectedIDs": sorted(set(targets)),
                        "hardNegativeIDs": sorted(set(negatives)-set(targets)), "intent": intent})

    for category, query, targets, negatives, absent in parsed(specification):
        # Reuse same synthetic ID when a full-name and surname lookup denote
        # the same fictional person; duplicate display rows use distinct IDs.
        ids = [add_contact(t, duplicate=t in targets[:i]) for i,t in enumerate(targets)]
        hard = [add_contact(t) for t in negatives]
        add_query(query, category, ids, hard,
                  "Intended synthetic lookup of " + ", ".join(targets) + ". Other IDs are distinct unrelated people.")
        add_query(absent, "noMatch", [], ids+hard,
                  f"The query denotes a different synthetic identity {absent} missing from this collection.")
    firsts,lasts = (part.split() for part in ROSTERS[split])
    combinations = [(f,l) for f in firsts for l in lasts]
    rng.shuffle(combinations)
    for f,l in combinations[:250]:
        add_contact(f"{f} {l}")
    for q in ["", "—_!", "Марина" if split == "development" else "محمد", "Zorvethan" if split == "development" else "Quenloro"]:
        add_query(q, "noMatch", [], [], "Empty, unsupported, or invented absent intent.",
                  scope="eligible" if q.isascii() and q.isalpha() else "gated")
    return {"contacts":contacts, "queries":queries}

def tokens(fixture):
    return {normalized(t) for c in fixture["contacts"] for t in c["displayName"].split()}

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--output", type=Path, default=Path(__file__).parent)
    args=p.parse_args()
    fixtures={"development":generate("development",DEVELOPMENT,5101),
              "held-out":generate("held-out",HELD_OUT,5102)}
    assert tokens(fixtures["development"]).isdisjoint(tokens(fixtures["held-out"])), tokens(fixtures["development"]) & tokens(fixtures["held-out"])
    query_tokens = {split: {normalized(t) for q in fixture["queries"] if q["scope"] == "eligible" for t in q["query"].split()} for split,fixture in fixtures.items()}
    assert query_tokens["development"].isdisjoint(tokens(fixtures["held-out"]))
    assert query_tokens["held-out"].isdisjoint(tokens(fixtures["development"]))
    assert query_tokens["development"].isdisjoint(query_tokens["held-out"])
    # Ensure literal held-out names and query tokens are also fresh compared
    # with earlier scored fixture files. This is a literal check, not a
    # proof of every possible linguistic family relation.
    evaluation = Path(__file__).resolve().parents[2]
    earlier = set()
    for phase in ["FuzzyPrecision", "PhoneticPrecision", "TransliterationPrecision"]:
        paths = list((evaluation / phase / "Datasets").glob("*.json"))
        if phase == "FuzzyPrecision":
            paths.append(evaluation / phase / "fixtures.json")
        for path in paths:
            fixture = json.loads(path.read_text(encoding="utf-8"))
            earlier.update(tokens(fixture))
            earlier.update(normalized(t) for q in fixture["queries"] for t in q["query"].split())
    assert earlier.isdisjoint(tokens(fixtures["held-out"])), earlier & tokens(fixtures["held-out"])
    args.output.mkdir(parents=True,exist_ok=True)
    for split,x in fixtures.items():
        ids={c["id"] for c in x["contacts"]}
        assert len(ids)==len(x["contacts"])
        assert all(set(q["expectedIDs"]+q["hardNegativeIDs"]) <= ids for q in x["queries"])
        (args.output/f"{split}.json").write_text(json.dumps(x,ensure_ascii=False,indent=2)+"\n")
        print(split,len(x["contacts"]),len(x["queries"]))

if __name__ == "__main__":
    main()

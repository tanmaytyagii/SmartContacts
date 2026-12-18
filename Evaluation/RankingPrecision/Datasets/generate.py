"""Generate independent, labeled, synthetic Phase 5B lookup scenarios."""
import argparse
import json
import random
import unicodedata
from pathlib import Path

# Category | query | intended identities | distinct competitors | absent contact
# Typing targets cover accidental extra characters (terminal and internal),
# omitted characters, substitution, and doubled letters. The distractors
# include real-looking names with different edit structures.
DEVELOPMENT = """
typing|Devikax|Devika Menon|Devikar Pillai;Devikam Madan|Devikaz
typing|Gopikak|Gopika Menon|Gopikan Pillai;Gopikav Madan|Gopikap
typing|Sanchitj|Sanchit Patil|Sanchita Menon;Sanchitr Rao|Sanchitq
typing|Chaitanyaa|Chaitanya Rao|Chaitanyan Menon;Chaitanyah Patil|Chaitanyax
typing|Harinish|Harini Madan|Harinikh Menon;Harinis Pillai|Harinix
typing|Prithvikx|Prithvik Rao|Prithvika Menon;Prithviky Pillai|Prithvikq
typing|Kavvish|Kavish Rao|Kavvisha Patil;Kavvishh Menon|Kavvishq
typing|Yammuna|Yamuna Menon|Yammunae Rao;Yamunna Patil|Yamunx
typing|Amoolyaa|Amoolya Pillai|Amoolyaa Devi;Amoolyan Menon|Amoolyax
typing|Surbhii|Surbhi Patil|Surbhim Rao;Surbhir Madan|Surbhix
typing|Nalinik|Nalini Rao|Nalinika Madan;Naliniv Menon|Naliniq
typing|Krtika|Kritika Patil|Kratika Rao;Krtikae Menon|Krtikx
typing|Suvrta|Suvrata Menon|Suvrti Rao;Suvrtan Madan|Suvrtx
typing|Chnmayi|Chinmayi Pillai|Chanmayi Rao;Chnmayii Patil|Chnmayx
typing|Anshumn|Anshuman Menon|Anshumanj Rao;Anshumnx Madan|Anshumq
typing|Geetnjali|Geetanjali Patil|Geetunjali Rao;Geetnjalia Menon|Geetnjalx
typing|Bhriguq|Bhrigu Madan|Bhrigua Menon;Bhriguv Rao|Bhrigux
typing|Ruchirb|Ruchira Patil|Ruchir Menon;Ruchirbi Pillai|Ruchirq
typing|Kiranv|Kiranvi Rao|Kiran Menon;Kiranva Pillai|Kiranx
typing|Kumudr|Kumuda Menon|Kumud Patil;Kumudra Rao|Kumudq
typing|Tushri|Tushari Madan|Tushir Rao;Tushrii Menon|Tushrx
typing|Sndesh|Sandesh Menon|Sundesh Pillai;Sndesha Rao|Sndesx
typing|Prabhax|Prabha Patil|Prabhav Menon;Prabhan Madan|Prabhaq
typing|Vanitaa|Vanita Rao|Vanitaa Patil;Vanitar Menon|Vanitax
transposition|Kshirja|Kshiraj Patil|Kshirjaa Rao;Kshira Menon|Kshirjx
transposition|Viinta|Vinita Menon|Viintaa Rao;Viintae Madan|Viintx
transposition|Srahan|Sarhan Pillai|Srahana Rao;Srahani Menon|Srahnx
transposition|Kuntla|Kuntal Menon|Kuntlaa Patil;Kuntli Rao|Kuntlx
transposition|Nirmla|Nirmal Rao|Nirmlaa Madan;Nirmala Patil|Nirmlx
transposition|Mridlu|Mridul Menon|Mridlua Pillai;Mridlui Rao|Mridlx
transposition|Ehsvari|Eshvari Patil|Ehsvarii Menon;Ehsvara Rao|Ehsvarx
transposition|Taarni|Taarin Rao|Taarnia Pillai;Taarna Menon|Taarnx
exactFull|Ishita Menon|Ishita Menon|Ishita Menona;Ishitha Menon|Ishita Menox
exactToken|Vedant|Vedant Patil|Vedanta Rao;Vedanth Menon|Vedantx
exactToken|Darpan|Darpan Rao|Darpana Menon;Darpang Patil|Darpanx
prefix|Anurag|Anuragini Menon|Anuragita Rao;Anuraja Pillai|Anuragx
prefix|Ratna|Ratnakar Patil|Ratnaka Rao;Ratnaa Menon|Ratnax
substring|varsha|Suvarsha Patil|Varshana Menon;Avarsha Pillai|varshx
substring|ditya|Adityan Patil|Dityana Menon;Suditya Rao|dityx
phonetic|Waman|Vaman Rao|Wamun Menon;Wamana Patil|Wamanx
phonetic|Poornavi|Purnavi Menon|Pornavi Rao;Poornav Patil|Poornavx
phonetic|Teeyana|Tiyana Madan|Teyana Menon;Teeyanaa Patil|Teeyanx
phonetic|Veenitha|Vinitha Rao|Venitha Patil;Veenithi Menon|Veenithx
phoneticCollision|Shivaani|Shivani Menon;Shiwani Rao|Shivaana Pillai;Shivaan Patil|Shivaanx
phoneticCollision|Roopaali|Rupali Rao;Roopali Menon|Ropali Patil;Roopaal Pillai|Roopaalx
crossScript|Kamalini|कमलिनी|Kamalinii Menon;Kamalina Rao|Kamalinx
crossScript|शैलेश|Shailesh Patil|शैलेशा मदन;Shailesha Rao|शैलेशो
crossScript|Manorama|मनोरमा राव|Manoramaa Menon;Amanorama Pillai|Manoramx
crossScript|वसन्त|Vasant Madan|वसन्ता मेनन;Vasanta Pillai|वसन्तो
multiword|Gitanjali Menon|Gitanjali Menon|Gitanjali Menona;Gitanjalee Menon|Gitanjali Menox
multiword|Dhanur राव|धनुर Rao|Dhanura राव;Dhanur Raao|Dhanur रावो
multiword|Niranjana Pill|Niranjana Pillai|Niranjana Pilla;Niranjana Pilli|Niranjana Pillx
ambiguous|Bharathx|Bharath Madan;Bharath Menon|Bharatha Rao;Bharathr Patil|Bharathq
ambiguous|Lalitha|Lalitha Rao;Lalitha Rao|Lalithaa Patil;Lalithi Menon|Lalithx
ambiguous|Navanx|Navani Menon;Navana Rao|Navanu Patil|Navanq
ambiguous|मुक्ता|Mukta Pillai;Mukta Rao|Muktaa Menon;Muktan Patil|मुक्तो
""".strip()

HELD_OUT = """
typing|Akhilax|Akhila Kulkarni|Akhilar Ghosh;Akhilam Shah|Akhilaz
typing|Mokshaj|Moksha Sen|Mokshan Joshi;Mokshak Shah|Mokshaq
typing|Harshadx|Harshad Shah|Harshada Kulkarni;Harshady Ghosh|Harshadq
typing|Anvithaa|Anvitha Joshi|Anvithan Sen;Anvithar Ghosh|Anvithax
typing|Ravindrak|Ravindra Shah|Ravindran Ghosh;Ravindrav Kulkarni|Ravindraq
typing|Ambikax|Ambika Joshi|Ambikan Shah;Ambikav Sen|Ambikaq
typing|Kushhall|Kushal Ghosh|Kushhallan Shah;Kushhalla Sen|Kushhallx
typing|Bhaavanaa|Bhaavana Sen|Bhaavanan Joshi;Bhaavanav Shah|Bhaavanax
typing|Maanasx|Maanas Kulkarni|Maanasa Ghosh;Maanasy Shah|Maanasq
typing|Jyothii|Jyothi Shah|Jyothir Sen;Jyothim Joshi|Jyothix
typing|Sangitk|Sangit Ghosh|Sangita Joshi;Sangitr Kulkarni|Sangitq
typing|Shrvani|Shravani Shah|Shruvani Ghosh;Shrvania Sen|Shrvanx
typing|Nvedita|Nivedita Kulkarni|Navedita Sen;Nveditaa Joshi|Nveditx
typing|Hariprya|Haripriya Joshi|Haripreya Sen;Haripryaa Shah|Haripryx
typing|Yajnashr|Yajnashri Ghosh|Yajnashra Shah;Yajnashru Sen|Yajnashx
typing|Chakrvrti|Chakravarti Sen|Chakrivarti Shah;Chakrvrtii Ghosh|Chakrvrx
typing|Bansrix|Bansri Kulkarni|Bansria Shah;Bansriy Joshi|Bansriq
typing|Rekhav|Rekhavi Shah|Rekha Ghosh;Rekhava Sen|Rekhax
typing|Nivash|Nivashi Sen|Nivas Ghosh;Nivasha Shah|Nivax
typing|Shrutim|Shrutima Ghosh|Shruti Shah;Shrutimay Sen|Shrutix
typing|Ridhmn|Ridhiman Kulkarni|Ridhman Ghosh;Ridhmna Joshi|Ridhmx
typing|Jvitha|Jivitha Shah|Javitha Joshi;Jvithaa Sen|Jvithx
typing|Aparnax|Aparna Ghosh|Aparnav Sen;Aparnar Shah|Aparnaq
typing|Yaminia|Yamini Joshi|Yaminia Sen;Yaminir Ghosh|Yaminix
transposition|Saunil|Sanuil Shah|Saunila Ghosh;Sauniri Sen|Saunix
transposition|Dhrvua|Dhruva Joshi|Dhrvuaa Shah;Dhrvuav Kulkarni|Dhrvux
transposition|Darsan|Dasran Ghosh|Darsana Joshi;Darsani Shah|Darsax
transposition|Vihnsa|Vihnas Kulkarni|Vihnsaa Sen;Vihnsi Joshi|Vihnsx
transposition|Madhrua|Madhura Shah|Madhruaa Sen;Madhruv Ghosh|Madhrux
transposition|Ajrit|Arjit Sen|Ajrita Joshi;Ajriti Kulkarni|Ajrix
transposition|Ysahaan|Yashaan Ghosh|Ysahaana Sen;Ysahaani Shah|Ysahaax
transposition|Ronhita|Rohnita Joshi|Ronhitaa Shah;Ronhitu Sen|Ronhitx
exactFull|Minal Ghosh|Minal Ghosh|Minal Ghosha;Minali Ghosh|Minal Ghosx
exactToken|Suhrit|Suhrit Sen|Suhrita Ghosh;Suhritan Shah|Suhritx
exactToken|Sharvil|Sharvil Shah|Sharvila Joshi;Sharvin Ghosh|Sharvilx
prefix|Vandit|Vandita Joshi|Vanditik Ghosh;Vanditaq Sen|Vanditx
prefix|Akhraj|Akhrajan Shah|Akhrajit Ghosh;Akhrajq Sen|Akhrajx
substring|mitha|Sumitha Ghosh|Mithasha Shah;Amitha Joshi|mithx
substring|nehal|Sunehal Sen|Nehalika Shah;Rinehal Joshi|nehalx
phonetic|Weeral|Viral Shah|Weral Joshi;Weerala Ghosh|Weeralx
phonetic|Anoopri|Anupri Ghosh|Anopri Sen;Anoopria Shah|Anooprix
phonetic|Oormika|Urmika Joshi|Ormika Shah;Oormikaa Sen|Oormikx
phonetic|Dheeyaa|Dhiyaa Ghosh|Dheyaa Joshi;Dheeyav Shah|Dheeyax
phoneticCollision|Sowmeeya|Sowmeya Ghosh;Sowmiya Sen|Sowmeeyaa Shah;Sowmeeyar Joshi|Sowmeeyax
phoneticCollision|Bhoomika|Bhumika Shah;Bhoomika Joshi|Bhoomikaa Ghosh;Bhoomikan Sen|Bhoomikax
crossScript|Kirtana|कीर्तना|Kirtanaa Shah;Kirtani Sen|Kirtanx
crossScript|शिशिर|Shishir Joshi|शिशिरा सेन;Shishira Shah|शिशिरो
crossScript|Radhika|राधिका सेन|Radhikaa Joshi;Aradhika Ghosh|Radhikx
crossScript|विनोद|Vinod Shah|विनोदा सेन;Vinodaa Ghosh|विनोदो
multiword|Sohini Sen|Sohini Sen|Sohini Sena;Sohinia Sen|Sohini Senx
multiword|Raman सेन|रमन Sen|Ramana सेन;Raman Sena|Raman सेनx
multiword|Iravati Gho|Iravati Ghosh|Iravati Ghosha;Iravati Ghose|Iravati Ghox
ambiguous|Ravishx|Ravish Joshi;Ravish Kulkarni|Ravisha Shah;Ravishr Ghosh|Ravishq
ambiguous|Vishala|Vishala Sen;Vishala Sen|Vishalaa Joshi;Vishali Ghosh|Vishalx
ambiguous|Tarunx|Taruni Shah;Taruna Ghosh|Tarunv Sen|Tarunq
ambiguous|अमृता|Amruta Joshi;Amruta Shah|Amrutaa Sen;Amrutan Ghosh|अमृतो
""".strip()

ROSTERS = {
    "development": ("Arundhati Bhavadeep Chiranjeev Durgalakshmi Ekanth Firoza Gajendra Hiral Indumati Jasvinder Kalyanikar Lakshmipriya Makarand Neelambari Orpita Parvathy Raghavan Sarang Taurya Usharani Vijayalakshmi",
                    "Acharya Bendre Contractor Desai Eradi Fernandes Gupte Hegde Iyer Jindal Kanetkar Luthra Mathur Narayanan Padhye Ramachandran Saxena Trivedi Upadhyay Varma"),
    "held-out": ("Ahilyabai Badrinath Charudatta Devavrata Elakshi Dhanalakshmi Giridhar Hariprasanna Ishwarchandra Janaki Kumaran Lilarani Mandakini Nishikant Omkaran Parandama Rituraj Sulochana Tarakesh Umaiyal Venkatesh",
                 "Ahuja Baliga Chandra Dubey Elangovan Gokhale Hathi Iyengar Jalan Keshavamurthy Lobo Majumdar Nadkarni Puri Ranganathan Singhania Tulpule Vishwanathan Wagle"),
}

def normalized(text):
    return unicodedata.normalize("NFC", text.casefold().strip())

def generate(split, specification, seed):
    contacts, queries = [], []
    names = {}
    seen = set()
    def contact(name, duplicate=False):
        if name in names and not duplicate:
            return names[name]
        identity = f"5b-{split}-c{len(contacts)+1:03d}"
        contacts.append({"id": identity, "displayName": name})
        names.setdefault(name, identity)
        return identity
    def query(q, kind, expected, negative, intent, scope="eligible"):
        assert normalized(q) not in seen, (split, q)
        seen.add(normalized(q))
        queries.append({"id": f"5b-{split}-q{len(queries)+1:03d}", "query": q, "scope": scope,
                        "kind": kind, "expectedIDs": sorted(set(expected)), "hardNegativeIDs": sorted(set(negative)-set(expected)),
                        "intent": intent})
    for row in specification.splitlines():
        kind, q, wanted, other, absent = row.split("|")
        wanted = wanted.split(";")
        positive = [contact(name, name in wanted[:i]) for i, name in enumerate(wanted)]
        negative = [contact(name) for name in other.split(";")]
        query(q, kind, positive, negative, "Synthetic lookup intention: "+", ".join(wanted))
        query(absent, "noMatch", [], positive+negative, "Distinct absent identity: "+absent)
    first, last = (part.split() for part in ROSTERS[split])
    background = [(f,l) for f in first for l in last]
    random.Random(seed).shuffle(background)
    for f,l in background[:350]:
        contact(f+" "+l)
    for q in ["", "—?!", "山田" if split=="development" else "Ирина", "Zylvorn" if split=="development" else "Quilvath"]:
        query(q, "noMatch", [], [], "Empty, unsupported or unrelated absent lookup.", "eligible" if q.isascii() and q.isalpha() else "gated")
    return {"contacts": contacts, "queries": queries}

def tokens(fixture):
    return {normalized(t) for c in fixture["contacts"] for t in c["displayName"].split()}

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--output", type=Path, default=Path(__file__).parent)
    args = p.parse_args()
    fixtures = {s: generate(s, spec, seed) for s,spec,seed in
                [("development", DEVELOPMENT, 5201),("held-out", HELD_OUT, 5202)]}
    assert tokens(fixtures["development"]).isdisjoint(tokens(fixtures["held-out"])), tokens(fixtures["development"]) & tokens(fixtures["held-out"])
    queries = {s: {normalized(t) for q in f["queries"] if q["scope"]=="eligible" for t in q["query"].split()} for s,f in fixtures.items()}
    assert queries["development"].isdisjoint(queries["held-out"])
    assert queries["development"].isdisjoint(tokens(fixtures["held-out"]))
    assert queries["held-out"].isdisjoint(tokens(fixtures["development"]))
    args.output.mkdir(parents=True,exist_ok=True)
    for split, fixture in fixtures.items():
        ids = {x["id"] for x in fixture["contacts"]}
        assert len(ids)==len(fixture["contacts"])
        assert all(set(q["expectedIDs"]+q["hardNegativeIDs"]) <= ids for q in fixture["queries"])
        (args.output/f"{split}.json").write_text(json.dumps(fixture,ensure_ascii=False,indent=2)+"\n")
        print(split,len(fixture["contacts"]),len(fixture["queries"]))
if __name__=="__main__":
    main()

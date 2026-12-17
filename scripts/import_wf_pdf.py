"""Import unique word formation exercises from the Advanced 500 PDF into data/word_formation.json."""
from __future__ import annotations

import json
import re
from collections import Counter
from pathlib import Path

import pypdf

PDF_PATH = Path(r"E:\Personal\Kids\TAnh_NangCao\[tailieudieuky.com] 500 word formation exercises for advanced.pdf")
DATA_PATH = Path(__file__).resolve().parent.parent / "data" / "word_formation.json"

PREFIXES = [
    "anti-", "sub-", "self-",
    "extra", "under", "over", "anti", "dis", "mis", "out", "non",
    "pre", "sub", "un", "in", "im", "il", "ir", "re", "en", "em", "de",
]

NEGATIVE_PREFIXES = {"un", "in", "im", "il", "ir", "dis", "mis", "non", "anti", "anti-"}

SUFFIX_META = [
    ("isation", "noun", "Use noun suffix '-isation' / '-ization'."),
    ("ization", "noun", "Use noun suffix '-ization' / '-isation'."),
    ("fulness", "noun (abstract)", "Combine '-ful' + '-ness' to form an abstract noun."),
    ("lessness", "noun (negative)", "Combine '-less' + '-ness' to form a noun."),
    ("atively", "adverb", "Combine '-ative' + '-ly' to form an adverb."),
    ("edly", "adverb", "Combine '-ed' + '-ly' to form an adverb."),
    ("ation", "noun", "Add noun suffix '-ation'."),
    ("ition", "noun", "Add noun suffix '-ition'."),
    ("sion", "noun", "Use noun ending '-sion'."),
    ("tion", "noun", "Use noun ending '-tion'."),
    ("ment", "noun", "Add noun suffix '-ment'."),
    ("ness", "noun (abstract)", "Add noun suffix '-ness'."),
    ("hood", "noun (abstract)", "Add noun suffix '-hood'."),
    ("ship", "noun (abstract)", "Add noun suffix '-ship'."),
    ("ance", "noun", "Add noun suffix '-ance'."),
    ("ence", "noun", "Add noun suffix '-ence'."),
    ("ancy", "noun", "Add noun suffix '-ancy'."),
    ("ency", "noun", "Add noun suffix '-ency'."),
    ("able", "adjective", "Add adjective suffix '-able'."),
    ("ible", "adjective", "Add adjective suffix '-ible'."),
    ("less", "adjective (negative)", "Add '-less' ('without') to form the adjective."),
    ("proof", "adjective", "Combine with '-proof' to form a compound adjective."),
    ("ward", "adverb", "Add direction suffix '-ward'."),
    ("ally", "adverb", "Add adverb suffix '-ally'."),
    ("ily", "adverb", "Change '-y' to '-ily' to form the adverb."),
    ("ly", "adverb", "Add adverb suffix '-ly'."),
    ("ful", "adjective", "Add adjective suffix '-ful'."),
    ("ous", "adjective", "Add adjective suffix '-ous'."),
    ("ive", "adjective", "Add adjective suffix '-ive'."),
    ("ical", "adjective", "Add adjective suffix '-ical'."),
    ("al", "adjective", "Add adjective suffix '-al'."),
    ("ic", "adjective", "Add adjective suffix '-ic'."),
    ("ity", "noun (abstract)", "Add noun suffix '-ity'."),
    ("ty", "noun (abstract)", "Add noun suffix '-ty'."),
    ("ry", "noun", "Add noun suffix '-ry'."),
    ("dom", "noun (abstract)", "Add noun suffix '-dom'."),
    ("ism", "noun (abstract)", "Add noun suffix '-ism'."),
    ("ist", "noun (person)", "Add '-ist' to form a person noun."),
    ("ee", "noun (person)", "Add '-ee' to form the recipient noun."),
    ("er", "noun (person)", "Add agent suffix '-er'."),
    ("or", "noun (person)", "Add agent suffix '-or'."),
    ("ers", "noun (plural person)", "Add plural person ending '-ers'."),
    ("ors", "noun (plural person)", "Add plural person ending '-ors'."),
    ("ize", "verb", "Add verb suffix '-ize' / '-ise'."),
    ("ise", "verb", "Add verb suffix '-ise' / '-ize'."),
    ("ify", "verb", "Add verb suffix '-ify'."),
    ("en", "verb", "Add verb suffix '-en'."),
    ("al", "adjective", "Add adjective suffix '-al'."),
    ("ic", "adjective", "Add adjective suffix '-ic'."),
    ("ant", "adjective", "Add suffix '-ant'."),
    ("ent", "adjective", "Add suffix '-ent'."),
    ("ary", "adjective", "Add suffix '-ary'."),
    ("ory", "adjective", "Add suffix '-ory'."),
    ("ed", "adjective", "Add '-ed' for the past participle / adjective."),
    ("ing", "adjective", "Add '-ing' to form the participle / noun."),
    ("y", "adjective", "Add '-y' to form the adjective."),
    ("th", "noun", "Add noun suffix '-th'."),
]

NOUN_ONLY_WORDS = {
    "depth", "heat", "height", "length", "width", "growth", "loss", "choice",
    "speech", "pride", "belief", "poverty", "slavery", "laughter", "applause",
    "basis", "content", "treaty", "summary", "variety", "necessity", "secrecy",
    "ability", "inability", "warmth", "strength", "truth", "youth",
}

VERB_ONLY_WORDS = {
    "succeed", "disagree", "disapproves", "outweigh", "broadens", "sharpen",
    "enable", "enabled", "misbehave", "threatened", "originated", "overtake",
    "mispronounces", "disbelieved", "sickens", "specialize", "darkened",
    "recall", "enjoy", "filled", "incorporates", "vary", "beaten",
}

ADJ_ONLY_WORDS = {
    "daily", "solitary", "unlikely", "friendly", "lively", "timely", "costly",
    "elderly", "lonely", "deadly", "monthly", "weekly", "yearly",
    "indecisive", "sub-zero", "anti-establishment", "bulletproof", "underpaid",
    "unemployed", "uninhabited", "unsuitable", "unwritten", "unbelievable",
    "unsolved", "unacceptable", "unexpected", "unfamiliar", "undocumented",
    "undisputed", "unwilling", "impolite", "incomplete", "incurable",
    "inconclusive", "inconvenient", "incredible", "irresistible", "irresponsible",
    "senseless", "pointless", "heartless", "thoughtless", "useless", "restless",
    "ashamed", "disqualified", "disconnected", "disabled", "dated", "updated",
    "deserted", "beaten", "growing", "leading", "striking", "intriguing",
    "demanding", "stimulating", "exhausting", "confusing", "embarrassing",
    "disgusting", "crying", "Naval".lower(), "monetary",
}

TOPIC_KEYWORDS: list[tuple[str, tuple[str, ...]]] = [
    ("Animals", (
        "shark", "spider", "animal", "insect", "bee", "wildlife", "pet", "dog",
        "bird", "wren", "beetle", "mammoth", "species", "elephant", "tiger", "dragon", "bugs",
    )),
    ("Technology", (
        "internet", "computer", "web", "email", "online", "camera", "machine",
        "appliances", "electric", "mechanism", "mechan", "radio", "software",
        "scientific", "science", "energy", "data", "network", "world wide web", "hairdryer",
    )),
    ("Environment", (
        "climate", "earth", "ocean", "river", "forest", "rainforest", "pollution",
        "solar", "eclipse", "weather", "earthquake", "storm", "smoke", "snow",
        "temperature", "winter", "nature", "natural", "environment", "island",
        "countryside", "oil", "tide", "resources", "renewable",
    )),
    ("Food", (
        "food", "wine", "coffee", "restaurant", "fruit", "vegetable", "cook",
        "eat", "meat", "diet", "water", "flavour", "dish", "drink", "melon",
        "hot dog", "milk", "lunch", "dinner", "recipe",
    )),
    ("School", (
        "school", "teacher", "student", "study", "studying", "exam", "book",
        "class", "college", "dictionary", "essay", "lesson", "read", "write",
        "writer", "novel", "poet", "professor", "history", "language", "french",
        "spanish", "english", "question", "learn", "education", "notebook", "alphabet",
    )),
    ("Career", (
        "job", "work", "company", "boss", "employ", "salary", "pay", "business",
        "manager", "management", "career", "industry", "office", "editor", "lawyer",
        "doctor", "scientist", "executive", "factory", "department", "guard",
        "retire", "applicant", "trade", "economy", "tax", "financier", "account",
        "bank", "diplomat", "minister", "government", "president", "election",
        "parliament", "law", "judge", "police", "criminal", "prison", "border",
    )),
    ("Mindset", (
        "feel", "feeling", "angry", "happy", "happiness", "fear", "sad", "sadness",
        "shy", "proud", "pride", "love", "hate", "hope", "think", "mind", "bored",
        "boredom", "anxious", "anxiety", "curious", "curiosity", "passion", "brave",
        "bravery", "honest", "honesty", "secret", "patience", "impatient", "imagine",
        "imagination", "despair", "embarrass", "disgust", "annoy", "confus", "obsess",
        "self-esteem", "believe", "belief", "hesitant", "sympathy", "pity", "respect",
    )),
]

UK_US_PAIRS = [
    ("specialize", "specialise"),
    ("criticised", "criticized"),
    ("criticise", "criticize"),
    ("behaviour", "behavior"),
    ("behaviours", "behaviors"),
    ("dishonour", "dishonor"),
    ("reorganisation", "reorganization"),
    ("industrialization", "industrialisation"),
    ("mechanization", "mechanisation"),
    ("apologise", "apologize"),
    ("neighbour", "neighbor"),
    ("colour", "color"),
    ("favour", "favor"),
    ("humour", "humor"),
    ("labour", "labor"),
    ("practice", "practise"),
    ("defence", "defense"),
    ("offence", "offense"),
    ("centre", "center"),
    ("catalogue", "catalog"),
    ("dialogue", "dialog"),
    ("flavour", "flavor"),
]


def clean_pdf_sentence(raw: str) -> str:
    txt = raw.replace("\ufeff", "").replace("\xad", "").replace("\x02", "")
    txt = txt.replace("’", "'").replace("‘", "'").replace("“", '"').replace("”", '"')
    txt = re.sub(r"\s+", " ", txt).strip()
    # Fix wrapped hyphenated words like "ground- breaking" -> "ground-breaking"
    txt = re.sub(r"([A-Za-z])-\s+([a-z])", r"\1-\2", txt)
    # Fix missing spaces if PDF merged words accidentally around punctuation? Keep clean
    # Normalize blank marker to exact "______"
    txt = re.sub(r"_{3,}", "______", txt)
    txt = re.sub(r"\.{5,}", "______", txt)
    # Ensure space after ______ when touching punctuation stays intact, strip duplicate spaces
    txt = re.sub(r"\s+", " ", txt).strip()
    return txt


def parse_pdf_exercises() -> list[tuple[int, str, str, str]]:
    reader = pypdf.PdfReader(str(PDF_PATH))
    parsed_qs: list[tuple[int, str, str]] = []
    for p_idx in range(10, 32):
        raw_txt = reader.pages[p_idx].extract_text()
        lines = []
        for l in raw_txt.splitlines():
            s = l.strip()
            if not s or s.startswith("Tham khảo") or s.startswith("500 word formation"):
                continue
            lines.append(s)
        stems: list[str] = []
        while lines and re.fullmatch(r"[A-Z]+", lines[-1]):
            stems.append(lines.pop())
        stems.reverse()
        body = "\n".join(l for l in lines if not re.fullmatch(r"\d+", l))
        qs = re.findall(r"(?ms)^(\d+)\.\s+(.*?)(?=^\d+\.\s+|\Z)", body)
        assert len(qs) == len(stems), f"Mismatch on page {p_idx + 1}: {len(qs)} vs {len(stems)}"
        for (qnum, qsent), stem in zip(qs, stems):
            parsed_qs.append((int(qnum), clean_pdf_sentence(qsent), stem.upper()))

    key_lines: list[str] = []
    for p_idx in range(33, 37):
        for l in reader.pages[p_idx].extract_text().splitlines():
            s = l.strip()
            if not s or s.startswith("Tham khảo") or s.startswith("500 word formation") or re.fullmatch(r"\d+", s):
                continue
            key_lines.append(s)
    key_body = "\n".join(key_lines).split("INDESCRIBABLE", 1)[1]
    key_matches = re.findall(r"(?ms)^(\d+)\.\s+(.*?)(?=^\d+\.\s+|\Z)", key_body)
    keys = {int(n): re.sub(r"\s+", " ", v).strip() for n, v in key_matches}

    out: list[tuple[int, str, str, str]] = []
    for qn, sent, stem in parsed_qs:
        out.append((qn, sent, stem, keys[qn]))
    return out


def expand_accepted(ans_raw: str) -> tuple[str, list[str]]:
    raw_up = ans_raw.strip()
    variants: list[str] = []
    for part in raw_up.split("/"):
        p = part.strip().lower()
        if p.endswith("(s)"):
            base = p[:-3]
            variants.append(base)
            variants.append(base + "s")
        else:
            variants.append(p)
    # Add UK/US pairs
    extra: list[str] = []
    for v in variants:
        for a, b in UK_US_PAIRS:
            if v == a and b not in variants and b not in extra:
                extra.append(b)
            elif v == b and a not in variants and a not in extra:
                extra.append(a)
        if v.endswith("isation"):
            alt = v[:-7] + "ization"
            if alt not in variants and alt not in extra:
                extra.append(alt)
        elif v.endswith("ization"):
            alt = v[:-7] + "isation"
            if alt not in variants and alt not in extra:
                extra.append(alt)
    all_acc: list[str] = []
    for item in variants + extra:
        if item and item not in all_acc:
            all_acc.append(item)
    return all_acc[0], all_acc


def detect_affixes(word: str, stem: str) -> tuple[str, str]:
    w = word.lower()
    st = stem.lower()
    pfx = "(none)"
    for cand in PREFIXES:
        clean_c = cand.rstrip("-")
        # Don't strip prefix if stem itself begins with those exact letters unless stem starts differently
        if w.startswith(cand) and not st.startswith(clean_c):
            rest = w[len(cand):]
            if len(rest) >= 2 and (rest[:3] in st or st[:3] in rest or cand in ("sub-", "anti-", "self-")):
                pfx = cand if cand.endswith("-") else cand + "-"
                break
        elif w.startswith(cand) and cand == "re" and st.startswith("new"):
            pfx = "re-"
            break
    # Special prefix checks where stem also has partial overlap
    if pfx == "(none)" and w.startswith("in") and st.startswith("evit"):
        pfx = "in-"
    sfx = "(none)"
    tail = w[len(pfx.rstrip("-")):] if pfx != "(none)" else w
    for suf, _, _ in SUFFIX_META:
        if tail.endswith(suf) and len(tail) > len(suf) + 1:
            if suf == "ily" and not st.endswith("y"):
                continue
            if suf == "ical" and st.endswith("ic"):
                continue
            if st.endswith(suf) and suf not in ("s", "ed", "ing"):
                continue
            sfx = "-" + suf
            break
    if sfx == "(none)" and w.endswith("s") and not st.endswith("s") and len(w) > len(st):
        sfx = "-s"
    return pfx, sfx


def infer_pos(word: str, sentence: str, pfx: str, sfx: str) -> tuple[str, str]:
    w = word.lower()
    is_neg = pfx.rstrip("-") in NEGATIVE_PREFIXES or sfx in ("-less", "-lessness")
    neg_tag = " (negative)" if is_neg else ""

    if w in NOUN_ONLY_WORDS:
        return "noun" + neg_tag, f"Form a noun{neg_tag} matching the sentence."
    if w in VERB_ONLY_WORDS:
        return "verb" + neg_tag, f"Form a verb{neg_tag} matching the sentence grammar."
    if w in ADJ_ONLY_WORDS:
        return "adjective" + neg_tag, f"Form an adjective{neg_tag} matching the sentence."

    suf_clean = sfx.lstrip("-")
    for suf, pos_base, note in SUFFIX_META:
        if suf_clean == suf:
            if suf in ("ing", "ed"):
                # Disambiguate finite verb/participle vs noun/adj from sentence
                if re.search(r"\b(is|are|was|were|be|been|seem|seemed|feel|felt|very|most|more)\s+______", sentence.lower()):
                    return ("adjective" + neg_tag), f"Add '-{suf}' to form an adjective."
                if re.search(r"\b(have|has|had|was|were|by)\s+______", sentence.lower()):
                    return ("verb (past)" + (", negative" if is_neg else "")), note
            final_pos = pos_base
            if is_neg and "(negative)" not in final_pos and "(plural" not in final_pos:
                final_pos += " (negative)"
            return final_pos, note

    # Sentence heuristic fallback when suffix wasn't matched (e.g. prefix-only or plural -s)
    before = sentence.lower().split("______")[0].strip().split()[-2:] if "______" in sentence else []
    if before and before[-1] in ("to", "will", "can", "could", "must", "should", "would", "didn't", "don't"):
        return "verb" + neg_tag, "Transform the root into a verb fitting the clause."
    if before and before[-1] in ("a", "an", "the", "my", "her", "his", "their", "its", "this", "some", "great", "good"):
        return "noun" + neg_tag, "Transform the root into a noun fitting the clause."
    return "word form" + neg_tag, "Form the exact derivative word fitting the sentence."


def classify_topic(sentence: str, word: str) -> str:
    blob = (sentence + " " + word).lower()
    for topic, kws in TOPIC_KEYWORDS:
        for kw in kws:
            if kw in blob:
                return topic
    return "Daily Life"


def assign_cefr(idx_num: int, word: str, stem: str, pfx: str, sfx: str) -> str:
    w = word.lower()
    st = stem.lower()
    score = 0
    if len(w) >= 11:
        score += 2
    elif len(w) >= 8:
        score += 1
    if pfx != "(none)" and sfx != "(none)":
        score += 1
    if "-" in w:
        score += 2
    # Vowel/stem shifts (e.g. conceive->conception, deep->depth, hot->heat, pursue)
    if st[:3] not in w:
        score += 2
    if idx_num >= 380:
        score += 1
    if score >= 4:
        return "C2"
    if score == 3:
        return "C1"
    if score == 2:
        return "B2"
    return "B1"


def build_grammar_note(stem: str, pfx: str, sfx: str, base_note: str, accepted: list[str]) -> str:
    parts: list[str] = []
    if pfx != "(none)":
        parts.append(f"prefix '{pfx}'")
    if sfx != "(none)":
        parts.append(f"suffix '{sfx}'")
    if parts:
        text = f"Add {' and '.join(parts)} to {stem.upper()}."
    else:
        text = base_note
    if len(accepted) > 1:
        alts = " / ".join(accepted[:2])
        text += f" (Accepts {alts}.)"
    return text


def main() -> None:
    data = json.loads(DATA_PATH.read_text(encoding="utf-8"))
    items: list[dict] = [x for x in data.get("items", []) if not str(x.get("id", "")).startswith("wf_adv_")]
    existing_words: set[str] = set()
    existing_ids: set[str] = set()
    for entry in items:
        existing_ids.add(str(entry.get("id", "")))
        existing_words.add(str(entry.get("word", "")).strip().lower())
        for alt in entry.get("accepted", []):
            existing_words.add(str(alt).strip().lower())

    pdf_rows = parse_pdf_exercises()
    added: list[dict] = []
    for qnum, sentence, stem, ans_raw in pdf_rows:
        primary, accepted = expand_accepted(ans_raw)
        if primary in existing_words or any(a in existing_words for a in accepted):
            continue
        if "______" not in sentence:
            continue

        pfx, sfx = detect_affixes(primary, stem)
        target_pos, pos_note = infer_pos(primary, sentence, pfx, sfx)
        cefr = assign_cefr(qnum, primary, stem, pfx, sfx)
        topic = classify_topic(sentence, primary)
        grammar_note = build_grammar_note(stem, pfx, sfx, pos_note, accepted)
        boss_eligible = (
            (pfx != "(none)" and sfx != "(none)")
            or len(primary) >= 10
            or cefr in ("C1", "C2")
            or "-" in primary
        )
        slug = re.sub(r"[^a-z0-9]+", "_", primary).strip("_")
        item_id = f"wf_adv_{qnum}_{slug}"
        if item_id in existing_ids:
            item_id = f"{item_id}_2"
        existing_ids.add(item_id)
        for a in accepted:
            existing_words.add(a)
        existing_words.add(primary)

        added.append({
            "id": item_id,
            "stem": stem,
            "word": primary,
            "accepted": accepted,
            "cefr": cefr,
            "topic": topic,
            "target_pos": target_pos,
            "prefix_hint": pfx,
            "suffix_hint": sfx,
            "sentence": sentence,
            "grammar_note": grammar_note,
            "ipa": "",
            "boss_eligible": boss_eligible,
        })

    items.extend(added)
    data["items"] = items
    DATA_PATH.write_text(json.dumps(data, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    print(f"Existing preserved: {len(items) - len(added)}")
    print(f"Net new added:      {len(added)}")
    print(f"Total bank size:    {len(items)}")
    print("CEFR distribution: ", Counter(x["cefr"] for x in items))
    print("Topic distribution:", Counter(x["topic"] for x in items))
    print("Boss eligible:     ", Counter(x["boss_eligible"] for x in items))


if __name__ == "__main__":
    main()

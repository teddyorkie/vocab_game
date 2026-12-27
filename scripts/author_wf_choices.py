#!/usr/bin/env python3
"""Offline authoring helper for Word Forge 4-choice options in data/word_formation.json.

Drafts 3 plausible morphological distractors per entry, strictly excluding:
  - the canonical target `word` and every item in `accepted`
  - any sibling entry's `word` / `accepted` sharing the same `stem`
  - duplicates (case-insensitive)

Saves `choices: [target, d1, d2, d3]` into data/word_formation.json and writes
a concise flagged-items report for human spot-checking.
"""

from __future__ import annotations

import argparse
from collections import defaultdict
import json
from pathlib import Path
from typing import Any

ROOT = Path(__file__).resolve().parent.parent
DEFAULT_DATA = ROOT / "data" / "word_formation.json"
DEFAULT_REPORT = ROOT / "scripts" / "wf_choices_review.md"

COMMON_SUFFIXES = [
    "ingly", "edly", "lessly", "fully", "ously", "ively", "ably", "ibly",
    "ation", "ition", "sion", "tion", "ment", "ness", "ance", "ence",
    "ship", "hood", "able", "ible", "less", "ical", "ious", "eous",
    "ity", "ize", "ise", "ify", "ate", "ful", "ous", "ive", "ish",
    "ant", "ent", "ary", "ory", "ing", "ers", "ors", "est", "ion",
    "al", "er", "or", "ed", "en", "ly", "es", "s", "y",
]

ALT_SUFFIX_BY_POS = {
    "noun": ["ment", "ness", "tion", "ity", "ance", "ful", "able", "ous", "ly", "ing"],
    "verb": ["ize", "ify", "ate", "tion", "ment", "ing", "ed", "able", "ive", "ness"],
    "adjective": ["ful", "less", "able", "ous", "ive", "al", "ic", "ness", "ment", "ly"],
    "adverb": ["ly", "ful", "ness", "able", "ive", "ed", "ing", "ment", "ous"],
}

NEG_PREFIXES = ["un", "in", "im", "dis", "ir", "il", "mis", "non"]


def strip_neg_prefix(word: str) -> tuple[str, str]:
    for pref in ("dis", "mis", "non", "un", "in", "im", "ir", "il"):
        if word.startswith(pref) and len(word) - len(pref) >= 4:
            return pref, word[len(pref):]
    return "", word


def guess_base(stem: str, word: str) -> str:
    s = stem.lower().strip()
    if s and len(s) >= 3:
        return s
    _, core = strip_neg_prefix(word.lower())
    for suf in COMMON_SUFFIXES:
        if core.endswith(suf) and len(core) - len(suf) >= 3:
            return core[: -len(suf)]
    return core


def normalize_pos_bucket(target_pos: str) -> str:
    low = target_pos.lower()
    if "adverb" in low:
        return "adverb"
    if "adjective" in low or "adj" in low:
        return "adjective"
    if "verb" in low:
        return "verb"
    return "noun"


def add_suffix_clean(base: str, suffix: str) -> str:
    b = base.lower().strip()
    s = suffix.lower().strip()
    if not b or not s:
        return ""
    if s.startswith(("a", "e", "i", "o", "u")) and b.endswith("e") and len(b) > 3:
        if s not in ("able", "age") or b.endswith(("ce", "ge")):
            return b + s if b.endswith(("ce", "ge")) and s == "able" else b[:-1] + s
        return b[:-1] + s
    if b.endswith("y") and s not in ("ing", "ish", "ist") and len(b) > 2 and b[-2] not in "aeiou":
        return b[:-1] + "i" + s
    if b.endswith("d") and s == "sion":
        return b[:-1] + "sion"
    if b.endswith("t") and s == "tion":
        return b + "ion"
    if b.endswith("e") and s == "tion":
        return b[:-1] + "ation"
    if b.endswith("e") and s == "ly":
        return b + "ly"
    return b + s


def _actual_neg_prefix(entry: dict[str, Any], word: str) -> str:
    ph = str(entry.get("prefix_hint", "")).strip().lower().replace("-", "")
    if ph and ph != "(none)" and ph != "none" and word.startswith(ph) and len(word) - len(ph) >= 3:
        return ph
    pos_raw = str(entry.get("target_pos", "")).lower()
    if "negative" in pos_raw:
        for pref in ("dis", "mis", "non", "un", "in", "im", "ir", "il"):
            if word.startswith(pref) and len(word) - len(pref) >= 4:
                return pref
    return ""


def generate_candidates(entry: dict[str, Any]) -> list[str]:
    stem = str(entry.get("stem", "")).strip().lower()
    word = str(entry.get("word", "")).strip().lower()
    pos_raw = str(entry.get("target_pos", "noun")).lower()
    pos_bucket = normalize_pos_bucket(pos_raw)
    is_neg = "negative" in pos_raw
    base = guess_base(stem, word)

    pref = _actual_neg_prefix(entry, word)
    word_core = word[len(pref):] if pref else word
    cands: list[str] = []

    # 1. If genuinely negative, include at most 1 positive root core first (great ESL trap)
    if is_neg and pref and word_core != word:
        cands.append(word_core)
        # Plus one alternative negative prefix swap
        alt_pref = "in" if pref == "un" else ("un" if pref in ("in", "im", "dis", "ir", "il") else "dis")
        cands.append(alt_pref + word_core)

    # 2. Stem-based POS/suffix variants (primary distractor source)
    for suf in ALT_SUFFIX_BY_POS.get(pos_bucket, ALT_SUFFIX_BY_POS["noun"]):
        variant = add_suffix_clean(base, suf)
        cands.append(variant)
        if is_neg and pref:
            cands.append(pref + variant)

    # 3. Direct suffix swap on word core (never corrupting root start)
    for suf in COMMON_SUFFIXES:
        if word_core.endswith(suf) and len(word_core) - len(suf) >= 3:
            root = word_core[: -len(suf)]
            for alt in ("able", "ful", "less", "ment", "ness", "tion", "ive", "ous", "ly", "ing", "ed", "er"):
                cands.append(add_suffix_clean(root, alt))
            break

    # 4. Bare stem & basic inflections as fallbacks
    cands.extend([
        base,
        add_suffix_clean(base, "ing"),
        add_suffix_clean(base, "ed"),
        add_suffix_clean(base, "er"),
        add_suffix_clean(base, "ly"),
        add_suffix_clean(base, "ness"),
        add_suffix_clean(base, "ment"),
        add_suffix_clean(base, "ful"),
        add_suffix_clean(base, "less"),
        add_suffix_clean(base, "able"),
        add_suffix_clean(base, "ous"),
    ])

    return cands


def author_choices(items: list[dict[str, Any]]) -> tuple[int, list[str]]:
    # Build stem -> forbidden set (all words & accepted forms for that stem)
    stem_forbidden: dict[str, set[str]] = defaultdict(set)
    for it in items:
        s = str(it.get("stem", "")).strip().lower()
        w = str(it.get("word", "")).strip().lower()
        if w:
            stem_forbidden[s].add(w)
        for acc in it.get("accepted", []) or []:
            ac = str(acc).strip().lower()
            if ac:
                stem_forbidden[s].add(ac)

    flagged: list[str] = []
    updated = 0

    for it in items:
        target = str(it.get("word", "")).strip()
        target_low = target.lower()
        stem = str(it.get("stem", "")).strip().lower()
        if not target_low:
            flagged.append(f"- `{it.get('id', '?')}`: empty target word")
            continue

        forbidden = set(stem_forbidden.get(stem, set()))
        forbidden.add(target_low)

        picked: list[str] = []
        seen_low: set[str] = {target_low}

        for raw in generate_candidates(it):
            c = raw.strip().lower()
            if len(c) < 3 or not c.replace("-", "").isalpha():
                continue
            if c in forbidden or c in seen_low:
                continue
            # Avoid clunky double-suffixes
            if any(bad in c for bad in ("eded", "inging", "lyly", "nessness", "mentment", "ii", "eee")):
                continue
            if c.endswith("y") and c.endswith(("lyy", "iy")):
                continue
            seen_low.add(c)
            picked.append(c)
            if len(picked) == 3:
                break

        if len(picked) < 3:
            flagged.append(f"- `{it.get('id', '?')}` ({target}): only {len(picked)} distractors found")
            continue

        it["choices"] = [target] + picked
        updated += 1

        # Flag entries worth a quick human spot-check
        reasons: list[str] = []
        if len(stem) <= 3:
            reasons.append("short stem")
        if any(len(d) > len(target) + 7 for d in picked):
            reasons.append("long distractor")
        if " " in target or "-" in target:
            reasons.append("multi-part target")
        if reasons:
            flagged.append(f"- `{it.get('id', '?')}` (`{target}`, stem `{stem}`): {it['choices']} — *{', '.join(reasons)}*")

    return updated, flagged


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--data", type=Path, default=DEFAULT_DATA)
    parser.add_argument("--report", type=Path, default=DEFAULT_REPORT)
    parser.add_argument("--dry-run", action="store_true")
    args = parser.parse_args()

    payload = json.loads(args.data.read_text(encoding="utf-8"))
    items = payload.get("items", [])
    updated, flagged = author_choices(items)

    if not args.dry_run:
        args.data.write_text(json.dumps(payload, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")

    report_lines = [
        "# Word Forge `choices` Authoring Review",
        "",
        f"- Total entries: **{len(items)}**",
        f"- Entries with 4 choices authored: **{updated}**",
        f"- Flagged for spot-check: **{len(flagged)}**",
        "",
        "## Flagged Entries",
        "",
    ]
    report_lines.extend(flagged if flagged else ["- None!"])
    args.report.write_text("\n".join(report_lines) + "\n", encoding="utf-8")
    print(f"Authored choices for {updated}/{len(items)} entries. Flagged: {len(flagged)}. Report: {args.report}")


if __name__ == "__main__":
    main()

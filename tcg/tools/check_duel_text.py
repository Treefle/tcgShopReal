#!/usr/bin/env python3
"""Checks that every card's rules text is something the duel engine runs.

Mirrors the sentence rules in scripts/duel/card_rules.gd (DESIGN.md §20, §21).
Run from the tcg folder: python3 tools/check_duel_text.py
Exits 1 if any card has a sentence the engine would ignore.
"""
import glob
import re
import sys
from collections import Counter

KEYWORDS = {"Taunt", "Haste", "Ward", "Lifelink", "Fortify"}
TRIGGERS = {
    "On play": "on_play",
    "On attack": "on_attack",
    "At end of turn": "end_of_turn",
    "Whenever an opponent's character enters": "enemy_enters",
    "Whenever an opponent plays a spell": "enemy_spell",
    "When this dies": "dies",
}
EFFECTS = [
    ("hero_damage", r"^Deal (\d+) damage to opponent's hero$"),
    ("target_damage", r"^Deal (\d+) damage to target character$"),
    ("entering_damage", r"^Deal (\d+) damage to that character$"),
    ("paralyze", r"^Paralyze target character$"),
    ("draw_if_character", r"^Draw a card if you control a character$"),
    ("draw_if_hand_below", r"^Draw a card if you have less than (\d+) cards$"),
    ("draw", r"^Draw a card$"),
    ("gain_life", r"^Gain (\d+) life$"),
    ("buff_temp", r"^Give a character \+(\d+)/\+(\d+) until end of turn$"),
    ("buff_permanent", r"^Give a character \+(\d+)/\+(\d+) permanently$"),
    ("def_temp", r"^Give a character \+(\d+) DEF until end of turn$"),
    ("token", r"^Create a (\d+)/(\d+) token$"),
    ("return_from_discard", r"^Return a card from your discard pile to your hand$"),
    ("spell_discount", r"^Reduce the cost of your next spell by (\d+)$"),
    ("give_ward", r"^Give a character Ward$"),
    ("team_ward", r"^Give your other characters Ward$"),
    ("counter", r"^Put a counter on this card$"),
]
TYPES = {"0": "character", "1": "spell", "2": "item", "3": "energy", "4": "location"}


def field(text, key, default=""):
    m = re.search(r"^" + key + r" = (.*)$", text, re.M)
    if not m:
        return default
    value = m.group(1)
    if value.startswith('"'):
        value = value[1:-1].replace('\\"', '"')
    return value


def split_sentences(text):
    out = []
    for part in text.replace("\\n", " ").replace("\n", " ").strip().split(". "):
        s = part.strip()
        if s.endswith("."):
            s = s[:-1].strip()
        if s:
            out.append(s)
    return out


def parse(text, is_character):
    keywords, abilities, unknown = [], [], []
    trigger = "" if is_character else "on_play"
    for raw in split_sentences(text):
        sentence = raw
        if sentence in KEYWORDS:
            keywords.append(sentence)
            continue
        if ":" in sentence:
            prefix, rest = sentence.split(":", 1)
            if prefix.strip() in TRIGGERS:
                trigger = TRIGGERS[prefix.strip()]
                sentence = rest.strip()
        kind = next((k for k, pat in EFFECTS if re.match(pat, sentence)), None)
        if kind is None or not trigger:
            unknown.append(raw)
            continue
        abilities.append((trigger, kind))
    return keywords, abilities, unknown


def main():
    problems = 0
    usage = Counter()
    cards = sorted(glob.glob("resources/cards/*.tres"))
    for path in cards:
        text = open(path, encoding="utf-8").read()
        ctype = TYPES.get(field(text, "card_type", "0"), "?")
        desc = field(text, "duel_text") or field(text, "description")
        keywords, abilities, unknown = parse(desc, ctype == "character")
        for k in keywords:
            usage["keyword " + k] += 1
        for trig, kind in abilities:
            usage[f"{trig}: {kind}"] += 1
        if ctype != "character" and keywords:
            print(f"{path}: keywords on a non-character are ignored: {keywords}")
            problems += 1
        if ctype != "character" and any(t != "on_play" for t, _ in abilities):
            print(f"{path}: spells and items only use On play: {abilities}")
            problems += 1
        if unknown:
            print(f"{path}: not run by the duel engine: {unknown}")
            problems += 1
        if ctype == "energy":
            print(f"{path}: energy cards were removed (§39.6)")
            problems += 1
    print(f"{len(cards)} cards checked, {problems} problem(s).")
    for key, count in sorted(usage.items()):
        print(f"  {count:3d}  {key}")
    return 1 if problems else 0


if __name__ == "__main__":
    sys.exit(main())

"""Compiles data/enchants.json: the enchant ID each enchanting spell or enchant item puts on a
piece of gear, so a worn item's enchant (the second number in its item link) can be matched to
a planned enchant. Factual IDs only, from OneForAll's enchant table (itself generated from the
WoW Forever client database).

    python3 -I tools/extract-enchants.py <path to OneForAll/Data/Enchants.lua>
"""
import json, os, re, sys

src = open(sys.argv[1], encoding="utf-8").read()
start = src.index("FLT.ENCHANT_OPTIONS = {")
spells, items = {}, {}
for line in src[start:].splitlines():
    e = re.search(r"\be = (\d+)", line)
    if not e:
        continue
    enchant = int(e.group(1))
    s = re.search(r"\bs = (\d+)", line)
    i = re.search(r"\bi = (\d+)", line)
    if s:
        spells[s.group(1)] = enchant
    if i:
        items[i.group(1)] = enchant
out = {"_note": "Compiled by tools/extract-enchants.py from OneForAll 6.18.0 (Data/Enchants.lua, generated from "
                "the WoW Forever client database): recipe spell or enchant item -> the enchant ID it applies.",
       "spells": spells, "items": items}
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "enchants.json")
with open(path, "w", encoding="utf-8") as f:
    json.dump(out, f, indent=1, sort_keys=True)
    f.write("\n")
print(len(spells), "spells,", len(items), "items")

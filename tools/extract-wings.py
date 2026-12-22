"""Compiles data/wings.json: which wing of a split dungeon each item drops in, and Dire Maul
North's tribute items, from AtlasLoot Classic's dungeon tables (factual item IDs only).

    python3 -I tools/extract-wings.py <path to AtlasLootClassic_DungeonsAndRaids/data.lua>

An item AtlasLoot lists in more than one wing of the same dungeon gets no wing (it shows on the
dungeon's "(any wing)" card). Shared tables (Dire Maul books, keys) aren't inline and are left out.
"""
import json, os, re, sys

TABLES = {  # AtlasLoot table -> (zone, wing)
    "LowerBlackrockSpire": (1583, "Lower"), "UpperBlackrockSpire": (1583, "Upper"),
    "DireMaulEast": (2557, "East"), "DireMaulWest": (2557, "West"), "DireMaulNorth": (2557, "North"),
    "ScarletMonasteryGraveyard": (796, "Graveyard"), "ScarletMonasteryLibrary": (796, "Library"),
    "ScarletMonasteryArmory": (796, "Armory"), "ScarletMonasteryCathedral": (796, "Cathedral"),
}

src = open(sys.argv[1], encoding="utf-8").read()
starts = [(m.start(), m.group(1)) for m in re.finditer(r'^data\["([^"]+)"\] = \{', src, re.M)]
wings, tribute = {}, set()
for i, (start, name) in enumerate(starts):
    if name not in TABLES:
        continue
    end = starts[i + 1][0] if i + 1 < len(starts) else len(src)
    block = src[start:end]
    zone, wing = TABLES[name]
    # Each entry of the items list starts with "\t\t{ -- Tag".
    for entry in re.split(r'\n\t\t\{ --', block)[1:]:
        title = re.search(r'name = AL\["([^"]+)"\]', entry)
        ids = {int(x) for x in re.findall(r'^\t+\{ *\d+, *(\d+)', entry, re.M)}
        for item in ids:
            wings.setdefault((zone, item), set()).add(wing)
        if title and title.group(1) == "Tribute":
            tribute |= ids

out = {"_note": "Compiled by tools/extract-wings.py from AtlasLoot Classic Forever 1.7.3 "
                "(AtlasLootClassic_DungeonsAndRaids/data.lua): item IDs per wing of Blackrock Spire, "
                "Dire Maul and Scarlet Monastery, and the items in Dire Maul North's tribute chest. "
                "Items listed in more than one wing are left out.",
       "wings": {}, "tribute": sorted(tribute)}
for (zone, item), found in sorted(wings.items()):
    if len(found) == 1:
        out["wings"].setdefault(str(zone), {})[str(item)] = next(iter(found))
path = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "data", "wings.json")
with open(path, "w", encoding="utf-8") as f:
    json.dump(out, f, indent=1, sort_keys=True)
    f.write("\n")
print({z: len(v) for z, v in out["wings"].items()}, "tribute", len(out["tribute"]),
      "dropped (several wings):", sum(1 for v in wings.values() if len(v) > 1))

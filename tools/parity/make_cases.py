"""Writes the parity test cases for whole plans: random but realistic plans from a fixed seed, so
the files are the same every run. Rerun after changing the master data or this script:

    python3 tools/parity/make_cases.py

Plans cover every source type (bosses by name and crafts with no recipe too), Hardcore and bank characters, dropped professions and their
replacements, ignored challenges, effort ratings (one malformed), shared stops so the shopping list
has ties to sort, and plans with no characters at all."""
import json, os, random

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
M = json.load(open(os.path.join(ROOT, "data", "master.json"), encoding="utf-8"))
rng = random.Random(1966)

CLASSES = [c[0] for c in M["CLASSES"]]
PRIMARY = [c[0] for c in M["CRAFT"]] + M["GATHER"]
SKILL_LINES = [int(k) for k in M["SKILLS"]]
ZONES = [int(k) for k in M["ZONES"]]
# The challenge list as tools/build-data.js builds it.
CHALLENGES = (["cls:%s:%d" % (c, l[0]) for c in CLASSES for l in M["LV"]]
              + ["prof:%s:%d" % (p[0], s[0]) for p in M["CRAFT"] for s in M["SK"]]
              + ["rank:%d" % r[0] for r in M["RANKS"]]
              + [t[0] for k in ("pvp", "dng", "raid", "adv") for t in M["TOGGLES"][k]])
assert len(CHALLENGES) == M["TOTAL"]
TAGS = [t[0] for t in M["EFFORT_TAGS"]]
NAMES = ["Soul", "Udder", "anna", "Anna", "Bob", "Zed", "Kael", "Mira", "Thrall", "brew"]

def pick(seq): return rng.choice(seq)
def maybe(p): return rng.random() < p
def near(values, lo, hi):
    """A value near one of the thresholds, or anywhere."""
    if maybe(0.6):
        return max(lo, min(hi, pick(values) + pick([-1, 0, 0, 1])))
    return rng.randint(lo, hi)

def prof():
    if maybe(0.25): return {"p": "", "skill": 0, "goal": 300}
    p = {"p": pick(PRIMARY), "skill": 0 if maybe(0.1) else near([150, 225, 300], 0, 300), "goal": pick([0, 150, 225, 300, rng.randint(0, 300)]), "drop": maybe(0.3)}
    if p["drop"] and maybe(0.7):
        p["after"] = {"p": pick(PRIMARY + [""]), "skill": 0 if maybe(0.2) else near([150, 225, 300], 0, 300), "goal": pick([0, 150, 225, 300, 300])}
    return p

def source(spells, npcs, zones):
    kind = pick(["craft", "craft", "vendor", "drop", "zonedrop", "quest", "rep", "other"])
    cost = None
    if maybe(0.5):
        cost = {"copper": rng.randint(1, 500000)} if maybe(0.6) else {"cur": pick([1, 2, 3]), "amt": rng.randint(1, 200)}
    if kind == "craft":
        # spell 0: crafted with no recipe given (the addon's form allows it)
        return {"t": "craft", "spell": 0 if maybe(0.1) else pick(spells), "skill": pick(SKILL_LINES + [999]),
                "reag": [[pick([2589, 2592, 4306, 14047]), rng.randint(1, 8)] for _ in range(rng.randint(0, 3))]}
    if kind == "vendor":
        return {"t": "vendor", "npc": pick(npcs), "zone": pick(zones + [0]), "cost": cost or {"copper": 100}}
    if kind == "drop":
        # a boss with no known NPC ID is named instead (the addon's raid bosses)
        if maybe(0.15): return {"t": "drop", "boss": pick(["Chillhowl", "Bandalar"]), "zone": pick(zones + [0])}
        return {"t": "drop", "npc": pick(npcs), "zone": pick(zones + [0])}
    if kind == "zonedrop":
        return {"t": "zonedrop", "zone": pick(zones)}
    if kind == "quest":
        return {"t": "quest", "quest": rng.randint(1, 9000), "zone": pick(zones + [0, 0])}
    if kind == "rep":
        return {"t": "rep", "faction": pick([59, 529, 576, 609]), "standing": pick(["Honored", "Revered", "Exalted", ""]), "cost": cost}
    return {"t": "other", "raw": "something"}

def char(i, spells, npcs, zones):
    c = {"id": "x%d" % i, "name": pick(NAMES), "cls": pick(CLASSES), "level": near([25, 45, 60, 20, 40, 56], 0, 60),
         "levelGoal": pick([0, 25, 45, 60, 60, rng.randint(0, 60)]), "profs": [prof(), prof()],
         "firstAid": pick(["", "Levelling", "Max"]), "fishing": pick(["", "Levelling", "Max"]), "cooking": pick(["", "Levelling", "Max"]),
         "rank": pick([0, 0, 3, 7, 10, rng.randint(0, 14)]), "rankGoal": pick([0, 0, 3, 7, 10, 13, 14]),
         "hc": maybe(0.15), "noLegacy": maybe(0.1), "noProfs": maybe(0.12), "t": {}, "effort": {}, "recipes": {}}
    for _ in range(rng.randint(0, 8)):
        c["t"][pick(CHALLENGES)] = pick(["done", "plan", "plan", "ignore"])
    if maybe(0.1): c["t"]["nonsense:1"] = "plan"
    for _ in range(rng.randint(0, 4)):
        c["effort"][pick(CHALLENGES)] = pick(TAGS + (["z"] if maybe(0.1) else []))
    # A malformed rating on a challenge in a chain of prerequisites.
    if maybe(0.15):
        c["effort"][pick(["cls:%s:45" % c["cls"], "cls:%s:25" % c["cls"], "dng:2", "foh:7", "rank:7"])] = "z"
    for _ in range(rng.randint(0, 6)):
        c["recipes"][str(pick(spells))] = maybe(0.75)
    pieces = []
    for slot in rng.sample(M["GEAR_SLOTS"], rng.randint(0, 9)):
        pieces.append({"k": "e" if maybe(0.2) else "g", "slot": slot, "idType": pick(["item", "item", "spell"]),
                       "id": rng.randint(1000, 30000), "src": source(spells, npcs, zones), "have": maybe(0.25)})
    c["gear"] = {"link": "", "src": "", "pieces": pieces}
    if maybe(0.15):
        c["gearLists"] = [{"name": "Phase 1", "pieces": pieces[:2]}, "junk"]
    return c

def plan(size=None):
    spells = rng.sample(range(2000, 26000), 6)
    npcs = rng.sample(range(100, 15000), 4)
    zones = rng.sample(ZONES, 4) + [99999]
    n = rng.randint(0, 7) if size is None else size
    account = {"name": "", "faction": pick(["", "Horde", "Alliance"]), "ruleset": "Normal", "notes": "",
               "zones": {}, "recipeSkill": {}, "currencies": {}, "effort": {}}
    if maybe(0.3): account["zones"][str(zones[-1])] = {"n": "Somewhere New", "t": pick(["D", "R", "W"])}
    if maybe(0.3): account["currencies"]["2"] = "Honor Marks"
    for s in spells:
        if maybe(0.4): account["recipeSkill"][str(s)] = pick([1, 100, 200, 275, 300])
    for _ in range(rng.randint(0, 4)):
        account["effort"][pick(CHALLENGES)] = pick(TAGS)
    if maybe(0.15): account["effort"][pick(["cls:Mage:25", "cls:Warrior:45", "dng:1", "foh:4", "rank:3"])] = pick(["z", "h"])
    return {"v": 2, "chars": [char(i, spells, npcs, zones) for i in range(n)], "account": account}, spells

def write(name, cases):
    path = os.path.join(ROOT, "tests", "cases", name)
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w", encoding="utf-8") as f:
        # One case per line: compact, and a diff still shows which cases changed.
        f.write("[\n" + ",\n".join(json.dumps(c, sort_keys=True, separators=(",", ":")) for c in cases) + "\n]")
        f.write("\n")
    print("wrote %s: %d cases" % (name, len(cases)))

plans = [{"S": plan(0)[0]}] + [{"S": plan()[0]} for _ in range(39)]
write("plans.json", plans)

# Each plan once, with every Who and a few categories and ratings to run it with.
suggestions = []
for _ in range(30):
    S, _ = plan(rng.randint(1, 7))
    ids = [c["id"] for c in S["chars"]]
    runs = []
    for who in ["any"] + ids:
        for cat in ["all", pick(["cls", "prof", "pvp", "dng", "raid", "adv"])]:
            run = {"who": who, "cat": cat}
            if maybe(0.3): run["ratingWho"] = pick(["any"] + ids)
            runs.append(run)
    suggestions.append({"S": S, "runs": runs})
suggestions.append({"S": plan(0)[0], "runs": [{"who": "any", "cat": "all"}]})
# Hand-written: a malformed rating on a challenge whose prerequisite is still open is never lifted.
def lone(cls, level, effort, account_effort=None):
    S, _ = plan(0)
    c = char(0, [9999], [1], [1])
    c.update({"cls": cls, "level": level, "levelGoal": 0, "effort": effort, "t": {}, "noLegacy": False, "noProfs": maybe(0.1), "hc": False})
    S["chars"] = [c]
    if account_effort: S["account"]["effort"] = account_effort
    return S
for S in [lone("Mage", 5, {"cls:Mage:45": "z"}), lone("Warrior", 10, {"dng:2": "z"}),
          lone("Rogue", 12, {}, {"cls:Rogue:60": "z"}), lone("Priest", 30, {"rank:7": "z", "rank:3": "h"})]:
    suggestions.append({"S": S, "runs": [{"who": "any", "cat": "all"}, {"who": "x0", "cat": "all"}]})
write("advisor/suggestions.json", suggestions)

views = []
for _ in range(25):
    S, _ = plan(rng.randint(1, 7))
    ids = [c["id"] for c in S["chars"]]
    for who in ["any", pick(ids)]:
        views.append({"S": S, "who": who, "cat": pick(["all", "all", "cls", "prof", "pvp", "dng", "raid", "adv"])})
write("advisor/views.json", views)

apply = []
for _ in range(80):
    S, _ = plan(rng.randint(0, 6))
    ids = [c["id"] for c in S["chars"]] or ["any"]
    apply.append({"S": S, "who": pick(["any", "any", pick(ids)]), "picks": [rng.randint(0, 40) for _ in range(rng.randint(1, 12))]})
write("advisor/apply.json", apply)

crafting = []
for _ in range(30):
    S, spells = plan(rng.randint(0, 7))
    crafting.append({"S": S, "recipes": [[pick(spells), pick(SKILL_LINES + [999])] for _ in range(6)]})
write("gear/crafting.json", crafting)

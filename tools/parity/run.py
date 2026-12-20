"""Parity tests: the website's functions and the addon's ports must give identical results.

Each suite names a website function, the helpers it needs, the addon function that ports it, and
a file of inputs in tests/cases/. Run by tools/stub/run.py after the addon's own tests."""
import json, os, subprocess

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))

def same(value): return value

def account_summary(result):
    """account() returns whole characters as credit; compare by their IDs instead."""
    res = {k: [v["status"], (v.get("credit") or {}).get("id")] for k, v in result["res"].items()}
    return {"res": res, "earned": result["earned"], "proj": result["proj"]}

PLAN = "num,blankAfter,blankProf,blankGear,normGear,blankChar,blankAccount,normChar,normState,allProfs,charStatus,account"
ADVISOR = PLAN + ",charById,levelCost,effortLabel,tagOf,effortOverride,levelOf,advChars,bestForLevel,advPrereqs,advSuggestions"
GEAR = PLAN + ",zoneInfo,nameOf,fallbackName,textName,stopOf,shoppingList,sumCosts,recipeReq,profOf,craftStatus,wantedRecipes"

SUITES = [
    # website function, its helpers, addon function, inputs, how to compare the result
    ("normState", "num,blankAfter,blankProf,blankGear,normGear,blankChar,blankAccount,normChar",
     "NS.State.Normalize", "tests/cases/state/normState.json", same),
    ("charStatus", "allProfs", "NS.Legacy.CharStatus", "tests/cases/legacy/charStatus.json", same),
    ("account", "allProfs,charStatus", "NS.Legacy.Account", "tests/cases/legacy/account.json", account_summary),
    # Adapters (tools/parity/adapters.js and .lua) for functions that need the whole plan.
    ("t_contributions", PLAN + ",contributions", "PARITY.contributions", "tests/cases/plans.json", same),
    ("t_legacySummary", PLAN + ",legacySummary", "PARITY.legacySummary", "tests/cases/plans.json", same),
    ("t_profCoverage", PLAN + ",profCoverage", "PARITY.profCoverage", "tests/cases/plans.json", same),
    ("t_advSuggestions", ADVISOR, "PARITY.advSuggestions", "tests/cases/advisor/suggestions.json", same),
    ("t_advView", ADVISOR + ",advCounts,advView", "PARITY.advView", "tests/cases/advisor/views.json", same),
    ("t_applyAdvice", ADVISOR + ",applyAdvice", "PARITY.applyAdvice", "tests/cases/advisor/apply.json", same),
    ("t_shoppingList", GEAR, "PARITY.shoppingList", "tests/cases/plans.json", same),
    ("t_crafting", GEAR, "PARITY.crafting", "tests/cases/gear/crafting.json", same),
    ("t_parseSources", "parseSources,parseSource", "PARITY.parseSources", "tests/cases/gear/sources.json", same),
]
ADAPTERS = os.path.join(ROOT, "tools", "parity", "adapters.lua")

def website(function, helpers, inputs_path):
    with open(os.path.join(ROOT, inputs_path), encoding="utf-8") as f:
        out = subprocess.run(["node", os.path.join(ROOT, "tools", "parity", "website.js"), function, helpers],
                             stdin=f, capture_output=True, text=True, check=True)
    return json.loads(out.stdout)

def to_lua(lua, value):
    if isinstance(value, dict):
        t = lua.table()
        for k, v in value.items():
            if v is not None: t[k] = to_lua(lua, v)
        return t
    if isinstance(value, list):
        t = lua.table()
        for i, v in enumerate(value):
            if v is not None: t[i + 1] = to_lua(lua, v)
        return t
    return value

def from_lua(value):
    if hasattr(value, "items") and not isinstance(value, dict):
        items = dict(value.items())
        if items and all(isinstance(k, (int, float)) for k in items) and sorted(items) == list(range(1, len(items) + 1)):
            return [from_lua(items[i]) for i in range(1, len(items) + 1)]
        return {str(k) if not isinstance(k, str) else k: from_lua(v) for k, v in items.items()}
    if isinstance(value, float) and value.is_integer(): return int(value)
    return value

def canonical(value):
    """JSON's null and a missing key are the same; so are an empty list and an empty object."""
    if isinstance(value, dict):
        out = {k: canonical(v) for k, v in value.items() if v is not None}
        return out
    if isinstance(value, list):
        return [canonical(v) for v in value] if value else {}
    if isinstance(value, float) and value.is_integer(): return int(value)
    return value

def run(fresh):
    failures, count = [], 0
    for function, helpers, port, inputs_path, project in SUITES:
        inputs = json.load(open(os.path.join(ROOT, inputs_path), encoding="utf-8"))
        expected = website(function, helpers, inputs_path)
        for i, (case, want) in enumerate(zip(inputs, expected)):
            count += 1
            lua, _ = fresh()
            lua.execute("local n = 0; NS = rawget(_G, 'TEST_NS'); NS.State.NewId = function() n = n + 1; return 'c' .. n end")
            lua.execute(open(ADAPTERS, encoding="utf-8").read())
            got = project(from_lua(lua.eval(port)(to_lua(lua, case))))
            want = project(want)
            label = "parity %s case %d" % (function, i + 1)
            if canonical(got) != canonical(want):
                failures.append(label)
                print("  FAIL " + label)
                print("       website: " + json.dumps(canonical(want), sort_keys=True)[:600])
                print("       addon:   " + json.dumps(canonical(got), sort_keys=True)[:600])
            else:
                print("  ok   " + label)
    return count, failures

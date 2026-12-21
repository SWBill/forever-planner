"""Runs Game Plan's tests in the stand-in game (tools/stub/wow.lua) under real Lua 5.1.

    pip install lupa      then      python3 tools/stub/run.py

Every test function in tests/addon/*.lua runs in a fresh Lua state with the addon freshly
loaded, so tests can't affect each other. Also fails if the addon leaves any global behind
beyond the ones ADDON_DESIGN.md allows."""
import glob, os, subprocess, sys
from lupa import lua51

ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
ADDON_DIR = os.path.join(ROOT, "addon", "GamePlan")
STUB = open(os.path.join(ROOT, "tools", "stub", "wow.lua"), encoding="utf-8").read()
import re
# ADDON_DESIGN.md section 0: saved data, the slash command, the TOC's compartment functions, and
# the names the game needs: the window (for Escape), the minimap button and our font objects.
ALLOWED_GLOBALS = {"GamePlanDB", "SLASH_GAMEPLAN1", "GamePlanFrame", "GamePlanMinimapButton",
    "GamePlan_OnAddonCompartmentClick", "GamePlan_OnAddonCompartmentEnter", "GamePlan_OnAddonCompartmentLeave"}
ALLOWED_PATTERN = re.compile(r"^GamePlanFont_[a-z]+$")

def toc_files():
    lines = open(os.path.join(ADDON_DIR, "GamePlan.toc"), encoding="utf-8").read().splitlines()
    return [l.strip().replace("\\", "/") for l in lines if l.strip() and not l.startswith("#")]

def fresh():
    lua = lua51.LuaRuntime(unpack_returned_tuples=True)
    lua.execute(STUB)
    before = set(lua.eval("(function() local t = {} for k in pairs(_G) do t[#t+1] = k end return t end)()").values())
    load = lua.eval("""function(path, source)
        local chunk, err = loadstring(source, '@' .. path)
        if not chunk then error(err, 0) end
        TEST_NS = rawget(_G, 'TEST_NS') or {}
        chunk('GamePlan', TEST_NS)
    end""")
    for f in toc_files():
        load(f, open(os.path.join(ADDON_DIR, f), encoding="utf-8").read())
    return lua, before

def leaked(lua, before):
    after = set(lua.eval("(function() local t = {} for k in pairs(_G) do t[#t+1] = k end return t end)()").values())
    return sorted(k for k in after - before - ALLOWED_GLOBALS if k != "TEST_NS" and not ALLOWED_PATTERN.match(k))

def wording():
    """Every L.KEY the addon uses is defined in Locale/enUS.lua, none twice, and none left over:
    a missing key would show its name in game instead of words."""
    locale = open(os.path.join(ADDON_DIR, "Locale", "enUS.lua"), encoding="utf-8").read()
    defined = re.findall(r"^L\.([A-Z0-9_]+)\s*=", locale, re.M)
    used = set()
    for f in toc_files():
        used |= set(re.findall(r"\bL\.([A-Z0-9_]+)", open(os.path.join(ADDON_DIR, f), encoding="utf-8").read()))
    # A key named in a string (Style's text size presets) is used through L[name].
    for f in toc_files():
        if f != os.path.join("Locale", "enUS.lua"):
            used |= set(re.findall(r'"([A-Z][A-Z0-9_]+)"', open(os.path.join(ADDON_DIR, f), encoding="utf-8").read())) & set(defined)
    missing = sorted(used - set(defined))
    unused = sorted(set(defined) - used)
    twice = sorted(k for k in set(defined) if defined.count(k) > 1)
    return "; ".join(filter(None, ["not defined: " + ", ".join(missing) if missing else "",
                                   "never used: " + ", ".join(unused) if unused else "",
                                   "defined twice: " + ", ".join(twice) if twice else ""]))

# Characters the game's fonts draw: Latin-1, plus the dash seen working in game. Anything else
# (an arrow, a warning sign) shows as a square.
FONT_EXTRAS = set("\u2014")

def glyphs():
    bad = []
    for f in toc_files():
        for n, line in enumerate(open(os.path.join(ADDON_DIR, f), encoding="utf-8"), 1):
            for ch in line:
                if ord(ch) > 0xFF and ch not in FONT_EXTRAS and not line.lstrip().startswith("--"):
                    bad.append("%s:%d %r" % (f, n, ch))
    return ", ".join(bad[:10])

def main():
    failures, count = [], 0
    for path in sorted(glob.glob(os.path.join(ROOT, "tests", "addon", "*.lua"))):
        source = open(path, encoding="utf-8").read()
        probe, _ = fresh()
        names = sorted(probe.execute(source).keys())
        for name in names:
            count += 1
            lua, before = fresh()
            tests = lua.execute(source)
            label = os.path.basename(path) + " :: " + name
            try:
                tests[name](lua.eval("rawget(_G, 'TEST_NS')"))
                errors = list(lua.eval("STUB.errors").values())
                if errors: raise AssertionError("errors reached the error handler: " + "; ".join(errors))
                extra = leaked(lua, before)
                if extra: raise AssertionError("globals left behind: " + ", ".join(extra))
                print("  ok   " + label)
            except Exception as e:
                failures.append(label); print("  FAIL " + label + "\n       " + str(e).replace("\n", "\n       "))
    sys.path.insert(0, os.path.join(ROOT, "tools", "parity"))
    import run as parity
    n, parity_failures = parity.run(fresh)
    count += n; failures += parity_failures
    count += 1
    bad = glyphs()
    if bad: failures.append("glyphs"); print("  FAIL characters the game's fonts can't draw: " + bad)
    else: print("  ok   every character drawn is one the game's fonts have")
    count += 1
    problems = wording()
    if problems: failures.append("wording"); print("  FAIL wording: " + problems)
    else: print("  ok   every wording key is defined once and used")
    count += 1
    loc = subprocess.run(["node", os.path.join(ROOT, "tools", "build-locations.js"), "--check"], capture_output=True, text=True)
    if loc.returncode: failures.append("location data"); print("  FAIL location data: " + loc.stderr.strip())
    else: print("  ok   location data is up to date")
    check = subprocess.run(["node", os.path.join(ROOT, "tools", "build-data.js"), "--check"], capture_output=True, text=True)
    count += 1
    if check.returncode: failures.append("master data"); print("  FAIL master data: " + check.stderr.strip())
    else: print("  ok   master data is up to date in both copies")
    print("\n%d tests, %d failed" % (count, len(failures)))
    sys.exit(1 if failures else 0)

if __name__ == "__main__":
    main()

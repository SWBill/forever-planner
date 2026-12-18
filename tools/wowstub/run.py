"""Loads the addon in the stand-in game (wow.lua) and clicks through it.
Run: python3 tools/wowstub/run.py     (needs: pip install lupa)"""
import os, sys
from lupa import luajit21 as lupa

HERE = os.path.dirname(os.path.abspath(__file__))
ADDON = os.path.join(HERE, "..", "..", "addon", "ForeverLegacyPlanner")
lua = lupa.LuaRuntime(unpack_returned_tuples=True)
lua.execute(open(os.path.join(HERE, "wow.lua")).read())
sys.path.insert(0, HERE)
import render
stub = lua.eval("STUB")
stub.measure = lambda path, size, text: render.measure(path, size, text)
stub.lines = lambda path, size, text, width: render.lines(path, size, text, width)

files = [l.strip() for l in open(os.path.join(ADDON, "ForeverLegacyPlanner.toc")) if l.strip() and not l.startswith("#")]
loader = lua.eval("""function(path, chunk) local f, err = loadstring(chunk, '@' .. path)
    if not f then error(err) end; NS = NS or {}; f('ForeverLegacyPlanner', NS) end""")
for f in files:
    p = os.path.join(ADDON, f.replace("\\", "/"))
    loader(f, open(p).read())

SCENARIO = r"""
local ns = NS
local fails = {}
local function try(label, fn, ...)
    local count = 0
    debug.sethook(function() count = count + 1; if count > 20000 then debug.sethook(); error("runaway: " .. debug.traceback(), 2) end end, "", 1000)
    local ok, err = pcall(fn, ...)
    debug.sethook()
    if not ok then table.insert(fails, label .. ": " .. tostring(err)) end
end
local function settle() STUB.runTimers() end

STUB.fire("ADDON_LOADED", "ForeverLegacyPlanner")
STUB.fire("PLAYER_LOGIN")
assert(ns.db and ns.db.ui.textSize == 14, "defaults not loaded")

try("open", SlashCmdList.FOREVERLEGACYPLANNER, "")
assert(ns.UI.IsShown(), "window did not open")
for _, key in ipairs({ "roster", "char", "gear", "profs", "legacy", "data", "settings" }) do
    try("tab " .. key, ns.UI.Open, key)
    local spec = ns.UI.pages[key]
    for _, s in ipairs(spec.subs or {}) do try("sub " .. key .. "/" .. s.key, ns.UI.Open, key, s.key) end
end
try("help", SlashCmdList.FOREVERLEGACYPLANNER, "help")
try("link", SlashCmdList.FOREVERLEGACYPLANNER, "link")
try("sync tab", ns.UI.Open, "sync")
try("unlink", SlashCmdList.FOREVERLEGACYPLANNER, "unlink")

-- every text size and window size at the extremes, on every page
for _, combo in ipairs({ { 10, 50 }, { 20, 50 }, { 20, 150 }, { 10, 150 }, { 14, 100 } }) do
    ns.db.ui.textSize, ns.db.ui.scale = combo[1], combo[2]
    try("style " .. combo[1] .. "/" .. combo[2], ns.Fire, "STYLE")
    for _, key in ipairs({ "roster", "char", "settings" }) do try("tab at style " .. key, ns.UI.Open, key) end
end

-- each font, in every slot
for _, f in ipairs(ns.Fonts.List()) do
    for _, slot in ipairs({ "body", "heading", "number" }) do
        ns.db.ui.fonts[slot] = f.key
        try("font " .. f.key, ns.Fire, "STYLE")
    end
end
ns.db.ui.fonts = { body = "flp:sourcesans", heading = "flp:cinzel", number = "flp:sourcesans" }
ns.Fire("STYLE")

-- click everything on the settings page twice (second click confirms the reset button)
ns.UI.Open("settings")
local window = ForeverLegacyPlannerWindow
local function isClose(b)
    for _, c in ipairs(b.children) do if c.texture and c.texture:find("Close") then return true end end
end
local clicked, picked = 0, 0
for round = 1, 2 do
    local i = 1
    while true do
        local list = {}
        for _, b in ipairs(STUB.clickables(window)) do if b:IsVisible() and not isClose(b) then table.insert(list, b) end end
        local b = list[i]
        if not b then break end
        clicked = clicked + 1
        if false then STUB.realPrint("click", clicked, #list, #STUB.frames, collectgarbage("count"), b.kind, b.label and b.label.text or (b.text and b.text.text) or "") end
        try("click " .. i, b.scripts.OnClick, b, "LeftButton")
        settle()
        -- a dropdown opened: pick the second real item in its list
        for _, m in ipairs(STUB.frames) do
            if m.rows and m.shown then
                local n = 0
                for _, row in ipairs(m.rows) do
                    if row.shown and row.value ~= nil then
                        n = n + 1
                        if n == 2 then picked = picked + 1; try("pick", row.scripts.OnClick, row); break end
                    end
                end
                if m.shown then m:Hide() end
            end
        end
        local folded = next(ns.db.ui.collapsed) ~= nil
        wipe(ns.db.ui.collapsed)
        ns.UI.Open("settings")
        if folded then ns.UI.Refresh() end
        i = i + 1
        if i > 200 then break end
    end
end
print("picked", picked)
-- sliders: press and release
local sliders = {}
for _, f in ipairs(STUB.frames) do
    if f.scripts.OnMouseDown and f.scripts.OnMouseUp and f:IsVisible() then table.insert(sliders, f) end
end
for _, f in ipairs(sliders) do
    if f:IsVisible() then
        try("slider down", f.scripts.OnMouseDown, f, "LeftButton")
        if f.scripts.OnUpdate then try("slider drag", f.scripts.OnUpdate, f, .01) end
        try("slider up", f.scripts.OnMouseUp, f, "LeftButton")
    end
end
-- minimap
try("minimap toggle", SlashCmdList.FOREVERLEGACYPLANNER, "minimap")
try("minimap toggle back", SlashCmdList.FOREVERLEGACYPLANNER, "minimap")
local mm = ForeverLegacyPlannerMinimapButton
assert(mm, "no minimap button")
try("mm click", mm.scripts.OnClick, mm, "LeftButton")
try("mm right", mm.scripts.OnClick, mm, "RightButton")
try("mm drag", mm.scripts.OnDragStart, mm); if mm.scripts.OnUpdate then try("mm update", mm.scripts.OnUpdate, mm) end
try("mm stop", mm.scripts.OnDragStop, mm)
try("compartment", ForeverLegacyPlanner_OnCompartmentClick, "ForeverLegacyPlanner", "LeftButton")
try("reset", SlashCmdList.FOREVERLEGACYPLANNER, "reset")
try("escape-close", function() window:Hide() end)
try("toggle", ns.UI.Toggle)

RESULT = { fails = fails, clicked = clicked }
"""
lua.execute(SCENARIO)
res = lua.eval("RESULT")
fails = list(res.fails.values())
unknown = dict(lua.eval("STUB.unknown").items())
printed = list(lua.eval("STUB.printed").values())
print("clicked", res.clicked, "buttons")
print("unknown methods called:", sorted(unknown) or "none")
print("chat output:", printed)
if fails:
    print("FAILURES:"); [print(" ", f) for f in fails]; sys.exit(1)
print("ALL OK")

# screenshots
SHOTS = os.path.join(HERE, "..", "..", "..", "shots")
os.makedirs(SHOTS, exist_ok=True)
shoot = lua.eval("""function(tab, sub, size, scale)
    NS.db.ui.textSize, NS.db.ui.scale = size, scale
    NS.db.ui.fonts = { body = "flp:sourcesans", heading = "flp:cinzel", number = "flp:sourcesans" }
    NS.Fire("STYLE"); NS.UI.Open(tab, sub); NS.UI.Redraw()
    return ForeverLegacyPlannerWindow end""")
for name, tab, sub, size, scale in [("roster", "roster", None, 14, 100), ("char", "char", "details", 14, 100),
        ("settings", "settings", None, 14, 100), ("settings-big-text-small-window", "settings", None, 18, 70),
        ("settings-small-text-big-window", "settings", None, 11, 130)]:
    win = shoot(tab, sub, size, scale)
    out = render.render(lua, win, os.path.join(SHOTS, name + ".png"), px=win.scale)
    print("shot", out)

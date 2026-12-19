-- Tests for UI/Pages/: every page with a full plan, every control on it, and what each shows.

local T = {}

local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function yes(value, what) if not value then error(what, 2) end end

local G = STUB.game

-- A plan with a bit of everything: the logged-in warlock, a levelling warrior with a dropped
-- profession, a planned Hardcore mage, a bank character and a Skyborne with no faction yet.
local function plan()
    GamePlanDB = { version = 1, state = { v = 2, account = { name = "Soul family", faction = "Horde", ruleset = "Normal" }, chars = {
        { id = "a", name = "Soul", cls = "Warlock", race = "Troll", level = 60, levelGoal = 60,
          profs = { { p = "Tailoring", skill = 280, goal = 300 }, { p = "Enchanting", skill = 300, goal = 300 } },
          cooking = "Max", t = { ["dng:1"] = "done" } },
        { id = "b", name = "Udder", cls = "Warrior", race = "Tauren", level = 10, levelGoal = 60,
          profs = { { p = "Blacksmithing", skill = 150, goal = 300 }, { p = "Mining", skill = 109, goal = 300, drop = true,
            after = { p = "Herbalism", skill = 0, goal = 300 } } }, firstAid = "Levelling" },
        { id = "c", name = "Spark", cls = "Mage", race = "Undead", level = 0, levelGoal = 60, hc = true },
        { id = "d", name = "Vault", cls = "Rogue", race = "Orc", level = 5, noLegacy = true },
        { id = "e", name = "Feather", cls = "Druid", race = "Skyborne", level = 20, levelGoal = 45 },
    }, sel = "b" } }
    STUB.Login("GamePlan")
    STUB.RunTimers()
end

local function open(ns, tab, sub)
    ns.Window.Open(tab, sub)
    STUB.RunTimers()
end

local function shown() return STUB.TextShown(GamePlanFrame) end
local function says(text, what) yes(shown():find(text, 1, true), (what or "page") .. " doesn't say: " .. text) end

local function buttons(text)
    local out = {}
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if b.GetText and b:GetText() == text then out[#out + 1] = b end
    end
    return out
end

local function click(text, n)
    local b = buttons(text)[n or 1]
    yes(b, "no visible button reads " .. text)
    STUB.Click(b)
    STUB.RunTimers()
end

-- Opens a dropdown by its shown text and picks an entry by its text.
local function pick(current, choice)
    click(current)
    local menu = STUB.menus[#STUB.menus]
    for _, item in ipairs(menu.items) do
        if item.text == choice then item.pick(item.data); STUB.RunTimers(); return menu end
    end
    error("menu has no " .. choice)
end

local function box(text)
    for _, b in ipairs(STUB.EditBoxes(GamePlanFrame)) do
        if b:GetText() == text then return b end
    end
    error("no visible edit box holds " .. text)
end

local function char(ns, id) return ns.State.CharById(id) end

-- Types into a box, then lets the page refresh as the next frame would.
local function type(text, newText)
    STUB.Type(box(text), newText)
    STUB.RunTimers()
end

-- The second click of a confirm button, within its few seconds (so no timers run between).
local function confirm(text)
    local b = buttons(text)[1]
    yes(b, "no visible button reads " .. text)
    STUB.Click(b)
end
local function arm(text)
    local b = buttons(text)[1]
    yes(b, "no visible button reads " .. text)
    STUB.Click(b)
end

local PAGES = { { "roster" }, { "character", "details" }, { "character", "professions" }, { "character", "legacy" },
    { "professions" }, { "legacy", "overview" }, { "legacy", "advisor" }, { "account" }, { "settings" } }

-- Every page, every control -------------------------------------------------------------------------

function T.every_page_shows_every_character(ns)
    plan()
    for _, id in ipairs({ "a", "b", "c", "d", "e" }) do
        ns.State.Get().sel = id
        for _, page in ipairs(PAGES) do open(ns, page[1], page[2]) end
    end
    eq(#STUB.errors, 0, "errors: " .. table.concat(STUB.errors, " | "))
end

function T.every_control_can_be_used(ns)
    plan()
    for _, page in ipairs(PAGES) do
        open(ns, page[1], page[2])
        for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
            if b:IsVisible() then
                STUB.Click(b)
                STUB.RunTimers()
                local menu = STUB.menus[#STUB.menus]
                if menu and menu.items[1] then menu.items[#menu.items].pick(menu.items[#menu.items].data); STUB.menus = {} end
                STUB.RunTimers()
            end
        end
        for _, b in ipairs(STUB.EditBoxes(GamePlanFrame)) do
            if b:IsVisible() and b:IsEnabled() then STUB.Type(b, "7"); STUB.RunTimers() end
        end
        ns.Window.Open(page[1], page[2])
        STUB.RunTimers()
    end
    eq(#STUB.errors, 0, "errors: " .. table.concat(STUB.errors, " | "))
end

function T.showing_the_same_data_again_makes_nothing(ns)
    plan()
    for _, page in ipairs(PAGES) do open(ns, page[1], page[2]) end
    local before = STUB.Count()
    for _, page in ipairs(PAGES) do
        open(ns, page[1], page[2])
        ns.State.Changed("test")
        STUB.RunTimers()
    end
    eq(STUB.Count(), before, "objects created by showing the same plan again")
end

function T.pages_follow_changes_while_open(ns)
    plan()
    open(ns, "roster")
    char(ns, "b").name = "Moo"
    ns.State.Changed("test")
    STUB.RunTimers()
    says("Moo", "roster after a change")
end

-- Roster ---------------------------------------------------------------------------------------------

function T.roster_lists_the_plan(ns)
    plan()
    open(ns, "roster")
    for _, name in ipairs({ "Soul", "Udder", "Spark", "Vault", "Feather" }) do says(name) end
    says("Characters")
    says(" · drop", "the dropped profession")
    yes(not shown():find("No faction yet", 1, true), "a Skyborne takes the account's faction")
    ns.State.Get().account.faction = ""
    ns.State.Changed("test")
    STUB.RunTimers()
    says("No faction yet: Feather", "the Skyborne warning")
end

function T.roster_icons_follow_the_logged_in_character(ns)
    plan()
    open(ns, "roster")
    eq(UnitFactionGroup("player"), "Horde", "stand-in faction")
    yes(STUB.texturesUsed["Interface\\Icons\\INV_BannerPVP_01"], "Horde banner")
    yes(STUB.texturesUsed["Interface\\Icons\\ClassIcon_Warlock"], "class icon")
    yes(not shown():find("→", 1, true), "an arrow the game's font can't draw")
end

function T.roster_row_opens_the_character(ns)
    plan()
    open(ns, "roster")
    local rows = {}
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if b.data == "c" then rows[#rows + 1] = b end
    end
    yes(rows[1], "no row for Spark")
    STUB.Click(rows[1])
    STUB.RunTimers()
    eq(ns.State.Get().sel, "c", "selected")
    eq(GamePlanDB.ui.tab, "character", "tab")
    says("Spark")
end

function T.roster_drag_reorders(ns)
    plan()
    open(ns, "roster")
    local rows = {}
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if b.index then rows[b.index] = b end
    end
    for i, row in ipairs(rows) do row.top, row.bottom = 500 - i * 20, 480 - i * 20 end
    rows[1].scripts.OnDragStart(rows[1])
    STUB.cursor = { 0, 500 - 3 * 20 - 15 }        -- over the third row, lower half
    rows[1].scripts.OnDragStop(rows[1])
    STUB.RunTimers()
    local order = {}
    for _, c in ipairs(ns.State.Get().chars) do order[#order + 1] = c.id end
    eq(table.concat(order), "bcade", "order after dragging Soul below Spark")
end

-- Character --------------------------------------------------------------------------------------------

function T.details_edit_the_plan(ns)
    plan()
    open(ns, "character", "details")
    type("Udder", "  Moo  ")
    eq(char(ns, "b").name, "Moo", "name trimmed")
    type("10", "75")
    eq(char(ns, "b").level, 60, "level kept to 60")
    eq(char(ns, "b").levelGoal, 60, "goal raised to the level")
    type("Moo", "   ")
    eq(char(ns, "b").name, "Unnamed", "empty name")
end

function T.game_values_are_locked(ns)
    plan()
    ns.State.Get().sel = "a"
    open(ns, "character", "details")
    eq(box("Soul"):IsEnabled(), false, "name locked")
    eq(box("60"):IsEnabled(), false, "level locked")
    says("from the game", "the game marker")
end

function T.faction_only_for_skyborne(ns)
    plan()
    open(ns, "character", "details")
    yes(not shown():find("Faction", 1, true), "faction shown for a Tauren")
    ns.State.Get().sel = "e"
    open(ns, "character", "details")
    says("Faction", "faction for a Skyborne")
end

function T.profession_picked_from_groups(ns)
    plan()
    ns.State.Get().sel = "c"
    open(ns, "character", "professions")
    local menu = pick("None", "Alchemy")
    eq(char(ns, "c").profs[1].p, "Alchemy", "profession")
    eq(menu.titles and menu.titles[1], "Crafting", "group heading")
end

function T.drop_shows_the_replacement(ns)
    plan()
    open(ns, "character", "professions")
    says("At 60, replace Mining with", "the replacement row")
    says("Udder trains 3 professions", "the lifetime note")
    pick("Herbalism", "Not decided")
    eq(char(ns, "b").profs[2].after.p, "", "replacement cleared")
end

function T.skill_typed_raises_the_goal(ns)
    plan()
    open(ns, "character", "professions")
    type("150", "310")
    eq(char(ns, "b").profs[1].skill, 300, "skill kept to 300")
end

function T.legacy_ticks(ns)
    plan()
    open(ns, "character", "legacy")
    click("Plan")
    eq(char(ns, "b").t["bg:av"], "plan", "first PvP challenge planned")
    click("—")
    eq(char(ns, "b").t["bg:av"], nil, "cleared")
    says("Legacy Points Udder adds")
end

function T.legacy_for_hardcore_and_bank(ns)
    plan()
    ns.State.Get().sel = "c"
    open(ns, "character", "legacy")
    says("can't be completed on Hardcore")
    ns.State.Get().sel = "d"
    open(ns, "character", "legacy")
    says("Vault is set to Ignore for Legacy Points")
end

function T.add_and_delete_a_character(ns)
    plan()
    open(ns, "character", "details")
    click("Add character")
    eq(#ns.State.Get().chars, 6, "added")
    says("New Hunter", "the first class not on the account")
    arm("Delete character")
    confirm("Click again to delete")
    STUB.RunTimers()
    eq(#ns.State.Get().chars, 5, "deleted")
end

-- Professions, Legacy and the Advisor ----------------------------------------------------------------------------------

function T.coverage_table(ns)
    plan()
    open(ns, "professions")
    says("Covered")
    says("Nobody")
    says("Udder")
end

function T.overview_shows_the_game_too(ns)
    plan()
    GamePlanDB.legacy.points = 3
    GamePlanDB.legacy.done = { ["cls:Priest:60"] = true }
    open(ns, "legacy", "overview")
    says("The game shows 3 points")
    says("Done (in game)", "a challenge nobody on the plan carries")
    says("Hardcore pool")
end

function T.advisor_adds_to_the_plan(ns)
    plan()
    open(ns, "legacy", "advisor")
    local before = ns.Pages.Account().proj
    click("Add to plan")
    eq(ns.Pages.Account().proj, before + 1, "planned points")
    says("added to", "what was done")
end

function T.advisor_ratings(ns)
    plan()
    open(ns, "legacy", "advisor")
    local row = buttons("Add to plan")[1]
    yes(row, "a suggestion")
    local first
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        local text = b.GetText and b:GetText() and b:GetText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
        if text == "Quick" or text == "Moderate" or text == "Big" or text == "Huge" then first = b; break end
    end
    STUB.Click(first)
    local menu = STUB.menus[#STUB.menus]
    menu.items[4].pick(menu.items[4].data)
    STUB.RunTimers()
    local rated = 0
    for _ in pairs(ns.State.Get().account.effort) do rated = rated + 1 end
    eq(rated, 1, "account ratings")
end

function T.advisor_for_one_character(ns)
    plan()
    open(ns, "legacy", "advisor")
    pick("Any character, or a new one", "Udder · Warrior")
    local view = ns.Advisor.View(ns.State.Get(), ns.Pages.Account(), "b", "all")
    yes(#view.list > 0, "suggestions for Udder")
    for _, s in ipairs(view.list) do yes(s.c == nil or s.c.id == "b", "a suggestion for someone else: " .. s.id) end
    says("Udder|r —", "suggestions name Udder")
end

-- Account ------------------------------------------------------------------------------------------------------

function T.account_edits_and_start_fresh(ns)
    plan()
    open(ns, "account")
    type("Soul family", "The Juice")
    eq(ns.State.Get().account.name, "The Juice", "account name")
    pick("Normal", "PvP")
    says("only have characters on one faction")
    arm("Start fresh")
    confirm("Click again to clear the plan")
    STUB.RunTimers()
    eq(#ns.State.Get().chars, 0, "plan cleared")
    says("Start your account plan", "the empty roster")
end

return T

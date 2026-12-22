-- Tests for UI/Pages/: every page with a full plan, every control on it, and what each shows.

local T = {}

local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function yes(value, what) if not value then error(what, 2) end end

local G = STUB.game
local typeOf = type      -- the file's own type() below types into a box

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

-- Opens a dropdown by its shown text (the n-th with that text) and picks an entry by its text.
local function pick(current, choice, n)
    click(current, n)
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
    { "gear", "planner" }, { "gear", "shopping" }, { "professions" }, { "legacy", "progress" }, { "legacy", "advisor" },
    { "account", "details" }, { "account", "data" }, { "settings", "general" }, { "settings", "appearance" },
    { "settings", "minimap" }, { "info" } }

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
    says("Shopping list · 0 pieces", "This character's shopping list button")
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

function T.header_name_keeps_its_room(ns)
    plan()
    open(ns, "roster")
    for _, width in ipairs({ 700, 900, 1000, 1200 }) do
        GamePlanFrame:SetSize(width, 700)
        STUB.RunTimers()
        local seen = false
        for _, fs in ipairs(STUB.strings) do
            if fs.text == "Soul" and fs:IsVisible() and fs.w then
                seen = true
                yes(fs.w >= 150, "the name squeezed to " .. fs.w .. " at window width " .. width)
            end
        end
        yes(seen, "the name is on the This character card")
    end
end

function T.roster_scrolls_past_five(ns)
    plan()
    local chars = ns.State.Get().chars
    for _, id in ipairs({ "f", "g" }) do
        local c = ns.State.BlankChar()
        c.id, c.name, c.cls = id, "Extra" .. id, "Priest"
        chars[#chars + 1] = c
    end
    open(ns, "roster")
    says("Scroll for 2 more")
    local rows = {}
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do if b.index then rows[b.data] = b end end
    yes(not shown():find("Extrag", 1, true), "the seventh row out of sight")
    local tableFrame = rows.b:GetParent()
    for _ = 1, 3 do tableFrame.scripts.OnMouseWheel(tableFrame, -1) end
    STUB.RunTimers()
    says("Extrag", "scrolled to the end")
    yes(not shown():find("Udder", 1, true), "the first rows scrolled away")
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
    type("Moo", "Moo Juice the Brave")
    eq(char(ns, "b").name, "Moo", "name up to the first space")
    eq(char(ns, "b").surname, "Juice the Brave", "the rest is the surname")
    type("60", "75")
    eq(char(ns, "b").levelGoal, 60, "goal kept to 60")
    type("Moo Juice the Brave", "   ")
    eq(char(ns, "b").name, "Unnamed", "empty name")
end

function T.ignore_professions_on_details(ns)
    plan()
    ns.State.Get().sel = "a"
    open(ns, "character", "details")
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if rawget(b, "Text") and b.Text:GetText() == "Ignore professions" and b:IsVisible() then STUB.Click(b) end
    end
    STUB.RunTimers()
    eq(char(ns, "a").noProfs, true, "ticked")
    open(ns, "professions")
    yes(not shown():find("Soul|r", 1, true), "Soul left out of coverage")
end

function T.reputation_tab_shows_each_faction(ns)
    plan()
    G.reps = {
        { factionID = 67, name = "Horde", isHeader = true },
        { factionID = 76, name = "Orgrimmar", currentStanding = 9500 },
        { factionID = 530, name = "Darkspear Trolls", currentStanding = 42999 },
    }
    STUB.Fire("UPDATE_FACTION")
    STUB.RunTimers()
    ns.State.Get().sel = "a"
    open(ns, "character", "reputation")
    says("Horde", "the game's heading")
    says("Orgrimmar")
    says("Honored", "the standing")
    says("500|cff8c8c8c / 12000", "how far into it")
    says("Exalted")
    says("1 exalted", "the heading's note")
    ns.State.Get().sel = "b"
    open(ns, "character", "reputation")
    says("Log in on this character to read its reputations.", "a character the game hasn't shown yet")
end

function T.character_header_and_gear_button(ns)
    plan()
    open(ns, "character", "details")
    says("Tauren Warrior · Horde · #2 in levelling order", "the coloured line")
    says("Level 10", "a current value chip")
    says("Blacksmithing 150")
    click("Gear planner · 0 to get " .. ns.Kit.ARROW)
    eq(GamePlanDB.ui.tab, "gear", "opens the gear tab")
    eq(GamePlanDB.ui.sub.gear, "planner", "on the planner")
end

function T.game_values_are_locked(ns)
    plan()
    ns.State.Get().sel = "a"
    open(ns, "character", "details")
    eq(box("Soul"):IsEnabled(), false, "name locked")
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

function T.legacy_for_a_bank_character(ns)
    plan()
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

function T.coverage_cards(ns)
    plan()
    open(ns, "professions")
    says("1 kept")
    says("Nobody has it")
    says("Udder")
    says("150|cff8c8c8c / 300", "skill against the goal")
    says("Legacy: 1 earned · 2 planned of 3", "Tailoring's points")
end

function T.overview_shows_the_game_too(ns)
    plan()
    GamePlanDB.legacy.points = 3
    GamePlanDB.legacy.done = { ["cls:Priest:60"] = true }
    open(ns, "legacy", "progress")
    says("The game shows 3 points")
    says("Done (in game)", "a challenge nobody on the plan carries")
end

function T.legacy_categories(ns)
    plan()
    open(ns, "legacy", "progress")
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if b.key == "prof" and b:IsVisible() then STUB.Click(b) end
    end
    STUB.RunTimers()
    eq(GamePlanDB.ui.sub.legacyCat, "prof", "remembered")
    says("Enchanting", "a craft's card")
    yes(not shown():find("Master of Alterac Valley", 1, true), "another category's challenge")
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
    click("Udder")
    local view = ns.Advisor.View(ns.State.Get(), ns.Pages.Account(), "b", "all")
    yes(#view.list > 0, "suggestions for Udder")
    for _, s in ipairs(view.list) do yes(s.c == nil or s.c.id == "b", "a suggestion for someone else: " .. s.id) end
    says("Udder|r —", "suggestions name Udder")
end

-- Account ------------------------------------------------------------------------------------------------------

function T.account_edits_and_start_fresh(ns)
    plan()
    open(ns, "account", "details")
    type("Soul family", "The Juice")
    eq(ns.State.Get().account.name, "The Juice", "account name")
    pick("Normal", "PvP")
    says("only have characters on one faction")
    open(ns, "account", "data")
    arm("Start fresh")
    confirm("Click again to clear the plan")
    STUB.RunTimers()
    local chars = ns.State.Get().chars
    eq(#chars, 1, "plan cleared but for the logged-in character")
    eq(chars[1].gp.guid, UnitGUID("player"), "who comes back from the game")
    eq(ns.State.Get().account.name, "", "account details cleared")
end

function T.profiles_from_the_data_tab(ns)
    plan()
    open(ns, "account", "data")
    says("In use: Default")
    click("Copy this profile")
    eq(ns.State.ProfileName(), "Default 2", "a copy in use")
    eq(#ns.State.Get().chars, 5, "the copy has the plan")
    type("Default 2", "Alts")
    eq(ns.State.ProfileName(), "Alts", "renamed")
    click("New profile")
    eq(ns.State.ProfileName(), "New plan", "a new blank profile")
    pick("Profile: New plan", "Profile: Default")
    eq(ns.State.ProfileName(), "Default", "switched from the header")
    arm("Delete profile")
    confirm("Click again to delete")
    STUB.RunTimers()
    eq(#ns.State.ProfileNames(), 2, "deleted")
end

-- Gear ---------------------------------------------------------------------------------------------------------

local WARRIOR = [=[
[tabs name=warrior-sources-s5f6]
[tab name=Gear]
[table class=grid width=900px]
[tr=header background=c1][td]Slot[/td][td]Name[/td][td]Source[/td][/tr]
[tr][td]Head[/td][td][item=272787][/td][td]Unknown[/td][/tr]
[tr][td]Neck[/td][td][item=22150][/td][td][quest=8949] ([zone=2557])[/td][/tr]
[tr][td]Back[/td][td][item=272415][/td][td][npc=227853] ([zone=33]): [money currency=3469,75][/td][/tr]
[tr][td]Chest[/td][td][item=226862][/td][td][item=227404]
Vendor: [money=228529][/td][/tr]
[tr][td]Wrist[/td][td][item=12936][/td][td][npc=10429] ([zone=1583])[/td][/tr]
[tr][td]Ring 2[/td][td][item=19325][/td][td][faction=730] ([zone=36]): Requires Exalted, [money=680000][/td][/tr]
[/table]
[/tab]
[tab name=Enchants]
[table class=grid width=900px]
[tr=header background=c1][td]Slot[/td][td]Enchant[/td][td]Source[/td][/tr]
[tr][td]Wrist[/td][td][spell=20011][/td][td][spell=20011] ([skill=333]): [item=16204] x15[/td][/tr]
[tr][td]Hands[/td][td][spell=25080][/td][td][spell=25080] ([skill=333]): [item=20725] x3, [item=14344] x8, [item=7082] x4[/td][/tr]
[/table]
[/tab]
[/tabs]
]=]

-- The paste box: the visible multi-line edit box.
local function pasteBox()
    for _, b in ipairs(STUB.EditBoxes(GamePlanFrame)) do if b.multiLine and b:GetText() == "" then return b end end
    error("no empty paste box")
end

local function importWarrior(ns, text)
    open(ns, "gear", "planner")
    click("Import from Wowhead")
    pasteBox():SetText(text or WARRIOR)
    click("Import gear")
end

-- A tile's button: one whose data matches.
local function tile(match)
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if b.data and typeOf(b.data) == "table" and b:IsVisible() and match(b.data) then return b end
    end
end
local function pieceTile(slot)
    return tile(function(d) local p = d.piece or d.p; return p and p.slot == slot end)
end

function T.gear_import_reads_the_list(ns)
    plan()
    importWarrior(ns)
    eq(#char(ns, "b").gear.pieces, 8, "pieces")
    says("Gear 0 / 6", "the gear chip")
    says("Enchants 0 / 2", "the enchants chip")
    says("Enchanting", "a crafted enchant")
    yes(not pcall(pasteBox), "the popup closed")
end

function T.gear_import_error_is_shown(ns)
    plan()
    importWarrior(ns, "just some words")
    eq(#char(ns, "b").gear.pieces, 0, "nothing imported")
    says("doesn't look like Wowhead's Sources export")
end

function T.gear_reimport_keeps_have(ns)
    plan()
    importWarrior(ns)
    char(ns, "b").gear.pieces[2].have = true      -- the neck
    click("Import from Wowhead")
    pasteBox():SetText(WARRIOR)
    click("Import gear")
    eq(char(ns, "b").gear.pieces[2].have, true, "still Have after importing again")
end

function T.gear_row_click_toggles_have(ns)
    plan()
    importWarrior(ns)
    local row = pieceTile("Neck")
    yes(row, "a tile for the neck")
    STUB.Click(row)
    STUB.RunTimers()
    eq(char(ns, "b").gear.pieces[2].have, true, "ticked")
    says("1 / 6 collected")
end

function T.gear_clear_a_slot_and_undo(ns)
    plan()
    importWarrior(ns)
    local neck = char(ns, "b").gear.pieces[2]
    STUB.Click(pieceTile("Neck").clear)
    STUB.RunTimers()
    eq(#char(ns, "b").gear.pieces, 7, "cleared")
    says("Cleared Neck.")
    click("Undo")
    eq(char(ns, "b").gear.pieces[2], neck, "back in its place")
end

function T.gear_bags_tick_imported_pieces(ns)
    G.bags = { [0] = { { 12936, 1 } } }
    plan()
    G.player.guid = G.player.guid      -- Soul is logged in: give the plan's warrior Soul's bags
    ns.State.Get().sel = "a"
    importWarrior(ns)
    local wrist
    for _, p in ipairs(char(ns, "a").gear.pieces) do if p.id == 12936 then wrist = p end end
    eq(wrist.have, true, "a piece in the bags is Have as soon as it's imported")
end

function T.gear_names_from_the_game(ns)
    plan()
    STUB.names.item[22150] = "Choker of the Fire Lord"
    importWarrior(ns)
    says("Warchief Rend Blackhand", "a boss name from the shipped table")
    STUB.Click(pieceTile("Neck"), "RightButton")
    STUB.RunTimers()
    says("Choker of the Fire Lord", "an item name from the game")
end

function T.gear_names_arriving_later_are_shown(ns)
    plan()
    importWarrior(ns)
    open(ns, "gear", "shopping")
    yes(#STUB.itemRequests > 0, "missing names asked for")
    yes(STUB.Listening("GET_ITEM_INFO_RECEIVED"), "waiting for them")
    for _, id in ipairs(STUB.itemRequests) do STUB.names.item[id] = "Item named " .. id end
    STUB.names.item[16204] = "Illusion Dust"
    STUB.Fire("GET_ITEM_INFO_RECEIVED", 16204)
    STUB.RunTimers()
    STUB.RunTimers()
    says("Illusion Dust", "a material's name that arrived later")
    eq(STUB.Listening("GET_ITEM_INFO_RECEIVED"), false, "still waiting after the names came")
end

function T.shopping_tick_and_undo(ns)
    plan()
    importWarrior(ns)
    open(ns, "gear", "shopping")
    says("Dungeons", "a section")
    says("Best next stop", "the biggest stop's ribbon")
    local row = pieceTile("Back")
    yes(row, "a tile for the cloak")
    STUB.Click(row)
    STUB.RunTimers()
    eq(char(ns, "b").gear.pieces[3].have, true, "ticked")
    yes(pieceTile("Back"), "the ticked piece keeps its place")
    says("Back marked as Have.")
    click("Undo")
    eq(char(ns, "b").gear.pieces[3].have, false, "undone")
end

function T.shopping_section_tabs(ns)
    plan()
    importWarrior(ns)
    open(ns, "gear", "shopping")
    click("Crafting")
    eq(GamePlanDB.ui.sub.shopping, "craft", "remembered")
    says("Soul|r", "who can make it")
    yes(not pieceTile("Wrist") or pieceTile("Wrist").data.p.k == "e", "only crafted pieces")
end

function T.dungeons_split_by_wing(ns)
    plan()
    importWarrior(ns)
    open(ns, "gear", "shopping")
    says("Blackrock Spire · Upper", "the wrist's boss is in Upper Blackrock Spire")
end

-- A plan of hand-made pieces for Udder (b).
local function piecesFor(ns, list)
    local pieces = {}
    for _, p in ipairs(list) do
        pieces[#pieces + 1] = { k = "g", slot = p[1], idType = "item", id = p[2], src = p[3], have = false }
    end
    char(ns, "b").gear.pieces = pieces
    ns.State.Get().sel = "b"
end

function T.items_find_their_wing_without_a_boss(ns)
    plan()
    piecesFor(ns, {
        { "Wrist", 18497, { t = "zonedrop", zone = 2557 } },       -- Sublime Wristguards: Guard Mol'dar, North
        { "Hands", 13181, { t = "zonedrop", zone = 1583 } },       -- Demonskin Gloves: Burning Felguard, Lower
    })
    open(ns, "gear", "shopping")
    says("Dire Maul · North")
    says("Blackrock Spire · Lower")
    yes(not shown():find("(any wing)", 1, true), "nothing left on an any-wing card")
end

function T.tribute_items_get_their_own_row(ns)
    plan()
    piecesFor(ns, {
        { "Chest", 18530, { t = "drop", zone = 2557, npc = 14324 } },   -- Ogre Forged Hauberk, from the tribute chest
        { "Head", 18526, { t = "drop", zone = 2557, npc = 14324 } },    -- Crown of the Ogre King, King Gordok himself
    })
    open(ns, "gear", "shopping")
    says("Dire Maul · North")
    says("Tribute run")
    open(ns, "gear", "planner")
    says("Tribute", "the planner's note under the piece")
end

function T.right_click_on_the_shopping_list_edits(ns)
    plan()
    importWarrior(ns)
    open(ns, "gear", "shopping")
    click("All characters")
    STUB.Click(pieceTile("Back"), "RightButton")
    STUB.RunTimers()
    says("Edit Back", "the edit popup")
    eq(char(ns, "b").gear.pieces[3].have, false, "a right click doesn't tick")
end

function T.shopping_for_the_whole_account(ns)
    plan()
    importWarrior(ns)
    open(ns, "gear", "shopping")
    click("All characters")
    says("Soul family", "the account's card")
    says("Udder|r", "whose piece it is")
end

function T.gear_pages_every_control(ns)
    plan()
    importWarrior(ns)
    for _, page in ipairs({ { "gear", "planner" }, { "gear", "shopping" } }) do
        for _, who in ipairs({ "Udder", "All characters" }) do
            open(ns, page[1], page[2])
            click(who)
            for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
                if b:IsVisible() then STUB.Click(b); STUB.RunTimers() end
            end
        end
    end
    eq(#STUB.errors, 0, "errors: " .. table.concat(STUB.errors, " | "))
end

function T.recipes_wanted_on_the_character(ns)
    plan()
    importWarrior(ns)
    ns.State.Get().sel = "a"       -- Soul, an enchanter
    open(ns, "character", "professions")
    says("Recipes wanted")
    says("Udder|r Wrist enchant", "who wants it")
    click("Known")
    eq(char(ns, "a").recipes["20011"], true, "marked known")
end

function T.no_recipes_wanted_when_ignoring_professions(ns)
    plan()
    importWarrior(ns)
    char(ns, "a").noProfs = true
    ns.State.Get().sel = "a"
    open(ns, "character", "professions")
    yes(not shown():find("Recipes wanted", 1, true), "recipes wanted from a character ignoring professions")
end

function T.profession_window_settles_wanted_recipes(ns)
    plan()
    importWarrior(ns)
    G.trade = { profession = "Enchanting", recipes = { [25080] = true } }
    STUB.Fire("TRADE_SKILL_SHOW")
    STUB.RunTimers()
    eq(char(ns, "a").recipes["25080"], true, "a known recipe")
    eq(char(ns, "a").recipes["20011"], false, "a wanted recipe the window doesn't have")
end

function T.gear_pages_make_nothing_when_shown_again(ns)
    plan()
    importWarrior(ns)
    for _, sub in ipairs({ "planner", "shopping" }) do open(ns, "gear", sub) end
    local before = STUB.Count()
    for _, sub in ipairs({ "planner", "shopping" }) do
        open(ns, "gear", sub)
        ns.State.Changed("test")
        STUB.RunTimers()
    end
    eq(STUB.Count(), before, "objects created by showing the same gear again")
end

-- Adding gear by hand -------------------------------------------------------------------------------------------

-- The form's item box: the visible one-line box under "Item (link or ID)".
local function itemBox(ns)
    for _, b in ipairs(STUB.EditBoxes(GamePlanFrame)) do
        if not b.multiLine and b.maxLetters == 400 then return b end
    end
    error("no item box")
end

-- Opens the Add popup from an empty socket.
local function socket(ns, slot)
    local b = tile(function(d) return d.kind and d.slot == (slot or "Head") end)
    yes(b, "no empty socket for " .. tostring(slot))
    STUB.Click(b)
    STUB.RunTimers()
end

local function openPlanner(ns, slot)
    plan()
    open(ns, "gear", "planner")
    socket(ns, slot)
end

function T.add_a_shipped_item(ns)
    openPlanner(ns, "Neck")
    STUB.names.equip[22150] = "INVTYPE_NECK"
    STUB.Type(itemBox(ns), "22150")
    STUB.RunTimers()
    says("Quest", "the shipped source filled in")
    click("Add piece")
    local piece = char(ns, "b").gear.pieces[1]
    eq(piece.id, 22150, "item")
    eq(piece.slot, "Neck", "slot from the item")
    eq(piece.src.t, "quest", "source from the shipped list")
    eq(piece.src.quest, 8949, "the quest")
    yes(not pcall(itemBox, ns), "the popup closed")
end

function T.an_item_for_another_slot_says_so(ns)
    openPlanner(ns, "Head")
    STUB.names.equip[12936] = "INVTYPE_WRIST"
    STUB.Type(itemBox(ns), "12936")
    STUB.RunTimers()
    says("(goes in Wrist)")
    click("Add piece")
    eq(char(ns, "b").gear.pieces[1].slot, "Wrist", "in the item's own slot")
end

function T.shift_click_a_link_into_the_box(ns)
    openPlanner(ns)
    STUB.names.equip[12936] = "INVTYPE_WRIST"
    local box = itemBox(ns)
    box:SetFocus()
    ChatEdit_InsertLink("|cffa335ee|Hitem:12936::::::::60:::::|h[Battleborn Armbraces]|h|r")
    STUB.RunTimers()
    click("Add piece")
    local piece = char(ns, "b").gear.pieces[1]
    eq(piece.id, 12936, "item from the link")
    eq(piece.slot, "Wrist", "slot")
    eq(piece.src.npc, 10429, "source from the shipped list")
end

function T.link_ignored_without_focus(ns)
    openPlanner(ns)
    ChatEdit_InsertLink("|Hitem:12936|h[x]|h")
    STUB.RunTimers()
    eq(itemBox(ns):GetText(), "", "a link while typing in chat stays in chat")
end

function T.drop_an_item_from_the_bags(ns)
    openPlanner(ns)
    STUB.cursorItem = 13498
    local box = itemBox(ns)
    box.scripts.OnReceiveDrag(box)
    STUB.RunTimers()
    eq(STUB.cursorItem, nil, "cursor cleared")
    eq(itemBox(ns):GetText(), "13498", "item in the box")
end

-- Puts an item in the form's box (on a freshly opened planner unless `more`).
local function startPiece(ns, id, equip, more)
    if more then socket(ns) else openPlanner(ns) end
    STUB.names.equip[id] = equip
    STUB.Type(itemBox(ns), tostring(id))
    STUB.RunTimers()
end

function T.pick_a_raid_boss(ns)
    startPiece(ns, 555, "INVTYPE_CLOAK")
    pick("Choose...", "Dungeon or raid")
    says("Pick the place from the list.", "what's missing")
    local menu = pick("Choose...", "The Barrow Deeps")
    eq(table.concat(menu.titles, ","), "Dungeons,Raids", "dungeons, then raids")
    pick("Choose...", "Chillhowl")
    click("Add piece")
    local piece = char(ns, "b").gear.pieces[1]
    eq(piece.src.t, "drop", "a drop")
    eq(piece.src.boss, "Chillhowl", "the boss by name")
    eq(piece.src.zone, 16871, "in the raid")
    says("Chillhowl", "shown on the plan")
end

function T.pick_a_dungeon_boss_or_its_trash(ns)
    startPiece(ns, 556, "INVTYPE_WRIST")
    pick("Choose...", "Dungeon or raid")
    pick("Choose...", "Scarlet Monastery")
    local menu = pick("Choose...", "Bloodmage Thalnos")
    eq(table.concat(menu.titles, ","), "Graveyard,Library,Armory,Cathedral", "bosses under their wing")
    click("Add piece")
    local piece = char(ns, "b").gear.pieces[1]
    eq(piece.src.npc, 4543, "the boss's NPC")
    eq(piece.src.zone, 796, "in the dungeon")
    startPiece(ns, 557, "INVTYPE_FEET", true)
    pick("Choose...", "Dungeon or raid")
    pick("Choose...", "Stratholme")
    pick("Choose...", "Anything in it (trash)")
    click("Add piece")
    local trash = char(ns, "b").gear.pieces[2]
    eq(trash.src.t, "zonedrop", "trash is a zone drop")
    eq(trash.src.zone, 2017, "in the dungeon")
end

function T.pick_the_currency_vendor(ns)
    startPiece(ns, 600, "INVTYPE_WAIST")
    pick("Choose...", "Vendor")
    pick("Choose...", "Pix Xizzix · Stranglethorn Vale")
    says("A vendor needs a price.", "what's missing")
    pick("None", "A currency")
    pick("Choose...", "Tarnished Undermine Real")
    for _, b in ipairs(STUB.EditBoxes(GamePlanFrame)) do if b.numeric and b:GetText() == "" then STUB.Type(b, "100"); break end end
    STUB.RunTimers()
    click("Add piece")
    local src = char(ns, "b").gear.pieces[1].src
    eq(src.t, "vendor", "vendor")
    eq(src.npc, 227853, "Pix Xizzix")
    eq(src.zone, 33, "in Stranglethorn")
    eq(src.cost.cur, 3469, "the currency")
    eq(src.cost.amt, 100, "how many")
end

function T.pick_a_faction_and_a_quartermaster(ns)
    startPiece(ns, 601, "INVTYPE_SHOULDER")
    pick("Choose...", "Reputation")
    pick("Choose...", "Theramore Expeditionary Force")
    pick("—", "Exalted")
    click("Add piece")
    local src = char(ns, "b").gear.pieces[1].src
    eq(src.faction, 2799, "the faction")
    eq(src.standing, "Exalted", "the standing")
    startPiece(ns, 602, "INVTYPE_HAND", true)
    pick("Choose...", "Vendor")
    pick("Choose...", "Bryanna Embreeze · Theramore Expeditionary Force")
    pick("None", "Gold")
    for _, b in ipairs(STUB.EditBoxes(GamePlanFrame)) do if b.numeric and b:GetText() == "" then STUB.Type(b, "19"); break end end
    STUB.RunTimers()
    click("Add piece")
    local vendor = char(ns, "b").gear.pieces[2].src
    eq(vendor.npc, 263569, "the quartermaster")
    eq(vendor.cost.copper, 190000, "19 gold")
end

function T.crafted_without_a_recipe(ns)
    startPiece(ns, 558, "INVTYPE_CHEST")
    pick("Choose...", "Crafted")
    pick("Choose...", "Tailoring")
    click("Add piece")
    local src = char(ns, "b").gear.pieces[1].src
    eq(src.t, "craft", "crafted")
    eq(src.skill, 197, "Tailoring")
    eq(src.spell, 0, "no recipe")
end

function T.what_is_missing_is_said(ns)
    openPlanner(ns)
    says("Put an item in the box first.")
    STUB.Type(itemBox(ns), "4242")
    STUB.RunTimers()
    says("Pick where it comes from.")
    click("Add piece")
    eq(#char(ns, "b").gear.pieces, 0, "nothing added")
end

function T.right_click_edits_and_removes(ns)
    plan()
    importWarrior(ns)
    STUB.Click(pieceTile("Neck"), "RightButton")
    STUB.RunTimers()
    says("Edit Neck", "the form edits the piece")
    eq(char(ns, "b").gear.pieces[2].have, false, "a right click doesn't tick")
    pick("Neck", "Back")
    click("Save changes")
    eq(char(ns, "b").gear.pieces[2].slot, "Back", "slot changed")
    STUB.Click(tile(function(d) return d.piece == char(ns, "b").gear.pieces[2] end), "RightButton")
    STUB.RunTimers()
    local count = #char(ns, "b").gear.pieces
    arm("Remove piece")
    confirm("Click again to remove")
    STUB.RunTimers()
    eq(#char(ns, "b").gear.pieces, count - 1, "removed")
end

function T.editing_keeps_an_exact_price(ns)
    plan()
    importWarrior(ns)
    local chest
    for _, p in ipairs(char(ns, "b").gear.pieces) do if p.slot == "Chest" then chest = p end end
    STUB.Click(tile(function(d) return d.piece == chest end), "RightButton")
    STUB.RunTimers()
    click("Save changes")
    eq(chest.src.cost.copper, 228529, "the price to the copper")
    eq(chest.src.item, 227404, "the token")
end

function T.gear_lists_plan_ahead(ns)
    plan()
    importWarrior(ns)
    local udder = char(ns, "b")
    click("Lists...")
    click("New list")
    eq(#udder.gearLists, 1, "a second list")
    says("Planning ahead. The shopping list uses Main list.")
    socket(ns, "Neck")
    STUB.Type(itemBox(ns), "22150")
    STUB.RunTimers()
    click("Add piece")
    eq(#udder.gearLists[1].pieces, 1, "the piece went in the list being viewed")
    eq(#udder.gear.pieces, 8, "the active list is untouched")
    open(ns, "gear", "shopping")
    says("Blackrock Spire · Upper", "the shopping list still follows the active list")
    open(ns, "gear", "planner")
    pick("List 2", "Main list · active")
    yes(not shown():find("Planning ahead", 1, true), "viewing the active list")
    pick("Main list · active", "List 2")
    click("Make active")
    eq(#udder.gear.pieces, 1, "the planned-ahead list is active now")
    eq(#udder.gearLists[1].pieces, 8, "the old one kept")
    yes(not shown():find("Planning ahead", 1, true), "back on the active list")
end

function T.gear_lists_rename_and_delete(ns)
    plan()
    importWarrior(ns)
    local udder = char(ns, "b")
    click("Lists...")
    click("New list")
    type("List 2", "Phase 1 raid")
    eq(udder.gearLists[1].name, "Phase 1 raid", "renamed")
    arm("Delete")
    confirm("Click again to confirm")
    STUB.RunTimers()
    eq(#udder.gearLists, 0, "deleted")
    yes(not buttons("Delete")[1], "the only list can't be deleted")
end

function T.import_can_be_undone(ns)
    plan()
    importWarrior(ns)
    local old = char(ns, "b").gear.pieces
    click("Import from Wowhead")
    pasteBox():SetText(WARRIOR)
    click("Import gear")
    says("Imported 8 pieces.")
    yes(char(ns, "b").gear.pieces ~= old, "replaced")
    click("Undo")
    eq(char(ns, "b").gear.pieces, old, "the old list is back")
end

function T.clear_all_and_undo(ns)
    plan()
    importWarrior(ns)
    local old = char(ns, "b").gear.pieces
    arm("Clear all")
    confirm("Click again to confirm")
    STUB.RunTimers()
    eq(#char(ns, "b").gear.pieces, 0, "cleared")
    says("Cleared 8 pieces.")
    click("Undo")
    eq(char(ns, "b").gear.pieces, old, "back")
end

function T.pieces_another_character_can_send(ns)
    G.bags[0] = { { 22150, 1 }, { 12936, 1, bound = true }, slots = 16 }     -- in Soul's bags
    plan()
    importWarrior(ns)                                                         -- Udder's plan
    local neck, wrist = pieceTile("Neck"), pieceTile("Wrist")
    eq(neck.held:IsShown(), true, "Soul's spare neck can be sent")
    eq(wrist.held:IsShown(), false, "a soulbound copy can't")
    eq(#ns.Pages.HeldElsewhere(char(ns, "a"), char(ns, "a").gear.pieces[1] or { k = "g", idType = "item", id = 22150 }), 0,
        "a character's own bags don't count as elsewhere")
    open(ns, "gear", "shopping")
    eq(pieceTile("Neck").held:IsShown(), true, "on the shopping list too")
end

function T.worn_enchants_tick_or_show_a_stand_in(ns)
    -- Wrist 20011 (Enchant Bracer - Superior Stamina) on the planned wrist; Hands 25080 (Enchant
    -- Gloves - Superior Agility) on other gloves than the planned ones.
    plan()
    ns.State.Get().sel = "a"                                    -- the plan of Soul, who is logged in
    importWarrior(ns)
    local soul = char(ns, "a")
    local function piece(slot, k)
        for _, p in ipairs(soul.gear.pieces) do if p.slot == slot and p.k == k then return p end end
    end
    local wristItem = piece("Wrist", "g").id
    table.insert(soul.gear.pieces, { k = "g", slot = "Hands", idType = "item", id = 500, src = { t = "other", raw = "" }, have = false })
    G.equipped = { [9] = wristItem, [10] = 99999 }
    G.enchanted = { [9] = ns.Locations.ENCHANT_SPELLS[20011], [10] = ns.Locations.ENCHANT_SPELLS[25080] }
    yes(G.enchanted[9] and G.enchanted[10], "the shipped enchant IDs")
    STUB.Fire("PLAYER_EQUIPMENT_CHANGED")
    STUB.RunTimers()
    eq(piece("Wrist", "e").have, true, "the enchant on the planned item ticks")
    eq(piece("Hands", "e").have, false, "on a stand-in it doesn't")
    open(ns, "gear", "planner")
    local tile = tile(function(d) return d.piece == piece("Hands", "e") end)
    eq(tile.tick:IsShown(), true, "a tick shows")
    eq(tile.tick.vertex[2] < 1, true, "in amber, for the stand-in")
end

function T.reputation_cards_show_if_the_standing_is_there(ns)
    G.reps = { { factionID = 730, name = "Stormpike Guard", currentStanding = 9500 } }    -- Honored
    plan()
    ns.State.Get().sel = "a"                                  -- Soul, logged in, so read
    importWarrior(ns)
    open(ns, "gear", "shopping")
    local title = buttons("Stormpike Guard")[1]
    yes(title, "the faction's card")
    eq(title.fontString.textColor[2] < .5, true, "red: Exalted is needed, Soul is Honored")
    G.reps[1].currentStanding = 42500
    STUB.Fire("UPDATE_FACTION")
    STUB.RunTimers()
    STUB.RunTimers()                                          -- the page redraws a frame later
    title = buttons("Stormpike Guard")[1]
    eq(ns.Facts.Peek(G.player.guid).reps[730], 42500, "read again")
    eq(title.fontString.textColor[1] < .5, true, "green once Exalted")
    click("Stormpike Guard")
    eq(GamePlanDB.ui.tab, "character", "opens the character")
    eq(GamePlanDB.ui.sub.character, "reputation", "on the Reputation tab")
    eq(ns.State.Get().sel, "a", "of the piece's character")
end

function T.entering_a_dungeon_says_what_is_needed(ns)
    plan()
    ns.State.Get().sel = "a"                                  -- Soul, the one logged in
    importWarrior(ns)
    ns.Window.Toggle()
    local before = #STUB.printed
    G.instance = { name = "Blackrock Spire", kind = "party", id = 229 }
    STUB.Fire("ZONE_CHANGED_NEW_AREA")
    STUB.RunTimers()
    local line = STUB.printed[#STUB.printed]
    eq(#STUB.printed, before + 1, "one line")
    yes(line:find("Soul needs 1 piece here", 1, true), "what's needed: " .. line)
    yes(line:find("[Shopping list]", 1, true), "a link to the list")
    STUB.Fire("ZONE_CHANGED_NEW_AREA")
    STUB.RunTimers()
    eq(#STUB.printed, before + 1, "said once a visit")
    STUB.ClickLink("addon:GamePlan:shop")
    STUB.RunTimers()
    eq(GamePlanDB.ui.tab, "gear", "the link opens the shopping list")
    eq(GamePlanDB.ui.sub.gear, "shopping")
    G.instance = nil
    STUB.Fire("ZONE_CHANGED_NEW_AREA")
    STUB.RunTimers()
    ns.db.notify.dungeons = false
    G.instance = { name = "Blackrock Spire", kind = "party", id = 229 }
    STUB.Fire("ZONE_CHANGED_NEW_AREA")
    STUB.RunTimers()
    eq(#STUB.printed, before + 1, "turned off in Settings")
end

function T.info_page(ns)
    plan()
    open(ns, "info")
    says("Version " .. ns.VERSION, "the version")
    says("game build 70959", "the build, for reports")
    says("Report missing data")
    says("Regrowth")
    yes(STUB.texturesUsed["Interface\\AddOns\\GamePlan\\Media\\Regrowth"], "the guild banner")
    local urls = {}
    for _, b in ipairs(STUB.EditBoxes(GamePlanFrame)) do if b:IsVisible() then urls[b:GetText()] = b end end
    yes(urls["https://discord.gg/regrowth"], "Discord to copy")
    yes(urls["https://regrowth.gg/"], "the website to copy")
    local curse = urls["https://www.curseforge.com/wow/addons/game-plan-legacy-and-alt-planner"]
    yes(curse, "CurseForge to copy")
    STUB.Type(curse, "something else")
    eq(curse:GetText(), "https://www.curseforge.com/wow/addons/game-plan-legacy-and-alt-planner", "typing changes nothing")
end

return T

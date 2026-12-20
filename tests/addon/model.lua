-- Tests for Data/ and Model/: master data, the plan, snapshots and which characters exist.

local T = {}

local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function yes(value, what) if not value then error(what, 2) end end

-- Loads saved data without logging in, so no character is read from the stand-in game.
local function login() STUB.Fire("ADDON_LOADED", "GamePlan") end

local SOUL = { guid = "Player-1-0001", name = "Soul", cls = "Warlock", race = "Troll", faction = "Horde", level = 60 }

-- Master data --------------------------------------------------------------------------------------

function T.master_data_loaded(ns)
    eq(ns.Master.DATA_VERSION, 1, "data version")
    eq(#ns.Master.ALL, 65, "challenges")
    eq(ns.Master.ALL[1].id, "cls:Druid:25", "first challenge")
    eq(ns.Master.ZONES[2437][1], "Ragefire Chasm", "zones keyed by number")
end

-- The plan in saved data -----------------------------------------------------------------------------

function T.fresh_plan_on_first_load(ns)
    login()
    local state = ns.State.Get()
    eq(state.v, 2, "version")
    eq(#state.chars, 0, "characters")
    eq(state.account.ruleset, "Normal", "account ruleset")
end

function T.saved_plan_cleaned_on_load(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "x", name = "", level = 99, cls = "Monk" } }, sel = "x" } }
    login()
    local char = ns.State.Get().chars[1]
    eq(char.name, "Unnamed", "name")
    eq(char.level, 60, "level")
    eq(char.cls, "Warrior", "class")
    eq(ns.State.Get().sel, "x", "selection")
end

function T.unreadable_plan_replaced(ns)
    GamePlanDB = { version = 1, state = "garbage" }
    login()
    eq(#ns.State.Get().chars, 0, "characters")
end

function T.new_ids_look_like_the_websites(ns)
    for _ = 1, 20 do
        local id = ns.State.NewId()
        yes(id:match("^c[a-z0-9]+$") and #id == 8, "bad id " .. id)
    end
end

-- Characters ------------------------------------------------------------------------------------------

function T.first_login_adds_and_links(ns)
    login()
    local char, changed = ns.Characters.Arrive(SOUL)
    eq(#ns.State.Get().chars, 1, "characters")
    eq(char.gp.guid, SOUL.guid, "linked")
    eq(char.cls, "Warlock", "class")
    eq(char.level, 60, "level")
    eq(ns.State.Get().sel, char.id, "selected")
    eq(changed, true, "reported as a change")
    local _, again = ns.Characters.Arrive(SOUL)
    eq(again, false, "no change the second time")
    eq(ns.Facts.Peek(SOUL.guid).level, 60, "level fact")
    eq(ns.Facts.Peek(SOUL.guid).seen.level, 1766000000, "level seen time")
end

function T.login_links_a_planned_character_by_name(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "p1", name = "soul", levelGoal = 60, t = { ["dng:3"] = "plan" } } } } }
    login()
    local char = ns.Characters.Arrive(SOUL)
    eq(#ns.State.Get().chars, 1, "a second character was added")
    eq(char.id, "p1", "the planned character")
    eq(char.name, "Soul", "name from the game")
    eq(char.t["dng:3"], "plan", "plan kept")
end

function T.linked_character_found_after_a_rename(ns)
    login()
    ns.Characters.Arrive(SOUL)
    local renamed = {}
    for k, v in pairs(SOUL) do renamed[k] = v end
    renamed.name = "Soulfire"
    local char = ns.Characters.Arrive(renamed)
    eq(#ns.State.Get().chars, 1, "characters")
    eq(char.name, "Soulfire", "new name")
end

function T.same_name_different_character_is_new(ns)
    login()
    ns.Characters.Arrive(SOUL)
    local other = {}
    for k, v in pairs(SOUL) do other[k] = v end
    other.guid = "Player-1-0002"
    ns.Characters.Arrive(other)
    eq(#ns.State.Get().chars, 2, "characters")
end

function T.level_only_ever_raised(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "p1", name = "Soul", level = 60 } } } }
    login()
    local low = {}
    for k, v in pairs(SOUL) do low[k] = v end
    low.level = 12
    eq(ns.Characters.Arrive(low).level, 60, "level")
end

function T.website_only_characters_kept_but_hidden(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "w1", name = "Planned" }, { id = "w2", name = "Soul" } } } }
    login()
    ns.Characters.Arrive(SOUL)
    local existing = ns.Characters.Existing()
    eq(#existing, 1, "existing characters")
    eq(existing[1].id, "w2", "the logged-in one")
    eq(#ns.State.Get().chars, 2, "planned character still in the plan")
end

function T.remove_deletes_the_snapshot(ns)
    login()
    local char = ns.Characters.Arrive(SOUL)
    ns.Characters.Remove(char.id)
    eq(#ns.State.Get().chars, 0, "characters")
    eq(ns.Facts.Peek(SOUL.guid), nil, "snapshot")
    eq(ns.State.Get().sel, nil, "selection")
end

function T.plan_keeps_website_ids_as_strings(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "a", name = "A", recipes = { ["14146"] = true } } } } }
    login()
    eq(ns.State.Get().chars[1].recipes["14146"], true, "recipe keyed by string")
end

-- Surnames ---------------------------------------------------------------------------------------------

function T.surname_from_the_second_return(ns)
    STUB.game.player.surname = "Juice"
    STUB.Login("GamePlan")
    local char = ns.State.Get().chars[1]
    eq(char.name, "Soul", "first name")
    eq(char.surname, "Juice", "surname")
    eq(ns.Facts.Peek(STUB.game.player.guid).surname, "Juice", "surname fact")
end

function T.surname_from_one_string(ns)
    STUB.game.player.name = "Soul Juice"
    STUB.Login("GamePlan")
    local char = ns.State.Get().chars[1]
    eq(char.name, "Soul", "first name")
    eq(char.surname, "Juice", "surname")
end

function T.surname_links_the_right_plan_character(ns)
    GamePlanDB = { version = 1, state = { chars = {
        { id = "x", name = "Soul", surname = "Other", cls = "Mage" },
        { id = "y", name = "Soul", surname = "Juice", cls = "Warlock" },
    } } }
    STUB.game.player.surname = "Juice"
    STUB.Login("GamePlan")
    eq(ns.State.CharById("y").gp.guid, STUB.game.player.guid, "linked by both names")
    eq(ns.State.CharById("x").gp, nil, "the other Soul left alone")
end

function T.no_surname_keeps_the_plans(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "y", name = "Soul", surname = "Juice", cls = "Warlock" } } } }
    STUB.Login("GamePlan")
    eq(ns.State.CharById("y").surname, "Juice", "surname kept")
end

return T

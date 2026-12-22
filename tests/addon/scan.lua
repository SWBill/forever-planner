-- Tests for Scan/ and Model/FromGame.lua: reading the game and applying it to the plan.

local T = {}

local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function yes(value, what) if not value then error(what, 2) end end

local G = STUB.game
local function login() STUB.Login("GamePlan"); STUB.RunTimers() end   -- and let the game settle
-- Reads everything again, as opening the window does.
local function reread(ns) ns.Window.Open(); ns.Window.Toggle(); STUB.RunTimers() end
local function me(ns) return ns.State.Get().chars[1] end
local function facts(ns) return ns.Facts.Peek(G.player.guid) end

-- The account's Legacy challenges as the game lists them: a few, with the website's names.
local function legacyGame(done)
    G.achievements = { [15577] = { 61502, 62009, 62011 }, [15587] = { 62028 }, [15593] = { 70001 },
        [15597] = { 70010 }, [15596] = { 70020 }, [92] = { 500 } }
    G.achievementInfo = {
        [61502] = { name = "Novice Druid", points = 1 },
        [62009] = { name = "Novice Warlock", points = 1 },
        [62011] = { name = "Master Warlock", points = 1 },
        [62028] = { name = "Journeyman Tailor", points = 1 },
        [70001] = { name = "Novice Spelunker", points = 1 },
        [70010] = { name = "Sergeant!", desc = "Reach Sergeant", points = 1 },   -- matched by its text
        [70020] = { name = "Something New", points = 1 },                        -- not ours
        [500] = { name = "Level 10", points = 0 },                               -- not a Legacy challenge
    }
    for id in pairs(done or {}) do G.achievementInfo[id].completed = true end
end

local function listening()
    local names = {}
    for event, frames in pairs(STUB.events) do
        if next(frames) then names[#names + 1] = event end
    end
    table.sort(names)
    return table.concat(names, ",")
end

-- Who the character is -------------------------------------------------------------------------------

function T.login_adds_the_character(ns)
    G.player.race, G.player.raceToken = "Undead", "Scourge"
    login()
    local char = me(ns)
    eq(char.name, "Soul", "name")
    eq(char.cls, "Warlock", "class")
    eq(char.race, "Undead", "race from the game's token")
    eq(char.faction, "Horde", "faction")
    eq(char.level, 60, "level")
end

function T.forevers_own_race_by_name(ns)
    G.player.race, G.player.raceToken = "Skyborne", "SkyborneToken"
    login()
    eq(me(ns).race, "Skyborne", "race")
end

function T.silent_login_with_scans(ns)
    legacyGame()
    login()
    eq(#STUB.printed, 0, "chat lines")
end

-- Professions -------------------------------------------------------------------------------------

function T.professions_fill_empty_slots(ns)
    G.professions = { { name = "Tailoring", skill = 300, line = 197 }, { name = "Enchanting", skill = 280, line = 333 },
        false, { name = "Fishing", skill = 120, line = 356 }, { name = "Cooking", skill = 300, line = 185 } }
    login()
    local char = me(ns)
    eq(char.profs[1].p, "Enchanting", "slot 1 (sorted by name)")
    eq(char.profs[1].goal, 300, "a new character's goal, as the website's blankChar")
    eq(char.profs[1].skill, 280, "slot 1 skill")
    eq(char.profs[2].p, "Tailoring", "slot 2")
    eq(char.fishing, "Levelling", "fishing")
    eq(char.cooking, "Max", "cooking")
    eq(facts(ns).skills.Tailoring, 300, "skills fact")
end

function T.professions_update_the_planned_slots(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "p", name = "Soul", cls = "Warlock",
        profs = { { p = "Mining", skill = 10, goal = 300, drop = true, after = { p = "Tailoring", skill = 0, goal = 300 } },
                  { p = "Herbalism", skill = 50, goal = 300 } } } } } }
    G.professions = { { name = "Tailoring", skill = 120, line = 197 }, { name = "Alchemy", skill = 40, line = 171 } }
    login()
    local char = me(ns)
    eq(char.profs[1].p, "Mining", "dropped profession kept in its slot")
    eq(char.profs[1].after.skill, 120, "replacement's skill")
    eq(char.profs[2].p, "Alchemy", "a slot the character no longer has is replaced")
    eq(char.profs[2].skill, 40, "its skill")
    eq(char.profs[2].goal, 300, "the plan's goal kept")
end

-- Items -------------------------------------------------------------------------------------------

function T.bags_and_gear_counted(ns)
    G.bags = { [0] = { { 6948, 1 }, { 2589, 20 }, false, { 2589, 12 } }, [1] = { { 14146, 1 } } }
    G.equipped = { [1] = 16806, [5] = 14146 }
    login()
    local items = facts(ns).items
    eq(items[2589].bags, 32, "stacks added up")
    eq(items[14146].bags, 1, "bag count")
    eq(items[14146].equipped, 1, "equipped count")
    eq(items[16806].equipped, 1, "worn item")
end

function T.gear_ticked_when_owned_and_manual_ticks_kept(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "p", name = "Soul", gear = { pieces = {
        { slot = "Head", id = 16806 }, { slot = "Neck", id = 999, have = true }, { slot = "Back", id = 123 },
        { k = "e", slot = "Chest", idType = "spell", id = 16806 } } } } } } }
    G.equipped = { [1] = 16806 }
    login()
    local pieces = me(ns).gear.pieces
    eq(pieces[1].have, true, "owned piece ticked")
    eq(pieces[2].have, true, "hand tick kept")
    eq(pieces[3].have, false, "piece not owned")
    eq(pieces[4].have, false, "enchant untouched")
end

function T.bank_read_while_open(ns)
    G.bags = { [0] = { { 2589, 5 } }, [6] = { { 2589, 40 }, { 7911, 2 } } }
    login()
    eq(facts(ns).items[7911], nil, "bank read before it opened")
    STUB.Fire("BANKFRAME_OPENED")
    eq(facts(ns).items[7911].bank, 2, "bank on opening")
    G.bags[6] = { { 2589, 40 } }
    STUB.Fire("BAG_UPDATE_DELAYED")
    STUB.RunTimers()
    eq(facts(ns).items[7911], nil, "bank after a change while open")
    STUB.Fire("BANKFRAME_CLOSED")
    eq(STUB.Listening("BANKFRAME_CLOSED"), false, "still listening once closed")
    G.bags[6] = nil                       -- the game stops showing the bank once it's closed
    G.bags[0] = { { 2589, 1 } }
    STUB.Fire("BAG_UPDATE_DELAYED")
    STUB.RunTimers()
    eq(facts(ns).items[2589].bank, 40, "bank counts kept after closing")
    eq(facts(ns).items[2589].bags, 1, "bag counts updated")
end

function T.bags_read_after_changes_once_per_burst(ns)
    login()
    G.bags = { [0] = { { 2589, 3 } } }
    for _ = 1, 5 do STUB.Fire("BAG_UPDATE_DELAYED") end
    STUB.Fire("PLAYER_EQUIPMENT_CHANGED", 1)
    eq(#STUB.timers, 1, "reads scheduled for a burst")
    STUB.RunTimers()
    eq(facts(ns).items[2589].bags, 3, "bags after the burst")
end

function T.skills_read_after_a_skill_up(ns)
    login()
    G.professions = { { name = "Tailoring", skill = 255, line = 197 } }
    STUB.Fire("SKILL_LINES_CHANGED")
    STUB.Fire("SKILL_LINES_CHANGED")
    eq(#STUB.timers, 1, "reads scheduled for a burst")
    STUB.RunTimers()
    eq(me(ns).profs[1].skill, 255, "skill after the burst")
end

-- Recipes -----------------------------------------------------------------------------------------

function T.recipes_read_from_the_profession_window(ns)
    login()
    G.trade = { profession = "Tailoring", recipes = { [18560] = true, [18451] = false, [12092] = true } }
    STUB.Fire("TRADE_SKILL_SHOW")
    eq(facts(ns).recipes, nil, "read before the list settled")
    STUB.Fire("TRADE_SKILL_LIST_UPDATE")
    STUB.Fire("TRADE_SKILL_LIST_UPDATE")
    eq(#STUB.timers, 1, "one read for a burst of updates")
    STUB.RunTimers()
    eq(facts(ns).recipes.Tailoring[18560], true, "learned recipe")
    eq(facts(ns).recipes.Tailoring[18451], nil, "unlearned recipe")
    eq(me(ns).recipes["18560"], true, "plan keyed by string, as the website")
    STUB.Fire("TRADE_SKILL_CLOSE")
    eq(STUB.Listening("TRADE_SKILL_LIST_UPDATE"), false, "list listener left behind")
end

function T.blank_profession_name_waits(ns)
    login()
    G.trade = { profession = "", recipes = { [2657] = true } }
    STUB.Fire("TRADE_SKILL_SHOW")
    STUB.RunTimers()
    eq(facts(ns).recipes, nil, "recipes stored under a blank name")
    G.trade.profession = "Mining"
    STUB.Fire("TRADE_SKILL_LIST_UPDATE")
    STUB.RunTimers()
    eq(facts(ns).recipes.Mining[2657], true, "read once the name arrives")
end

function T.someone_elses_recipes_ignored(ns)
    login()
    G.trade = { profession = "Tailoring", recipes = { [18560] = true }, linked = true }
    STUB.Fire("TRADE_SKILL_SHOW")
    STUB.RunTimers()
    eq(facts(ns).recipes, nil, "a linked profession was stored")
end

-- Legacy ------------------------------------------------------------------------------------------

function T.legacy_challenges_found_and_matched(ns)
    legacyGame()
    login()
    local legacy = GamePlanDB.legacy
    eq(legacy.ids[61502], "cls:Druid:25", "by name")
    eq(legacy.ids[70010], "rank:3", "by description")
    eq(legacy.ids[70020], false, "an achievement that isn't ours")
    eq(legacy.ids[500], nil, "an achievement worth no points")
    eq(legacy.unmatched[70020], "Something New", "unmatched list")
    eq(legacy.build, "70959", "build recorded")
end

function T.legacy_matched_by_id_before_name(ns)
    G.achievements = { [15620] = { 62041 } }
    G.achievementInfo = { [62041] = { name = "Renamed by a patch", points = 1 } }
    login()
    eq(GamePlanDB.legacy.ids[62041], "rank:3", "a known ID matched whatever its name")
end

function T.legacy_points_read(ns)
    legacyGame()
    G.renown = 23
    login()
    eq(GamePlanDB.legacy.points, 23, "points")
    eq(GamePlanDB.legacy.max, 65, "max")
end

function T.level_goal_counts_as_planning(ns)
    legacyGame({ [62011] = true })
    G.player.level = 40
    GamePlanDB = { version = 1, state = { chars = {
        { id = "w", name = "Soul", cls = "Warlock", level = 40 },                  -- goal 60 by default
        { id = "h", name = "Hard", cls = "Warlock", level = 55, gp = { guid = "Player-1-0002" } } } } }
    login()
    eq(ns.State.CharById("w").t["cls:Warlock:60"], "done", "credited to the one planning level 60")
end

function T.done_challenge_credited_to_the_planner(ns)
    legacyGame({ [70001] = true })
    GamePlanDB = { version = 1, state = { chars = {
        { id = "x", name = "Other", cls = "Mage", level = 50, gp = { guid = "Player-1-0002" } },
        { id = "p", name = "Soul", cls = "Warlock", level = 30, t = { ["dng:1"] = "plan" } } } } }
    login()
    eq(ns.State.CharById("p").t["dng:1"], "done", "credited to the planned character")
    eq(ns.State.CharById("x").t["dng:1"], nil, "not to the other")
end

function T.done_challenge_credited_to_the_highest_level_who_could(ns)
    legacyGame({ [62011] = true, [62028] = true, [70010] = true })
    G.player.level = 40
    GamePlanDB = { version = 1, state = { chars = {
        { id = "w", name = "Soul", cls = "Warlock", level = 40, levelGoal = 45 },   -- not planning 60
        { id = "h", name = "Hard", cls = "Warlock", level = 55, hc = true, gp = { guid = "Player-1-0002" } },
        { id = "b", name = "Bank", cls = "Warlock", level = 58, noLegacy = true, gp = { guid = "Player-1-0003" } },
        { id = "t", name = "Tailor", cls = "Mage", level = 20, gp = { guid = "Player-1-0004" },
          profs = { { p = "Tailoring", skill = 100, goal = 300 }, {} } } } } }
    login()
    eq(ns.State.CharById("h").t["cls:Warlock:60"], "done", "Master Warlock: highest-level warlock, not the bank character")
    eq(ns.State.CharById("t").t["prof:Tailoring:150"], "done", "Journeyman Tailor: the only tailor")
    eq(ns.State.CharById("w").t["rank:3"], "done", "PvP rank: not the hardcore character")
end

function T.done_in_game_counts_with_nobody_to_credit(ns)
    legacyGame({ [62011] = true, [61502] = true })
    G.player.class = "WARRIOR"
    G.player.level = 10
    login()
    local account = ns.Legacy.WithGame(ns.Legacy.Account(ns.State.Get().chars), GamePlanDB.legacy.done)
    eq(account.res["cls:Warlock:60"].status, "done", "Master Warlock done in game")
    eq(account.res["cls:Warlock:60"].credit, nil, "credited to nobody")
    eq(account.res["cls:Warlock:60"].game, true, "marked as the game's")
    eq(account.earned, 2, "both counted as earned")
end

function T.challenge_the_plan_already_counts_left_alone(ns)
    legacyGame({ [62009] = true })
    login()                  -- a level 60 warlock already counts Novice Warlock as done
    eq(me(ns).t["cls:Warlock:25"], nil, "ticked although already counted")
end

function T.done_is_never_read_again(ns)
    legacyGame({ [62009] = true })
    login()
    STUB.achievementReads = 0
    reread(ns)
    -- 7 Legacy achievements known, one of them unmatched and one done: 5 to read
    eq(STUB.achievementReads, 5, "achievements read again")
end

function T.rediscovered_on_a_new_build(ns)
    legacyGame()
    login()
    G.achievementInfo[70030] = { name = "Novice Spelunker", points = 1 }
    G.achievements[15593] = { 70001, 70030 }
    reread(ns)
    eq(GamePlanDB.legacy.ids[70030], nil, "rediscovered without a new build")
    G.build = "71000"
    reread(ns)
    eq(GamePlanDB.legacy.ids[70030], "dng:1", "found after a new build")
end

function T.empty_achievement_list_tried_again(ns)
    G.achievements, G.achievementInfo = {}, {}
    login()
    eq(GamePlanDB.legacy.build, nil, "an empty list was taken as the truth")
    legacyGame()
    reread(ns)
    eq(GamePlanDB.legacy.ids[61502], "cls:Druid:25", "found on the next read")
end

function T.earned_challenge_read_straight_away(ns)
    legacyGame()
    login()
    G.achievementInfo[70001].completed = true
    STUB.Fire("ACHIEVEMENT_EARNED", 500)
    eq(GamePlanDB.legacy.done["dng:1"], nil, "read for an achievement that isn't a challenge")
    STUB.Fire("ACHIEVEMENT_EARNED", 70001)
    eq(GamePlanDB.legacy.done["dng:1"], true, "read for a challenge")
end

function T.legacy_command_lists_unmatched(ns)
    legacyGame()
    login()
    STUB.Slash("legacy")
    local text = table.concat(STUB.printed, "\n")
    yes(text:find("found in the game: 7, matched to the planner's: 6", 1, true), "counts: " .. text)
    yes(text:find("70020  Something New", 1, true), "unmatched line")
end

-- When scans run ------------------------------------------------------------------------------------

function T.listeners_are_only_the_designed_ones(ns)
    G.player.level = 30
    login()
    local idle = "ACHIEVEMENT_EARNED,BAG_UPDATE_DELAYED,BANKFRAME_OPENED,PLAYER_ENTERING_WORLD,PLAYER_EQUIPMENT_CHANGED,PLAYER_LEVEL_UP,SKILL_LINES_CHANGED,TRADE_SKILL_SHOW,UPDATE_FACTION,ZONE_CHANGED_NEW_AREA"
    eq(listening(), idle, "events")
    ns.Window.Open()
    eq(listening(), idle, "events with the window open")
    ns.Window.Toggle()
    eq(listening(), idle, "events after closing")
end

function T.logout_reads_nothing(ns)
    G.player.level = 40
    G.professions = { { name = "Mining", skill = 150, line = 186 } }
    G.bags = { [0] = { { 2589, 4 } } }
    G.renown = 23
    legacyGame()
    login()
    -- What Forever answers while logging out.
    G.professions, G.bags, G.renown = {}, {}, 0
    STUB.Fire("PLAYER_LOGOUT")
    eq(facts(ns).skills.Mining, 150, "skills")
    eq(facts(ns).items[2589].bags, 4, "bags")
    eq(GamePlanDB.legacy.points, 23, "points")
end

function T.unready_game_keeps_the_last_good_facts(ns)
    G.professions = { { name = "Mining", skill = 150, line = 186 } }
    G.bags = { [0] = { { 2589, 4 } } }
    G.renown = 23
    legacyGame()
    login()
    G.professions, G.bags, G.renown, G.maxPoints = {}, {}, 0, 0
    reread(ns)
    eq(facts(ns).skills.Mining, 150, "skills")
    eq(me(ns).profs[1].skill, 150, "plan skill")
    eq(facts(ns).items[2589].bags, 4, "bags")
    eq(GamePlanDB.legacy.points, 23, "points")
    eq(GamePlanDB.legacy.max, 65, "max")
end

function T.bags_read_once_the_game_has_them(ns)
    G.bags = {}                           -- not loaded at login
    STUB.Login("GamePlan")
    G.bags = { [0] = { { 2589, 4 } } }
    STUB.RunTimers()
    eq(facts(ns).items[2589].bags, 4, "bags a few seconds after login")
end

function T.no_level_listener_at_max_level(ns)
    login()
    eq(STUB.Listening("PLAYER_LEVEL_UP"), false, "level-up listener at 60")
end

function T.no_level_listener_for_a_bank_character(ns)
    GamePlanDB = { version = 1, state = { chars = { { id = "p", name = "Soul", noLegacy = true } } } }
    G.player.level = 12
    login()
    eq(STUB.Listening("PLAYER_LEVEL_UP"), false, "level-up listener on a bank character")
end

function T.level_up_raises_level_and_stops_at_max(ns)
    G.player.level = 58
    login()
    STUB.Fire("PLAYER_LEVEL_UP", 59)
    eq(me(ns).level, 59, "level from the event")
    STUB.Fire("PLAYER_LEVEL_UP", 60)
    eq(me(ns).level, 60, "level 60")
    eq(STUB.Listening("PLAYER_LEVEL_UP"), false, "listener left on at max level")
end

function T.scans_wait_for_combat_to_end(ns)
    login()
    G.combat = true
    G.player.level = 60
    G.professions = { { name = "Mining", skill = 200, line = 186 } }
    ns.Window.Open()
    eq(me(ns).profs[1].p, "", "read during combat")
    eq(STUB.Listening("PLAYER_REGEN_ENABLED"), true, "waiting for combat to end")
    G.combat = false
    STUB.Fire("PLAYER_REGEN_ENABLED")
    eq(me(ns).profs[1].p, "Mining", "read after combat")
    eq(STUB.Listening("PLAYER_REGEN_ENABLED"), false, "still waiting")
end

function T.secret_values_keep_the_last_good_facts(ns)
    G.player.level = 40
    G.professions = { { name = "Mining", skill = 150, line = 186 } }
    G.bags = { [0] = { { 2589, 4 } } }
    login()
    rawset(_G, "issecretvalue", function(v) return v == "SECRET" end)
    G.player.level = "SECRET"
    G.professions = { { name = "Mining", skill = "SECRET", line = 186 } }
    G.bags = { [0] = { { "SECRET", 1 } } }
    reread(ns)
    eq(me(ns).level, 40, "level kept")
    eq(me(ns).profs[1].skill, 150, "skill kept")
    eq(facts(ns).skills.Mining, 150, "skills snapshot kept")
    eq(facts(ns).level, 40, "level snapshot kept")
    eq(facts(ns).items[2589].bags, 4, "items snapshot kept")
    rawset(_G, "issecretvalue", nil)
end

function T.facts_announced(ns)
    local facts, plan = 0, 0
    ns.Bus.On("test", ns.MSG.FACTS_CHANGED, function() facts = facts + 1 end)
    ns.Bus.On("test", ns.MSG.STATE_CHANGED, function() plan = plan + 1 end)
    login()
    eq(facts, 2, "FACTS_CHANGED at login and once settled")
    eq(plan, 1, "STATE_CHANGED at login (a new character)")
    reread(ns)
    eq(facts, 3, "FACTS_CHANGED on a read")
    eq(plan, 1, "STATE_CHANGED with nothing new")
end

-- Reputation ---------------------------------------------------------------------------------------------

local function repGame()
    G.reps = {
        { factionID = 67, name = "Horde", isHeader = true },
        { factionID = 76, name = "Orgrimmar", currentStanding = 9500 },
        { factionID = 530, name = "Darkspear Trolls", currentStanding = 42999 },
        { factionID = 1118, name = "Classic", isHeader = true },
        { factionID = 169, name = "Steamwheedle Cartel", isHeader = true, isChild = true, isHeaderWithRep = true, currentStanding = 3100 },
        { factionID = 21, name = "Booty Bay", isChild = true, currentStanding = 4000 },
        { factionID = 1, name = "Inactive", isHeader = true },
        { factionID = 92, name = "Gelkis Clan Centaur", currentStanding = -3500 },
    }
    G.folded = { [609] = { name = "Cenarion Circle", currentStanding = 2000 } }
end

function T.reputations_read_after_login(ns)
    repGame()
    login()
    local reps = facts(ns).reps
    eq(reps[76], 9500, "a listed faction")
    eq(reps[169], 3100, "a heading with its own bar")
    eq(reps[609], 2000, "a shipped faction under a folded heading, read by ID")
    eq(reps[67], nil, "a plain heading isn't a faction")
    local f = ns.db.factions
    eq(f.group[76], 67, "filed under its heading")
    eq(f.group[21], 1118, "a sub-heading's faction goes under the top heading")
    eq(f.group[92], nil, "the Inactive heading files nothing")
    eq(f.names[1118], "Classic", "heading name")
    yes(f.heading[67] < f.heading[1118], "headings keep their order")
end

function T.reputation_changes_are_read_once_a_burst_settles(ns)
    repGame()
    login()
    G.reps[2].currentStanding = 9600
    STUB.Fire("UPDATE_FACTION")
    STUB.Fire("UPDATE_FACTION")
    STUB.RunTimers()
    eq(facts(ns).reps[76], 9600, "the new standing")
end

function T.a_faction_not_listed_any_more_keeps_being_read(ns)
    repGame()
    login()
    -- The player folds the Horde heading: Orgrimmar drops out of the list.
    table.remove(G.reps, 2)
    G.folded[76] = { name = "Orgrimmar", currentStanding = 9700 }
    STUB.Fire("UPDATE_FACTION")
    STUB.RunTimers()
    eq(facts(ns).reps[76], 9700, "read by ID")
    eq(ns.db.factions.group[76], 67, "keeps the heading it was last seen under")
end

return T

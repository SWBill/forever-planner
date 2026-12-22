-- Game Plan -- Scan/Schedule.lua
-- When each scan runs (ADDON_DESIGN.md 6.1), and what happens with what it reads: stored as
-- facts, applied to the plan, announced on the bus.
--
-- Nothing is read at logout: by then Forever is tearing the character down and answers with
-- empty bags, no professions and zero points (seen in the first in-game test, and noted by
-- AltStable for rested XP). So things are read a few seconds after login and again when the game
-- says they changed, with a burst of changes leading to one read.

local _, ns = ...
local Scan, Facts, FromGame, State, Characters = ns.Scan, ns.Facts, ns.FromGame, ns.State, ns.Characters
local Events, Bus, MSG, Util = ns.Events, ns.Bus, ns.MSG, ns.Util

local MAX_LEVEL = ns.Master.LV[#ns.Master.LV][1]
local SETTLE = 3         -- seconds after login before bags and professions are read
local QUIET = 2          -- seconds of quiet after a change before reading
local me                 -- the logged-in character's plan entry, once known
local bankOpen = false
local deferred = {}      -- scans asked for during combat, run when it ends

-- Runs a scan now, or after combat if a fight is on.
local function WhenCalm(name, scan)
    if not InCombatLockdown() then scan(); return end
    deferred[name] = scan
    Events.On("ScanCombat", "PLAYER_REGEN_ENABLED", function()
        Events.Off("ScanCombat", "PLAYER_REGEN_ENABLED")
        local due = deferred
        deferred = {}
        for _, run in pairs(due) do run() end
    end)
end

local function Announce(planChanged)
    Bus.Fire(MSG.FACTS_CHANGED)
    if planChanged then State.Changed("game") end
end

-- Each scan: read, store, apply. Each returns true if the plan changed.
local function ReadIdentity()
    local info = Scan.Character.Identity()
    if not info then return false end
    local changed
    me, changed = Characters.Arrive(info)
    return changed
end

-- An empty list when the character had professions is the game not answering yet, not a
-- character who dropped every profession at once.
local function ReadSkills()
    local skills, complete = Scan.Character.Skills()
    if not complete then return false end
    local known = (Facts.Peek(me.gp.guid) or {}).skills
    if next(skills) == nil and known and next(known) ~= nil then return false end
    Facts.Set(me.gp.guid, "skills", skills)
    return FromGame.Skills(me, skills)
end

local function ReadCarried()
    local facts = Facts.For(me.gp.guid)
    facts.items = facts.items or {}
    if not Scan.Items.Carried(facts.items) then return false end
    facts.seen.items = time()
    local changed = FromGame.Items(me, facts.items)
    local worn = Scan.Items.Worn()
    if worn then
        facts.worn = worn
        changed = FromGame.Enchants(me, worn) or changed
    end
    return changed
end

local function ReadBank()
    local facts = Facts.For(me.gp.guid)
    facts.items = facts.items or {}
    if not Scan.Items.Bank(facts.items) then return false end
    facts.seen.bank = time()
    return FromGame.Items(me, facts.items)
end

-- Reputations are facts only: nothing in the plan follows from them.
local function ReadReputation()
    local facts = Facts.For(me.gp.guid)
    facts.reps = facts.reps or {}
    if Scan.Reputation.Read(facts.reps, ns.db.factions) then facts.seen.reps = time() end
end

local function ReadLegacy()
    return FromGame.Legacy(State.Get(), Scan.Legacy.Read(ns.db.legacy))
end

-- Everything that can be read at any time: shortly after login, and when the window opens.
local function ReadAll()
    local changed = ReadIdentity()
    if not me then return end
    changed = ReadSkills() or changed
    changed = ReadCarried() or changed
    if bankOpen then changed = ReadBank() or changed end
    changed = ReadLegacy() or changed
    ReadReputation()
    Announce(changed)
end

-- Level-ups: 59 in a character's life, and off for good at max level or on a bank character.
local function WatchLevel()
    if me.level >= MAX_LEVEL or me.noLegacy then return end
    Events.On("ScanLevel", "PLAYER_LEVEL_UP", function(_, level)
        local info = Scan.Character.Identity()
        if info then
            info.level = level      -- the event knows the new level before the game's level does
            me = Characters.Arrive(info)
            Announce(true)
        end
        if me.level >= MAX_LEVEL then Events.Off("ScanLevel", "PLAYER_LEVEL_UP") end
    end)
end

-- Bags, worn gear and, while it's open, the bank.
local ReadItemsSoon = Util.Coalesce(QUIET, function()
    WhenCalm("items", function()
        local changed = ReadCarried()
        if bankOpen then changed = ReadBank() or changed end
        Announce(changed)
    end)
end)

local ReadSkillsSoon = Util.Coalesce(QUIET, function()
    WhenCalm("skills", function() Announce(ReadSkills()) end)
end)

local function WatchItems()
    Events.On("ScanItems", "BAG_UPDATE_DELAYED", ReadItemsSoon)
    Events.On("ScanItems", "PLAYER_EQUIPMENT_CHANGED", ReadItemsSoon)
    Events.On("ScanSkills", "SKILL_LINES_CHANGED", ReadSkillsSoon)
end

-- The bank is read when it opens, and on bag changes while it's open. Never on closing: the game
-- has already stopped showing it.
local function WatchBank()
    Events.On("ScanBank", "BANKFRAME_OPENED", function()
        bankOpen = true
        Events.On("ScanBankOpen", "BANKFRAME_CLOSED", function()
            bankOpen = false
            Events.OffAll("ScanBankOpen")
        end)
        WhenCalm("bank", function() Announce(ReadBank()) end)
    end)
end

-- Recipes, once a profession window's list has settled.
local ReadRecipesSoon = Util.Coalesce(.5, function()
    if not me then return end
    local profession, known = Scan.Recipes.Read()
    if not profession then return end
    local facts = Facts.For(me.gp.guid)
    facts.recipes = facts.recipes or {}
    facts.recipes[profession] = known
    facts.seen.recipes = time()
    Announce(FromGame.Recipes(me, known, profession))
end)

local function WatchProfessions()
    Events.On("ScanProfession", "TRADE_SKILL_SHOW", function()
        Events.On("ScanProfessionOpen", "TRADE_SKILL_LIST_UPDATE", ReadRecipesSoon)
        Events.On("ScanProfessionOpen", "TRADE_SKILL_CLOSE", function()
            Events.OffAll("ScanProfessionOpen")
        end)
        ReadRecipesSoon()
    end)
end

-- Reputation comes in bursts (every kill), so a burst leads to one read.
local ReadReputationSoon = Util.Coalesce(5, function()
    WhenCalm("reps", function() ReadReputation(); Announce(false) end)
end)

local function WatchReputation()
    Events.On("ScanReputation", "UPDATE_FACTION", ReadReputationSoon)
end

local function WatchAchievements()
    Events.On("ScanLegacy", "ACHIEVEMENT_EARNED", function(_, achievement)
        if Scan.Legacy.IsChallenge(ns.db.legacy, achievement) then
            WhenCalm("legacy", function() Announce(ReadLegacy()) end)
        end
    end)
end

-- Another profile is in use: the logged-in character's entry is that profile's.
Bus.On("Schedule", MSG.PROFILE_CHANGED, function()
    if not me then return end
    local guid = me.gp.guid
    me = nil
    for _, char in ipairs(State.Get().chars) do
        if char.gp and char.gp.guid == guid then me = char end
    end
end)

Bus.On("Schedule", MSG.WINDOW_SHOWN, function()
    if me then WhenCalm("all", ReadAll) end
end)

Events.On("Schedule", "PLAYER_LOGIN", function()
    Events.Off("Schedule", "PLAYER_LOGIN")
    -- Who the character is is known straight away; the rest once the game has loaded it.
    local changed = ReadIdentity()
    if not me then return end
    Announce(changed)
    WatchLevel()
    WatchItems()
    WatchBank()
    WatchProfessions()
    WatchAchievements()
    WatchReputation()
    C_Timer.After(SETTLE, function() WhenCalm("all", ReadAll) end)
end)

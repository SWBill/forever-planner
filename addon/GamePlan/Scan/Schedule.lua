-- Game Plan -- Scan/Schedule.lua
-- When each scan runs (ADDON_DESIGN.md 6.1), and what happens with what it reads: stored as
-- facts, applied to the plan, announced on the bus. With the window closed, the addon only acts
-- at login, logout, a level-up, the bank, a profession window and an earned achievement.

local _, ns = ...
local Scan, Facts, FromGame, State, Characters = ns.Scan, ns.Facts, ns.FromGame, ns.State, ns.Characters
local Events, Bus, MSG, Util = ns.Events, ns.Bus, ns.MSG, ns.Util

local MAX_LEVEL = ns.Master.LV[#ns.Master.LV][1]
local me                 -- the logged-in character's plan entry, once known
local windowOpen = false
local deferred = {}      -- scans asked for during combat, run when it ends

-- Runs a scan now, or after combat if a fight is on. Logout doesn't wait: the game saves straight
-- after, and secret values read as unknown, keeping the last good facts.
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

local function ReadSkills()
    local skills, complete = Scan.Character.Skills()
    if not complete then return false end
    Facts.Set(me.gp.guid, "skills", skills)
    return FromGame.Skills(me, skills)
end

local function ReadCarried()
    local facts = Facts.For(me.gp.guid)
    facts.items = facts.items or {}
    if not Scan.Items.Carried(facts.items) then return false end
    facts.seen.items = time()
    return FromGame.Items(me, facts.items)
end

local function ReadBank()
    local facts = Facts.For(me.gp.guid)
    facts.items = facts.items or {}
    if not Scan.Items.Bank(facts.items) then return false end
    facts.seen.bank = time()
    return FromGame.Items(me, facts.items)
end

local function ReadLegacy()
    return FromGame.Legacy(State.Get(), Scan.Legacy.Read(ns.db.legacy))
end

-- Everything that can be read at any time: at login, when the window opens, and at logout.
local function ReadAll()
    local changed = ReadIdentity()
    if not me then return end
    changed = ReadSkills() or changed
    changed = ReadCarried() or changed
    changed = ReadLegacy() or changed
    Announce(changed)
end

-- Level-ups: the cheapest listener there is (59 in a character's life), and off for good at max
-- level or on a bank character.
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

-- Profession windows: recipes once the list has settled, skills when the window closes.
local ReadRecipesSoon = Util.Coalesce(.5, function()
    if not me then return end
    local profession, known = Scan.Recipes.Read()
    if not profession then return end
    local facts = Facts.For(me.gp.guid)
    facts.recipes = facts.recipes or {}
    facts.recipes[profession] = known
    facts.seen.recipes = time()
    Announce(FromGame.Recipes(me, known))
end)

local function WatchProfessions()
    Events.On("ScanProfession", "TRADE_SKILL_SHOW", function()
        Events.On("ScanProfessionOpen", "TRADE_SKILL_LIST_UPDATE", ReadRecipesSoon)
        Events.On("ScanProfessionOpen", "TRADE_SKILL_CLOSE", function()
            Events.OffAll("ScanProfessionOpen")
            if me then WhenCalm("skills", function() Announce(ReadSkills()) end) end
        end)
        ReadRecipesSoon()
    end)
end

-- The bank, when it opens and again when it closes.
local function WatchBank()
    Events.On("ScanBank", "BANKFRAME_OPENED", function()
        Events.On("ScanBankOpen", "BANKFRAME_CLOSED", function()
            Events.OffAll("ScanBankOpen")
            Announce(ReadBank())
        end)
        WhenCalm("bank", function() Announce(ReadBank()) end)
    end)
end

local function WatchAchievements()
    Events.On("ScanLegacy", "ACHIEVEMENT_EARNED", function(_, achievement)
        if Scan.Legacy.IsChallenge(ns.db.legacy, achievement) then
            WhenCalm("legacy", function() Announce(ReadLegacy()) end)
        end
    end)
end

-- While the window is open, what it shows stays current; these listeners go when it closes.
local RefreshOpenWindow = Util.Coalesce(1, function()
    if not (windowOpen and me) then return end
    local changed = ReadSkills()
    Announce(ReadCarried() or changed)
end)

Bus.On("Schedule", MSG.WINDOW_SHOWN, function()
    windowOpen = true
    WhenCalm("all", ReadAll)
    Events.On("ScanWindow", "BAG_UPDATE_DELAYED", RefreshOpenWindow)
    Events.On("ScanWindow", "SKILL_LINES_CHANGED", RefreshOpenWindow)
end)
Bus.On("Schedule", MSG.WINDOW_HIDDEN, function()
    windowOpen = false
    Events.OffAll("ScanWindow")
end)

Events.On("Schedule", "PLAYER_LOGIN", function()
    Events.Off("Schedule", "PLAYER_LOGIN")
    ReadAll()
    if not me then return end
    WatchLevel()
    WatchProfessions()
    WatchBank()
    WatchAchievements()
    Events.On("Schedule", "PLAYER_LOGOUT", ReadAll)
end)

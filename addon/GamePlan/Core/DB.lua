-- Game Plan -- Core/DB.lua
-- The saved data: defaults for anything missing, upgrade steps for old saved data, and the
-- READY message once it's loaded. Each part of the data is added here as the part is built.

local addonName, ns = ...

local DB_VERSION = 4

ns.DEFAULT_MINIMAP_ANGLE = 225

local DEFAULTS = {
    debug = false,
    ui = {
        scale = 100,                -- window size, percent; frames only (UI/Style.lua)
        text = 100,                 -- text size, percent; independent of the window size
        fonts = { body = false, heading = false, number = false },   -- false: the game's font
        tab = "roster",
        sub = {},                   -- tab key -> last sub-tab
        -- width, height and pos are only saved once the player moves or resizes the window
    },
    minimap = { hide = false, angle = ns.DEFAULT_MINIMAP_ANGLE },
    notify = { dungeons = true },   -- the chat line on entering a dungeon or raid (UI/Nudge.lua)
    facts = {},                     -- character GUID -> snapshot (Model/Facts.lua)
    -- the account's Legacy challenges (Scan/Legacy.lua): achievement ID -> our challenge ID (or
    -- false if unmatched), the game build they were found in, completed challenges, points
    legacy = { ids = {}, unmatched = {}, done = {} },
    -- the game's factions (Scan/Reputation.lua): faction ID -> its name, the heading it's listed
    -- under, its place in the list; heading ID -> its place among the headings
    factions = { names = {}, group = {}, place = {}, heading = {} },
    -- profiles: name -> plan, and profile: the one in use; set up by Model/State.lua once the
    -- saved data is loaded
}

-- UPGRADES[n] turns version n-1 data into version n.
local UPGRADES = {
    -- 2: places are picked from the shipped lists now, so typed-in locations aren't kept.
    [2] = function(db) db.locations = nil end,
    -- 3: the plan becomes the "Default" profile; more can be made (ADDON_DESIGN.md 8d).
    [3] = function(db)
        db.profiles = { Default = db.state }
        db.profile = "Default"
        db.state = nil
    end,
    -- 4: website sync is dropped; the addon stands on its own (ADDON_DESIGN.md step 9).
    [4] = function(db) db.sync = nil end,
}

local function Load()
    local db = GamePlanDB
    if type(db) ~= "table" then
        db = { version = DB_VERSION }
        GamePlanDB = db
    end
    -- Saved data from a newer Game Plan is left marked as newer; only older data is upgraded.
    db.version = db.version or DB_VERSION
    for version = db.version + 1, DB_VERSION do
        UPGRADES[version](db)
        db.version = version
    end
    ns.Util.Fill(db, DEFAULTS)
    ns.db = db
end

ns.Events.On("DB", "ADDON_LOADED", function(_, loaded)
    if loaded ~= addonName then return end
    ns.Events.Off("DB", "ADDON_LOADED")
    Load()
    ns.Bus.Fire(ns.MSG.READY)
end)

-- Game Plan -- Core/DB.lua
-- The saved data: defaults for anything missing, upgrade steps for old saved data, and the
-- READY message once it's loaded. Each part of the data is added here as the part is built.

local addonName, ns = ...

local DB_VERSION = 1

ns.DEFAULT_MINIMAP_ANGLE = 225

local DEFAULTS = {
    debug = false,
    sync = { unlocked = false },
    ui = {
        scale = 100,                -- window size, percent; frames only (UI/Style.lua)
        text = 100,                 -- text size, percent; independent of the window size
        fonts = { body = false, heading = false, number = false },   -- false: the game's font
        tab = "roster",
        sub = {},                   -- tab key -> last sub-tab
        -- width, height and pos are only saved once the player moves or resizes the window
    },
    minimap = { hide = false, angle = ns.DEFAULT_MINIMAP_ANGLE },
    facts = {},                     -- character GUID -> snapshot (Model/Facts.lua)
    -- the account's Legacy challenges (Scan/Legacy.lua): achievement ID -> our challenge ID (or
    -- false if unmatched), the game build they were found in, completed challenges, points
    legacy = { ids = {}, unmatched = {}, done = {} },
    -- locations the player added by hand (Logic/Locations.lua): NPC names they typed, and
    -- location templates, offered in the Add a piece form and exported by the share code
    locations = { npcs = {}, list = {} },
    -- state, the plan, is set up by Model/State.lua once the saved data is loaded
}

-- UPGRADES[n] turns version n-1 data into version n. None yet: version 1 is the first.
local UPGRADES = {}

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

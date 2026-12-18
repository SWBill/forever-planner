-- Game Plan -- Core/DB.lua
-- The saved data: defaults for anything missing, upgrade steps for old saved data, and the
-- READY message once it's loaded. Each part of the data is added here as the part is built.

local addonName, ns = ...

local DB_VERSION = 1

local DEFAULTS = {
    debug = false,
    sync = { unlocked = false },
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

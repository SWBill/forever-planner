-- Game Plan -- Core/Bus.lua
-- Messages between the addon's own parts, so lower layers can announce changes without
-- knowing who's listening (ADDON_DESIGN.md 3.2). Only the messages listed here exist.

local _, ns = ...

ns.MSG = {
    READY = "READY",                    -- saved data is loaded; modules can set themselves up
    STATE_CHANGED = "STATE_CHANGED",    -- the plan changed
    FACTS_CHANGED = "FACTS_CHANGED",    -- a scan stored new facts
    STYLE_CHANGED = "STYLE_CHANGED",    -- fonts, text size or window size changed
    SYNC_CHANGED = "SYNC_CHANGED",      -- sync was unlocked or hidden
    WINDOW_SHOWN = "WINDOW_SHOWN",      -- the main window opened (scans refresh what it shows)
    WINDOW_HIDDEN = "WINDOW_HIDDEN",    -- the main window closed
    NAMES_CHANGED = "NAMES_CHANGED",    -- item or quest names the game was asked for have loaded
    PROFILE_CHANGED = "PROFILE_CHANGED", -- another profile (plan) is now in use
}

local registry = ns.Util.NewRegistry()

local function Check(message)
    if not ns.MSG[message] then error("Game Plan: unknown message " .. tostring(message), 3) end
end

ns.Bus = {
    -- handler(message, ...) is called with whatever Fire was given
    On = function(owner, message, handler) Check(message); registry.Add(owner, message, handler) end,
    Off = registry.Remove,
    OffAll = registry.RemoveOwner,
    Fire = function(message, ...) Check(message); registry.Deliver(message, ...) end,
}

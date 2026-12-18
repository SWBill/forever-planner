-- Forever Legacy Planner -- Core/Init.lua
-- Namespace, saved data with defaults, a tiny message bus, events and slash commands.

local ADDON, ns = ...
local L = ns.L

ns.ADDON = ADDON
ns.MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\Media\\"

local function Meta(field)
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    return get and get(ADDON, field) or nil
end
ns.VERSION = Meta("Version") or "dev"

-- Saved data -------------------------------------------------------------------------------------
-- Everything is account wide, in ForeverLegacyPlannerDB. Defaults fill in whatever is missing, so
-- adding a setting later never needs an upgrade step. `version` is for real reshapes of old data.
ns.DB_VERSION = 1
ns.DEFAULTS = {
    version = 1,
    ui = {
        scale = 100,                 -- window size, percent (frames only)
        textSize = 14,               -- base text size in game UI units, independent of `scale`
        fonts = { body = "flp:sourcesans", heading = "flp:cinzel", number = "flp:sourcesans" },
        classColour = true,
        tab = "roster",
        sub = {},                    -- [tab] = last sub-tab
        collapsed = {},              -- [section id] = true
        w = 1100, h = 720,
        pos = nil,                   -- { point, relPoint, x, y }
    },
    minimap = { show = true, angle = 225 },
    sync = { unlocked = false },
    debug = false,
}

local function Fill(target, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(target[k]) ~= "table" then target[k] = {} end
            Fill(target[k], v)
        elseif target[k] == nil then
            target[k] = v
        end
    end
end
ns.Fill = Fill

function ns.LoadDB()
    if type(ForeverLegacyPlannerDB) ~= "table" then ForeverLegacyPlannerDB = {} end
    local db = ForeverLegacyPlannerDB
    Fill(db, ns.DEFAULTS)
    db.version = ns.DB_VERSION
    ns.db = db
    return db
end

-- Message bus ------------------------------------------------------------------------------------
-- ns.On("STYLE", fn) / ns.Fire("STYLE"): STYLE (fonts, text size, window size changed),
-- SYNC (sync unlocked or hidden), MINIMAP (button shown or hidden).
local listeners = {}
function ns.On(msg, fn)
    listeners[msg] = listeners[msg] or {}
    table.insert(listeners[msg], fn)
end
function ns.Fire(msg, ...)
    for _, fn in ipairs(listeners[msg] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then ns.Debug("listener for " .. msg .. ": " .. tostring(err)) end
    end
end

function ns.Print(msg)
    print("|cff4ec2d3Forever Legacy Planner|r: " .. tostring(msg))
end
function ns.Debug(msg)
    if ns.db and ns.db.debug then ns.Print("|cff93a1b0" .. tostring(msg) .. "|r") end
end

-- Events -----------------------------------------------------------------------------------------
local events = CreateFrame("Frame")
ns.events = events
local handlers = {}
function ns.Event(name, fn)
    if not handlers[name] then
        handlers[name] = {}
        events:RegisterEvent(name)
    end
    table.insert(handlers[name], fn)
end
events:SetScript("OnEvent", function(_, name, ...)
    for _, fn in ipairs(handlers[name] or {}) do
        local ok, err = pcall(fn, ...)
        if not ok then ns.Debug(name .. ": " .. tostring(err)) end
    end
end)

-- Slash commands ---------------------------------------------------------------------------------
-- /flp link and /flp unlink are deliberately left out of the help (ADDON_DESIGN.md 7.1).
SLASH_FOREVERLEGACYPLANNER1 = "/flp"
SlashCmdList.FOREVERLEGACYPLANNER = function(text)
    local cmd = strlower(strtrim(text or ""))
    if cmd == "" then
        ns.UI.Toggle()
    elseif cmd == "help" then
        ns.Print(L.HELP_HEAD)
        print("  " .. L.HELP_OPEN)
        print("  " .. L.HELP_MINIMAP)
        print("  " .. L.HELP_RESET)
    elseif cmd == "minimap" then
        ns.db.minimap.show = not ns.db.minimap.show
        ns.Fire("MINIMAP")
    elseif cmd == "reset" then
        ns.UI.ResetWindow()
    elseif cmd == "settings" then
        ns.UI.Open("settings")
    elseif cmd == "link" then
        ns.db.sync.unlocked = true
        ns.Print(L.SYNC_ON)
        ns.Fire("SYNC")
    elseif cmd == "unlink" then
        ns.db.sync.unlocked = false
        ns.Print(L.SYNC_OFF)
        ns.Fire("SYNC")
    elseif cmd == "debug" then
        ns.db.debug = not ns.db.debug
        ns.Print("debug " .. (ns.db.debug and "on" or "off"))
    else
        ns.Print(L.HELP_OPEN)
    end
end

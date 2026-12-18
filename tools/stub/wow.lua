-- A stand-in for the parts of the WoW API that Game Plan uses, for testing outside the game.
-- Strict on purpose: calling a frame method or reading a global that isn't defined here is an
-- error, so a misspelt API name fails a test instead of passing silently. Each API added here
-- should be one a Forever addon is known to use (ADDON_DESIGN.md 8.1).

STUB = { printed = {}, errors = {}, frames = {}, timers = {}, events = {}, memoryKB = 120 }

-- Frames ---------------------------------------------------------------------------------------
local Frame = {}
Frame.__index = function(_, key)
    local method = rawget(Frame, key)
    -- Methods start with a capital letter (as in the game); other keys are the stub's own fields.
    if method == nil and type(key) == "string" and key:match("^%u") then
        error("stub: frame method not defined: " .. key, 2)
    end
    return method
end

function Frame:RegisterEvent(event)
    self.registered[event] = true
    STUB.events[event] = STUB.events[event] or {}
    STUB.events[event][self] = true
end
function Frame:UnregisterEvent(event)
    self.registered[event] = nil
    if STUB.events[event] then STUB.events[event][self] = nil end
end
function Frame:IsEventRegistered(event) return self.registered[event] == true end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end

function CreateFrame(kind, name, parent, template)
    local frame = setmetatable({ kind = kind, name = name, parent = parent, template = template,
        registered = {}, scripts = {} }, Frame)
    STUB.frames[#STUB.frames + 1] = frame
    if name then _G[name] = frame end
    return frame
end

-- Globals the addon reads -------------------------------------------------------------------------
UIParent = CreateFrame("Frame", "UIParent")
SlashCmdList = {}

C_AddOns = {
    GetAddOnMetadata = function(addon, field)
        if field == "Version" then return "0.0.0-test" end
    end,
}
function UpdateAddOnMemoryUsage() end
function GetAddOnMemoryUsage() return STUB.memoryKB end

C_Timer = { After = function(seconds, fn) STUB.timers[#STUB.timers + 1] = fn end }

function geterrorhandler()
    return function(err) STUB.errors[#STUB.errors + 1] = tostring(err) end
end
function securecallfunction(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
end

function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strlower(s) return s:lower() end
print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    STUB.printed[#STUB.printed + 1] = table.concat(parts, " ")
end

-- Driving the stand-in from tests --------------------------------------------------------------
function STUB.Fire(event, ...)
    local listeners = {}
    for frame in pairs(STUB.events[event] or {}) do listeners[#listeners + 1] = frame end
    for _, frame in ipairs(listeners) do
        local handler = frame.scripts.OnEvent
        if handler then handler(frame, event, ...) end
    end
end

function STUB.RunTimers()
    local due = STUB.timers
    STUB.timers = {}
    for _, fn in ipairs(due) do fn() end
end

-- The game's start-up order: saved data, then login.
function STUB.Login(addonName)
    STUB.Fire("ADDON_LOADED", addonName)
    STUB.Fire("PLAYER_LOGIN")
end

function STUB.Slash(text)
    SlashCmdList.GAMEPLAN(text)
end

function STUB.Listening(event)
    return next(STUB.events[event] or {}) ~= nil
end

-- Reading an undefined global is an error from here on, except the saved data before it's loaded.
STUB.MAY_BE_NIL = { GamePlanDB = true }
setmetatable(_G, { __index = function(_, key)
    if STUB.MAY_BE_NIL[key] then return nil end
    error("stub: global not defined: " .. tostring(key), 2)
end })

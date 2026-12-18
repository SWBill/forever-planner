-- Game Plan -- Core/Slash.lua
-- /gameplan and its subcommands. Other parts add their own commands here, and the window
-- sets what a bare /gameplan does, so this file never needs to know about them.

local _, ns = ...
local L = ns.L

local commands = {}     -- name -> { run = fn, help = text or nil (nil keeps it out of help) }
local order = {}        -- names in the order they were added, for the help list
local default           -- what a bare /gameplan does

local Slash = {}
ns.Slash = Slash

function Slash.Add(name, run, help)
    if not commands[name] then order[#order + 1] = name end
    commands[name] = { run = run, help = help }
end

function Slash.SetDefault(run)
    default = run
end

Slash.Add("help", function()
    ns.Print(L.HELP_HEADING)
    if default then print("  " .. L.HELP_OPEN) end
    for _, name in ipairs(order) do
        local help = commands[name].help
        if help then print("  " .. help) end
    end
end, L.HELP_HELP)

Slash.Add("mem", function()
    UpdateAddOnMemoryUsage()
    ns.Print(L.MEMORY:format(GetAddOnMemoryUsage(ns.NAME)))
end, L.HELP_MEM)

-- Hidden: sync stays out of sight unless you know these (ADDON_DESIGN.md 7.1).
local function SetSync(on)
    ns.db.sync.unlocked = on
    ns.Print(on and L.SYNC_ON or L.SYNC_OFF)
    ns.Bus.Fire(ns.MSG.SYNC_CHANGED, on)
end
Slash.Add("link", function() SetSync(true) end)
Slash.Add("unlink", function() SetSync(false) end)

Slash.Add("debug", function()
    ns.db.debug = not ns.db.debug
    ns.Print(ns.db.debug and L.DEBUG_ON or L.DEBUG_OFF)
end)

SLASH_GAMEPLAN1 = "/gameplan"
SlashCmdList.GAMEPLAN = function(text)
    local name, rest = strtrim(text or ""):match("^(%S*)%s*(.-)$")
    name = strlower(name)
    if name == "" then
        if default then default() else commands.help.run() end
        return
    end
    local command = commands[name]
    if command then command.run(rest) else ns.Print(L.UNKNOWN_COMMAND) end
end

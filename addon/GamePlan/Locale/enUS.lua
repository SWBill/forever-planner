-- Game Plan -- Locale/enUS.lua
-- Every word the player sees. A translation is a new file filling ns.L with the same keys.

local _, ns = ...

-- A missing key shows the key itself, so a gap is visible rather than an error.
ns.L = setmetatable({}, { __index = function(_, key) return key end })
local L = ns.L

L.TITLE = "Game Plan"

L.HELP_HEADING = "Game Plan commands:"
L.HELP_OPEN = "/gameplan - open or close the window"
L.HELP_HELP = "/gameplan help - this list"
L.HELP_MEM = "/gameplan mem - show how much memory Game Plan is using"
L.UNKNOWN_COMMAND = "Unknown command. Type /gameplan help for the list."

L.MEMORY = "Memory in use: %.0f KB"

L.SYNC_ON = "Sync is unlocked for this account."
L.SYNC_OFF = "Sync is hidden."
L.DEBUG_ON = "Debug messages on."
L.DEBUG_OFF = "Debug messages off."

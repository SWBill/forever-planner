-- Game Plan -- Core/Init.lua
-- Constants every file shares, chat output, and the one way we call code that might fail.

local addonName, ns = ...

ns.NAME = addonName
ns.VERSION = C_AddOns.GetAddOnMetadata(addonName, "Version")
ns.ICON = 979575                                          -- inv_inscription_scroll_kings
ns.ICON_PATH = "Interface\\Icons\\inv_inscription_scroll_kings"

local PREFIX = "|cffffd100" .. ns.L.TITLE .. ":|r "

-- Chat output: answers to commands, and the dungeon line (UI/Nudge.lua), which can be turned off.
function ns.Print(text)
    print(PREFIX .. text)
end

function ns.Debug(text)
    if ns.db and ns.db.debug then
        print(PREFIX .. "|cff9d9d9d" .. tostring(text) .. "|r")
    end
end

-- Runs a handler. An error goes to the game's error handler (so BugSack and the like show it)
-- and doesn't stop the caller, so one broken handler can't take the others down with it.
ns.SafeCall = securecallfunction

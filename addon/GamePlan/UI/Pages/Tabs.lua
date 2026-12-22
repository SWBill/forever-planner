-- Game Plan -- UI/Pages/Tabs.lua
-- The window's tabs, in the website's order (ADDON_DESIGN.md 8.2). Each page file adds its own
-- page; a page's sub-pages are tabs inside its cards.

local _, ns = ...
local L = ns.L

local function Tab(key, label)
    ns.Window.AddTab({ key = key, label = label })
end

Tab("roster", L.TAB_ROSTER)
Tab("character", L.TAB_CHARACTER)
Tab("gear", L.TAB_GEAR)
Tab("professions", L.TAB_PROFESSIONS)
Tab("legacy", L.TAB_LEGACY)
Tab("account", L.TAB_ACCOUNT)
Tab("info", L.TAB_INFO)

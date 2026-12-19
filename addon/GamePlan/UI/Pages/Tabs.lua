-- Game Plan -- UI/Pages/Tabs.lua
-- The window's tabs and sub-tabs, in the website's order (ADDON_DESIGN.md 8.2). Each page file
-- adds its own page; Placeholders.lua, loaded last, fills any not built yet.

local _, ns = ...
local L = ns.L

local function Tab(key, label, subs, shown)
    ns.Window.AddTab({ key = key, label = label, subs = subs, shown = shown })
end

Tab("roster", L.TAB_ROSTER)
Tab("character", L.TAB_CHARACTER, {
    { key = "details", label = L.SUB_DETAILS },
    { key = "professions", label = L.SUB_PROFESSIONS },
    { key = "legacy", label = L.SUB_LEGACY } })
Tab("gear", L.TAB_GEAR, {
    { key = "planner", label = L.SUB_GEAR_PLANNER },
    { key = "shopping", label = L.SUB_SHOPPING } })
Tab("professions", L.TAB_PROFESSIONS)
Tab("legacy", L.TAB_LEGACY, {
    { key = "overview", label = L.SUB_OVERVIEW },
    { key = "advisor", label = L.SUB_ADVISOR } })
Tab("account", L.TAB_ACCOUNT)
Tab("sync", L.TAB_SYNC, nil, function() return ns.db.sync.unlocked end)

-- Game Plan -- UI/Pages/Placeholders.lua
-- The website's tabs, in its order, each showing a "not built yet" note. Temporary: as each
-- real page is built, its tab moves to that page's own file and its line here is deleted.

local _, ns = ...
local L, Style, W, Layout = ns.L, ns.Style, ns.Widgets, ns.Layout

local function Placeholder(title)
    local section, note
    return {
        Build = function(frame)
            section = W.Section(frame, title)
            note = W.Text(frame, "note")
            note:SetText(L.NOT_BUILT:format(title))
        end,
        Layout = function(frame, width)
            local column = Layout.Column(frame, 8, 8)
            column:Add(section.heading, Style.Line("heading"))
            column:Add(section.rule, 1, 4)
            section.rule:SetSize(width - 16, 1)
            column:Add(note, W.Wrap(note, width - 16), 8)
            return column.y + 8
        end,
    }
end

local function Tab(key, label, subs)
    ns.Window.AddTab({ key = key, label = label, subs = subs,
        shown = key == "sync" and function() return ns.db.sync.unlocked end or nil })
    if subs then
        for _, sub in ipairs(subs) do ns.Window.AddPage(key .. "/" .. sub.key, Placeholder(sub.label)) end
    else
        ns.Window.AddPage(key, Placeholder(label))
    end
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
Tab("sync", L.TAB_SYNC)

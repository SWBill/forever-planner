-- Game Plan -- UI/Pages/Placeholders.lua
-- A "not built yet" note for each page that doesn't exist yet. Temporary: loaded last, it only
-- fills the pages no file has added, and is deleted once every page is built.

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

for _, spec in ipairs({
    { "gear/planner", L.SUB_GEAR_PLANNER }, { "gear/shopping", L.SUB_SHOPPING }, { "sync", L.TAB_SYNC },
}) do
    if not ns.Window.HasPage(spec[1]) then ns.Window.AddPage(spec[1], Placeholder(spec[2])) end
end

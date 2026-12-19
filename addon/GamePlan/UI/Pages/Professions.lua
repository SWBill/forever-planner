-- Game Plan -- UI/Pages/Professions.lua
-- Profession coverage: who takes each profession across the account, as on the website.

local _, ns = ...
local L, Style, W, Kit, Layout, Pages, State = ns.L, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State

local parts = {}

local function Build(frame)
    parts.section = W.Section(frame, L.PROFESSION_COVERAGE)
    parts.note = W.Text(frame, "note")
    parts.note:SetText(L.PROFESSION_COVERAGE_NOTE)
    parts.table = Kit.Table(frame, {
        { header = L.COL_PROFESSION },
        { header = L.COL_COUNT },
        { header = L.COL_AT_MAX },
        { header = L.COL_CHARACTERS, wrap = true, min = 120 },
    })
end

-- A holder's entry: "Name 300 · drop" in their class colour.
local function Holder(entry)
    local prof, char = entry.x, entry.c
    local text = Kit.ClassName(char.cls, char.name) .. (prof.goal > 0 and Kit.Color("muted", " " .. prof.goal) or "")
    if prof.drop then text = text .. Kit.Color("short", L.DROP_SUFFIX) end
    if prof.after then text = text .. Kit.Color("muted", L.FROM_60_SUFFIX) end
    return text
end

local STATUS = {
    covered = function() return Kit.Color("ok", L.COVERED) end,
    alldrop = function() return Kit.Color("bad", L.ALL_DROP) end,
    nobody = function() return Kit.Color("bad", L.NOBODY) end,
}

local function Row(row, isCraft)
    local holders = {}
    for _, entry in ipairs(row.list) do holders[#holders + 1] = Holder(entry) end
    local status
    if row.status == "kept" then
        status = Kit.Color(isCraft and "short" or "ok", L.N_KEPT:format(row.kept))
    elseif isCraft then
        status = STATUS[row.status]()
    else
        status = Kit.Color("short", row.status == "alldrop" and L.ALL_DROP or L.NOBODY)
    end
    return { cells = { row.p, tostring(#row.list), status, #holders > 0 and table.concat(holders, ", ") or Kit.Color("muted", "—") } }
end

local function Refresh()
    local coverage = ns.Professions.Coverage(State.Get().chars)
    local rows = { { group = L.GROUP_CRAFTING } }
    for _, row in ipairs(coverage.craft) do rows[#rows + 1] = Row(row, true) end
    rows[#rows + 1] = { group = L.GROUP_GATHERING }
    for _, row in ipairs(coverage.gather) do rows[#rows + 1] = Row(row, false) end
    rows[#rows + 1] = { group = L.GROUP_SECONDARY }
    for _, secondary in ipairs(coverage.secondary) do
        local names = {}
        for _, char in ipairs(secondary.max) do names[#names + 1] = Kit.ClassName(char.cls, char.name) .. Kit.Color("muted", L.MAX_SUFFIX) end
        for _, char in ipairs(secondary.lev) do names[#names + 1] = Kit.ClassName(char.cls, char.name) .. Kit.Color("short", L.LEVELLING_SUFFIX) end
        rows[#rows + 1] = { cells = {
            secondary.name,
            tostring(#secondary.max + #secondary.lev),
            #secondary.max > 0 and Kit.Color("ok", L.N_MAX:format(#secondary.max)) or Kit.Color("short", L.NONE_AT_MAX),
            #names > 0 and table.concat(names, ", ") or Kit.Color("muted", "—"),
        } }
    end
    parts.table:SetRows(rows)
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    column:Add(parts.section.heading, Style.Line("heading"))
    column:Add(parts.section.rule, 1, 4)
    parts.section.rule:SetSize(inner, 1)
    column:Add(parts.note, W.Wrap(parts.note, inner), 6)
    column:Add(parts.table.frame, parts.table:Layout(inner), 12)
    return column.y + 8
end

ns.Window.AddPage("professions", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

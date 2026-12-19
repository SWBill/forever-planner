-- Game Plan -- UI/Pages/Roster.lua
-- The Roster: the account at a glance (the website's header strip), every character in levelling
-- order (click to open, drag to reorder), and the race and class spread.

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Legacy = ns.Legacy

local CRAFTS, TOTAL = #Master.CRAFT, Master.TOTAL
local CLASS_COUNT = #Master.CLASSES
local WARN_ICON = "|TInterface\\DialogFrame\\UI-Dialog-Icon-AlertNew:0|t"

local parts = {}

local function Plural(n, one, many) return (n == 1 and one or many):format(n) end

local function Stat()
    local frame = parts.frame
    return { label = W.Text(frame, "label"), value = W.Text(frame, "heading"), detail = W.Text(frame, "note") }
end

local function OpenCharacter(id)
    State.Get().sel = id
    Pages.Changed("selection")
    ns.Window.Open("character")
end

local function Move(from, to)
    local chars = State.Get().chars
    local char = table.remove(chars, from)
    table.insert(chars, math.max(1, math.min(to, #chars + 1)), char)
    Pages.Changed("order")
end

local function Build(frame)
    parts.frame = frame
    parts.stats = { Stat(), Stat(), Stat(), Stat() }
    parts.table = Kit.Table(frame, {
        { header = L.COL_NAME, wrap = true, min = 80 },
        { header = L.COL_CLASS },
        { header = L.COL_RACE, wrap = true, min = 70 },
        { header = L.COL_SPECS, wrap = true, min = 50 },
        { header = L.COL_LEVEL },
        { header = L.COL_PROF1, wrap = true, min = 70 },
        { header = L.COL_PROF2, wrap = true, min = 70 },
        { header = L.COL_SECONDARY },
        { header = L.COL_LEGACY },
    }, OpenCharacter, Move)
    parts.dragNote = W.Text(frame, "note")
    parts.dragNote:SetText(L.ROSTER_DRAG_NOTE)

    parts.empty = W.Section(frame, L.ROSTER_EMPTY_TITLE)
    parts.emptyText = W.Text(frame, "body")
    parts.emptyText:SetText(L.ROSTER_EMPTY_TEXT)
    parts.add = W.Button(frame, L.ADD_FIRST_CHARACTER, function()
        Pages.AddChar()
        ns.Window.Open("character", "details")
    end)

    parts.races = W.Section(frame, L.RACES)
    parts.racesCount = W.Text(frame, "note")
    parts.classes = W.Section(frame, L.CLASSES)
    parts.classesCount = W.Text(frame, "note")
    parts.raceLines = Kit.Pool(function() return W.Text(frame, "body") end)
    parts.classLines = Kit.Pool(function() return W.Text(frame, "body") end)
    parts.noFaction = W.Text(frame, "body")
end

-- One faction's line of races or classes: "icon Orc 2   icon Troll 1 ...", empty ones greyed.
local function CountLine(group, names, icon, count)
    local items = {}
    for _, name in ipairs(names) do
        local n = count(name)
        local text = icon(name) .. name .. " " .. n
        items[#items + 1] = n > 0 and text or Kit.Color("muted", text)
    end
    return (group and Kit.Color("gold", group .. ": ") or "") .. table.concat(items, "    ")
end

local function RefreshSummary(chars)
    local byFaction = { Horde = {}, Alliance = {} }
    local unknown = {}
    for _, char in ipairs(chars) do
        local faction = Pages.FactionOf(char)
        if byFaction[faction] then table.insert(byFaction[faction], char) else unknown[#unknown + 1] = char end
    end
    local groups = {}
    for _, faction in ipairs({ "Horde", "Alliance" }) do
        if #byFaction[faction] > 0 then groups[#groups + 1] = { faction, byFaction[faction] } end
    end
    if #groups == 0 then
        local faction = State.Get().account.faction
        groups[1] = { faction ~= "" and faction or "Horde", {} }
    end
    local labelled = #groups > 1

    for i, group in ipairs(groups) do
        local faction, members = group[1], group[2]
        local races = {}
        for _, race in ipairs(Master.RACES) do
            if race[2] == faction or race[2] == "Both" then races[#races + 1] = race[1] end
        end
        for _, char in ipairs(members) do
            local listed = char.race == ""
            for _, race in ipairs(races) do if race == char.race then listed = true end end
            if not listed then races[#races + 1] = char.race end
        end
        parts.raceLines:Get(i):SetText(CountLine(labelled and faction, races, Kit.RaceIcon, function(race)
            local n = 0
            for _, char in ipairs(members) do if char.race == race then n = n + 1 end end
            return n
        end))
        parts.raceLines:Get(i):Show()
        local classes = {}
        for _, class in ipairs(Master.CLASSES) do classes[#classes + 1] = class[1] end
        parts.classLines:Get(i):SetText(CountLine(labelled and faction, classes, function(c) return Kit.ClassIcon(c) end, function(cls)
            local n = 0
            for _, char in ipairs(members) do if char.cls == cls then n = n + 1 end end
            return n
        end))
        parts.classLines:Get(i):Show()
    end
    parts.raceLines:HideFrom(#groups + 1)
    parts.classLines:HideFrom(#groups + 1)
    parts.groups = #groups

    local covered = {}
    for _, char in ipairs(chars) do covered[char.cls] = true end
    local nClasses = 0
    for _ in pairs(covered) do nClasses = nClasses + 1 end
    parts.racesCount:SetText(Plural(#chars, L.N_CHARACTER, L.N_CHARACTERS))
    parts.classesCount:SetText(L.N_OF_CLASSES_COVERED:format(nClasses, CLASS_COUNT))

    if #unknown > 0 then
        local names = {}
        for _, char in ipairs(unknown) do names[#names + 1] = Pages.FullName(char) end
        parts.noFaction:SetText(Kit.Color("warn", L.NO_FACTION_YET:format(table.concat(names, ", "))))
        parts.noFaction:Show()
    else
        parts.noFaction:Hide()
    end
end

local function RefreshStats(chars, account)
    local classes, at60, goal60 = {}, 0, 0
    for _, char in ipairs(chars) do
        classes[char.cls] = true
        if char.level >= 60 then at60 = at60 + 1 end
        if char.levelGoal >= 60 then goal60 = goal60 + 1 end
    end
    local nClasses = 0
    for _ in pairs(classes) do nClasses = nClasses + 1 end
    local kept = 0
    for _, craft in ipairs(Master.CRAFT) do
        local held = false
        for _, char in ipairs(chars) do
            for _, prof in ipairs(Legacy.AllProfs(char)) do
                if prof.p == craft[1] and not prof.drop then held = true end
            end
        end
        if held then kept = kept + 1 end
    end
    local nextReward
    for _, reward in ipairs(Master.REWARDS) do
        if account.earned < reward[1] then nextReward = reward; break end
    end

    local s = parts.stats
    s[1].label:SetText(L.STAT_CHARACTERS)
    s[1].value:SetText(tostring(#chars))
    s[1].detail:SetText(L.STAT_AT_60:format(at60, goal60))
    s[2].label:SetText(L.STAT_CLASSES)
    s[2].value:SetText(nClasses .. Kit.Color("muted", " / " .. CLASS_COUNT))
    s[2].detail:SetText(nClasses < CLASS_COUNT and L.STAT_MISSING:format(CLASS_COUNT - nClasses) or L.STAT_EVERY_CLASS)
    s[3].label:SetText(L.STAT_CRAFTS)
    s[3].value:SetText(kept .. Kit.Color("muted", " / " .. CRAFTS))
    s[3].detail:SetText(kept < CRAFTS and Plural(CRAFTS - kept, L.STAT_CRAFT_NOT_KEPT, L.STAT_CRAFTS_NOT_KEPT) or L.STAT_ALL_CRAFTS)
    s[4].label:SetText(L.STAT_LEGACY)
    s[4].value:SetText(account.earned .. Kit.Color("muted", " / " .. TOTAL .. " · ") .. Kit.Color("plan", L.N_PLANNED:format(account.proj)))
    s[4].detail:SetText(nextReward and L.STAT_TO_NEXT:format(nextReward[1] - account.earned, nextReward[2]) or L.STAT_ALL_REWARDS)
end

local function SecondaryText(char)
    local out = {}
    for _, secondary in ipairs(Master.SECONDARY) do
        local value = char[secondary[1]]
        out[#out + 1] = Kit.Color(value == "Max" and "done" or value == "Levelling" and "short" or "muted", secondary[3])
    end
    return table.concat(out, " ")
end

local function RaceText(char)
    if char.race == "" then return Kit.Color("muted", "—") end
    local text = Kit.RaceIcon(char.race) .. char.race
    local race = Pages.RACE[char.race]
    local faction = Pages.FactionOf(char)
    if race and race.faction == "Both" and faction ~= "" then text = text .. Kit.Color("muted", " (" .. faction:sub(1, 1) .. ")") end
    if Pages.RaceProblem(char) ~= "" then text = text .. " " .. WARN_ICON end
    return text
end

local function Refresh()
    local state = State.Get()
    local chars, account = state.chars, Pages.Account()
    RefreshStats(chars, account)
    local rows = {}
    for _, char in ipairs(chars) do
        local specs = {}
        if char.spec1 ~= "" then specs[#specs + 1] = char.spec1 end
        if char.spec2 ~= "" then specs[#specs + 1] = char.spec2 end
        rows[#rows + 1] = { data = char.id, selected = char.id == state.sel, cells = {
            Kit.ClassName(char.cls, Pages.FullName(char)) .. (char.hc and Kit.Color("bad", " " .. L.HC) or ""),
            Kit.ClassIcon(char.cls) .. char.cls,
            RaceText(char),
            #specs > 0 and table.concat(specs, " / ") or Kit.Color("muted", "—"),
            Pages.Level(char) .. Kit.Color("muted", " → " .. (char.levelGoal > 0 and char.levelGoal or "—")),
            Pages.ProfText(char.profs[1]),
            Pages.ProfText(char.profs[2]),
            SecondaryText(char),
            Pages.PointsText(account, char),
        } }
    end
    parts.table:SetRows(rows)
    RefreshSummary(chars)
    parts.isEmpty = #chars == 0
end

local function Section(column, section, note, width)
    column:Add(section.heading, Style.Line("heading"), 16)
    if note then
        note:ClearAllPoints()
        note:SetPoint("BOTTOMRIGHT", section.rule, "TOPRIGHT", 0, 4)
        note:Show()
    end
    column:Add(section.rule, 1, 4)
    section.rule:SetSize(width, 1)
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    local empty = parts.isEmpty

    -- The stats strip: four across, or two when narrow. Each line is as tall as its tallest stat.
    local perLine = inner >= 560 and 4 or 2
    local statWidth = math.floor((inner - (perLine - 1) * 16) / perLine)
    local heights = {}
    for i, stat in ipairs(parts.stats) do
        heights[i] = { W.Wrap(stat.label, statWidth), W.Wrap(stat.value, statWidth), W.Wrap(stat.detail, statWidth) }
    end
    local y = column.y
    for first = 1, #parts.stats, perLine do
        local tallest = 0
        for i = first, math.min(first + perLine - 1, #parts.stats) do
            local stat, h, x = parts.stats[i], heights[i], 8 + (i - first) * (statWidth + 16)
            stat.label:ClearAllPoints()
            stat.label:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
            stat.value:ClearAllPoints()
            stat.value:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(y + h[1] + 2))
            stat.detail:ClearAllPoints()
            stat.detail:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(y + h[1] + h[2] + 4))
            tallest = math.max(tallest, h[1] + h[2] + h[3] + 4)
        end
        y = y + tallest + 12
    end
    column.y, column.first = y - 12, false

    parts.table.frame:SetShown(not empty)
    parts.dragNote:SetShown(not empty)
    for _, region in ipairs({ parts.empty.heading, parts.empty.rule, parts.emptyText, parts.add }) do region:SetShown(empty) end
    if empty then
        Section(column, parts.empty, nil, inner)
        column:Add(parts.emptyText, W.Wrap(parts.emptyText, inner), 8)
        W.FitButton(parts.add, 120)
        column:Add(parts.add, parts.add:GetHeight(), 12)
    else
        column:Add(parts.table.frame, parts.table:Layout(inner), 16)
        column:Add(parts.dragNote, W.Wrap(parts.dragNote, inner), 6)
    end

    Section(column, parts.races, parts.racesCount, inner)
    for i = 1, parts.groups do
        local line = parts.raceLines.items[i]
        column:Add(line, W.Wrap(line, inner), 6)
    end
    Section(column, parts.classes, parts.classesCount, inner)
    for i = 1, parts.groups do
        local line = parts.classLines.items[i]
        column:Add(line, W.Wrap(line, inner), 6)
    end
    if parts.noFaction:IsShown() then column:Add(parts.noFaction, W.Wrap(parts.noFaction, inner), 10) end
    return column.y + 8
end

ns.Window.AddPage("roster", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

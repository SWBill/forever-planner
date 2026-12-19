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
    parts.stats = {
        Kit.Stat(frame, "Interface\\Icons\\INV_BannerPVP_02", 1, .82, 0),
        Kit.Stat(frame, "Interface\\Icons\\INV_Sword_04", .53, .53, .93),
        Kit.Stat(frame, "Interface\\Icons\\Trade_BlackSmithing", .91, .59, .29),
        Kit.Stat(frame, ns.ICON, .37, .82, .41),
    }
    parts.charCard = Kit.Card(frame, L.TAB_ROSTER)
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

    parts.empty = Kit.Card(frame, L.ROSTER_EMPTY_TITLE)
    parts.emptyText = W.Text(frame, "body")
    parts.emptyText:SetText(L.ROSTER_EMPTY_TEXT)
    parts.add = W.Button(frame, L.ADD_FIRST_CHARACTER, function()
        Pages.AddChar()
        ns.Window.Open("character", "details")
    end)

    parts.races = Kit.Card(frame, L.RACES)
    parts.classes = Kit.Card(frame, L.CLASSES)
    parts.raceLines = Kit.Pool(function() return W.Text(frame, "body") end)
    parts.classLines = Kit.Pool(function() return W.Text(frame, "body") end)
    parts.noFaction = W.Text(frame, "body")
end

-- One faction's line of races or classes: "icon Orc 2   icon Troll 1 ...", empty ones greyed.
local function CountLine(group, names, icon, count)
    local items = {}
    for _, name in ipairs(names) do
        local n = count(name)
        local text = icon(name) .. name .. Kit.NBSP .. n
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
    parts.races:SetNote(Plural(#chars, L.N_CHARACTER, L.N_CHARACTERS))
    parts.classes:SetNote(L.N_OF_CLASSES_COVERED:format(nClasses, CLASS_COUNT))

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
    -- The first two icons follow whoever is logged in: their faction's banner, their class.
    local faction = UnitFactionGroup("player")
    s[1]:SetIcon(faction == "Alliance" and "Interface\\Icons\\INV_BannerPVP_02" or "Interface\\Icons\\INV_BannerPVP_01")
    local _, classToken = UnitClass("player")
    if classToken then s[2]:SetIcon("Interface\\Icons\\ClassIcon_" .. classToken:sub(1, 1) .. classToken:sub(2):lower()) end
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
            Pages.Level(char) .. Kit.Color("muted", " " .. Kit.ARROW .. " " .. (char.levelGoal > 0 and char.levelGoal or "—")),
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

-- One summary card (races or classes) in a column of its own; returns the column.
local function SummaryCard(frame, card, lines, left, top, width)
    local column = Layout.Column(frame, left, top)
    local inside = column:BeginCard(card, width, 0)
    for i = 1, parts.groups do
        local line = lines.items[i]
        column:Add(line, W.Wrap(line, inside), 6)
    end
    column:EndCard(card)
    return column
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    local empty = parts.isEmpty

    -- The stats: four cards across, or two when narrow; each line as tall as its tallest.
    local perLine = inner >= 600 and 4 or 2
    local statWidth = math.floor((inner - (perLine - 1) * 10) / perLine)
    local y = column.y
    for first = 1, #parts.stats, perLine do
        local tallest = 0
        for i = first, math.min(first + perLine - 1, #parts.stats) do
            tallest = math.max(tallest, parts.stats[i]:Measure(statWidth))
        end
        for i = first, math.min(first + perLine - 1, #parts.stats) do
            parts.stats[i]:Place(8 + (i - first) * (statWidth + 10), y, statWidth, tallest)
        end
        y = y + tallest + 10
    end
    column.y, column.first = y - 10, false

    parts.table.frame:SetShown(not empty)
    parts.dragNote:SetShown(not empty)
    parts.emptyText:SetShown(empty)
    parts.add:SetShown(empty)
    if empty then
        parts.charCard:Hide()
        local inside = column:BeginCard(parts.empty, inner)
        column:Add(parts.emptyText, W.Wrap(parts.emptyText, inside))
        W.FitButton(parts.add, 120)
        column:Add(parts.add, parts.add:GetHeight(), 12)
        column:EndCard(parts.empty)
    else
        parts.empty:Hide()
        local inside = column:BeginCard(parts.charCard, inner)
        column:Add(parts.table.frame, parts.table:Layout(inside))
        column:Add(parts.dragNote, W.Wrap(parts.dragNote, inside), 8)
        column:EndCard(parts.charCard)
    end

    -- Races and classes: side by side when there's room, the cards as tall as each other.
    local top = column.y + 12
    if inner >= 700 then
        local half = math.floor((inner - 12) / 2)
        local left = SummaryCard(frame, parts.races, parts.raceLines, 8, top, half)
        local right = SummaryCard(frame, parts.classes, parts.classLines, 8 + half + 12, top, half)
        local bottom = math.max(left.y, right.y)
        parts.races:Place(8, top, half, bottom - top)
        parts.classes:Place(8 + half + 12, top, half, bottom - top)
        column.y = bottom
    else
        local races = SummaryCard(frame, parts.races, parts.raceLines, 8, top, inner)
        column.y = SummaryCard(frame, parts.classes, parts.classLines, 8, races.y + 12, inner).y
    end
    if parts.noFaction:IsShown() then column:Add(parts.noFaction, W.Wrap(parts.noFaction, inner), 10) end
    return column.y + 8
end

ns.Window.AddPage("roster", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

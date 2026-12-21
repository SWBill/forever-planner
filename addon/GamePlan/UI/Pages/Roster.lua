-- Game Plan -- UI/Pages/Roster.lua
-- The Roster: the logged-in character and the account at a glance (each card opens its tab),
-- every character in levelling order (click to open, drag to reorder, five rows with a scroll
-- bar of their own), and the profession and class spread (ADDON_DESIGN.md 12, step 8d).

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Parts, Legacy = ns.Parts, ns.Legacy

local TOTAL, CLASS_COUNT = Master.TOTAL, #Master.CLASSES
local PROF_COUNT = #Master.CRAFT + #Master.GATHER
local ROWS = 5

local parts = {}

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

-- A summary card that opens a tab: a small box with a gold edge and a hint while pointed at.
local function TabCard(frame, hint, onClick)
    local card = { box = Parts.Box(frame, "box"), lines = {} }
    card.button = CreateFrame("Button", nil, frame)
    card.hint = W.Text(card.button, "small")
    card.button:SetFontString(card.hint)
    card.button:SetText(hint)
    card.hint:SetTextColor(1, .82, 0)
    card.hint:SetAlpha(0)
    card.glow = {}
    for i = 1, 4 do
        card.glow[i] = card.button:CreateTexture(nil, "OVERLAY")
        card.glow[i]:SetColorTexture(1, .82, 0, .9)
        card.glow[i]:Hide()
    end
    local g = card.glow
    g[1]:SetPoint("TOPLEFT"); g[1]:SetPoint("TOPRIGHT"); g[1]:SetHeight(1)
    g[2]:SetPoint("BOTTOMLEFT"); g[2]:SetPoint("BOTTOMRIGHT"); g[2]:SetHeight(1)
    g[3]:SetPoint("TOPLEFT"); g[3]:SetPoint("BOTTOMLEFT"); g[3]:SetWidth(1)
    g[4]:SetPoint("TOPRIGHT"); g[4]:SetPoint("BOTTOMRIGHT"); g[4]:SetWidth(1)
    card.button:SetScript("OnEnter", function()
        for _, t in ipairs(g) do t:Show() end
        card.hint:SetAlpha(1)
    end)
    card.button:SetScript("OnLeave", function()
        for _, t in ipairs(g) do t:Hide() end
        card.hint:SetAlpha(0)
    end)
    card.button:SetScript("OnClick", onClick)
    card.icon = frame:CreateTexture(nil, "ARTWORK")
    card.icon:SetTexCoord(.08, .92, .08, .92)
    card.label = W.Text(frame, "label")
    card.value = W.Text(frame, "heading")
    card.detail = W.Text(frame, "small")

    -- Places the card; returns the height its text needs at this width.
    function card:Measure(width)
        local size = Style.Line("heading") * 2
        local textWidth = width - size - 30
        return math.max(size, W.Wrap(self.label, textWidth) + W.Wrap(self.value, textWidth) + W.Wrap(self.detail, textWidth) + 6)
            + 24 + Style.Line("small")
    end
    function card:Place(x, y, width, height)
        local size = Style.Line("heading") * 2
        self.box:Place(x, y, width, height)
        self.icon:ClearAllPoints()
        self.icon:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -(y + 12))
        self.icon:SetSize(size, size)
        local tx = x + size + 20
        self.label:ClearAllPoints()
        self.label:SetPoint("TOPLEFT", frame, "TOPLEFT", tx, -(y + 10))
        self.value:ClearAllPoints()
        self.value:SetPoint("TOPLEFT", self.label, "BOTTOMLEFT", 0, -2)
        self.detail:ClearAllPoints()
        self.detail:SetPoint("TOPLEFT", self.value, "BOTTOMLEFT", 0, -3)
        self.button:ClearAllPoints()
        self.button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
        self.button:SetSize(width, height)
        self.hint:ClearAllPoints()
        self.hint:SetPoint("BOTTOMRIGHT", self.button, "BOTTOMRIGHT", -8, 6)
        for _, r in ipairs({ self.icon, self.label, self.value, self.detail, self.button }) do r:Show() end
    end
    function card:Hide()
        self.box:Hide()
        for _, r in ipairs({ self.icon, self.label, self.value, self.detail, self.button }) do r:Hide() end
    end
    return card
end

-- The logged-in character's card: class icon in a ring, name, level bar, Legacy, and a button to
-- their shopping list.
local function MeCard(frame)
    return { header = Parts.Header(frame), legacy = W.Text(frame, "body") }
end

local function Build(frame)
    parts.frame = frame
    parts.me = MeCard(frame)
    parts.chars = TabCard(frame, L.TAB_CHARACTER .. " " .. Kit.ARROW, function() ns.Window.Open("character") end)
    parts.profs = TabCard(frame, L.TAB_PROFESSIONS .. " " .. Kit.ARROW, function() ns.Window.Open("professions") end)
    parts.legacy = TabCard(frame, L.TAB_LEGACY .. " " .. Kit.ARROW, function() ns.Window.Open("legacy") end)
    parts.profs.icon:SetTexture("Interface\\Icons\\Trade_BlackSmithing")
    parts.legacy.icon:SetTexture(ns.ICON)

    parts.charCard = Kit.Card(frame, L.TAB_ROSTER)
    parts.table = Kit.Table(frame, {
        { header = L.COL_NAME, wrap = true, min = 80 },
        { header = L.COL_CLASS },
        { header = L.COL_LEVEL },
        { header = L.COL_PROF1, wrap = true, min = 70 },
        { header = L.COL_PROF2, wrap = true, min = 70 },
        { header = L.COL_SECONDARY },
        { header = L.COL_LEGACY },
    }, OpenCharacter, Move, { maxRows = ROWS })
    parts.dragNote = W.Text(frame, "note")

    parts.empty = Kit.Card(frame, L.ROSTER_EMPTY_TITLE)
    parts.emptyText = W.Text(frame, "body")
    parts.emptyText:SetText(L.ROSTER_EMPTY_TEXT)
    parts.add = W.Button(frame, L.ADD_FIRST_CHARACTER, function()
        Pages.AddChar()
        ns.Window.Open("character", "details")
    end)

    parts.profCard = Kit.Card(frame, L.PROFESSIONS)
    parts.classes = Kit.Card(frame, L.CLASSES)
    parts.profLines = { W.Text(frame, "body"), W.Text(frame, "body") }
    parts.classLines = Kit.Pool(function() return W.Text(frame, "body") end)
    parts.noFaction = W.Text(frame, "body")
end

-- A line of names with icons and counts: "icon Mining 2   icon Herbalism 0", empty ones greyed.
local function CountLine(group, names, icon, count)
    local items = {}
    for _, name in ipairs(names) do
        local n = count(name)
        local text = icon(name) .. name .. Kit.NBSP .. n
        items[#items + 1] = n > 0 and text or Kit.Color("muted", text)
    end
    return (group and Kit.Color("gold", group .. ": ") or "") .. table.concat(items, "    ")
end

-- How many characters have a profession now (kept or not, gathered or crafted).
local function HasNow(chars, name)
    local n = 0
    for _, char in ipairs(chars) do
        if (char.profs[1].p == name) or (char.profs[2].p == name) then n = n + 1 end
    end
    return n
end

local function RefreshSpread(chars)
    local crafts = {}
    for _, craft in ipairs(Master.CRAFT) do crafts[#crafts + 1] = craft[1] end
    local function ProfIcon(name) return Kit.Icon(Kit.PROF_ICON[name]) end
    local function Count(name) return HasNow(chars, name) end
    parts.profLines[1]:SetText(CountLine(L.CRAFTING, crafts, ProfIcon, Count))
    parts.profLines[2]:SetText(CountLine(L.GATHERING, Master.GATHER, ProfIcon, Count))
    local covered = 0
    for _, name in ipairs(crafts) do if HasNow(chars, name) > 0 then covered = covered + 1 end end
    parts.profCard:SetNote(L.N_OF_CRAFTS_COVERED:format(covered, #crafts))

    -- Classes, one line per faction when the account has both.
    local byFaction, unknown = { Horde = {}, Alliance = {} }, {}
    for _, char in ipairs(chars) do
        local faction = Pages.FactionOf(char)
        if byFaction[faction] then table.insert(byFaction[faction], char) else unknown[#unknown + 1] = char end
    end
    local groups = {}
    for _, faction in ipairs({ "Horde", "Alliance" }) do
        if #byFaction[faction] > 0 then groups[#groups + 1] = { faction, byFaction[faction] } end
    end
    if #groups == 0 then groups[1] = { "", {} } end
    local labelled = #groups > 1
    local classes = {}
    for _, class in ipairs(Master.CLASSES) do classes[#classes + 1] = class[1] end
    for i, group in ipairs(groups) do
        local members = group[2]
        local line = parts.classLines:Get(i)
        line:SetText(CountLine(labelled and group[1], classes, function(c) return Kit.ClassIcon(c) end, function(cls)
            local n = 0
            for _, char in ipairs(members) do if char.cls == cls then n = n + 1 end end
            return n
        end))
        line:Show()
    end
    parts.classLines:HideFrom(#groups + 1)
    parts.groups = #groups
    local seen, nClasses = {}, 0
    for _, char in ipairs(chars) do
        if not seen[char.cls] then seen[char.cls] = true; nClasses = nClasses + 1 end
    end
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

local function RefreshMe(account)
    local char = Pages.Me() or Pages.Selected() or State.Get().chars[1]
    parts.meChar = char
    if not char then return end
    local goal = math.max(char.levelGoal, char.level)
    local line = (char.race ~= "" and (char.race .. " ") or "") .. char.cls
    local spec = Pages.CharHeader(char, line, { L.LEVEL_GOAL_CHIP:format(Pages.Level(char), goal > 0 and goal or 60) },
        { text = L.SHOPPING_N:format(Pages.ToGet(char)), onClick = function()
            State.Get().sel = char.id
            Pages.Changed("selection")
            ns.Window.Open("gear", "shopping")
        end })
    spec.bar = { math.max(goal, 1), char.level, 0, "" }
    parts.me.header:Set(spec)
    local mine = Legacy.Contributions(account, char)
    parts.me.legacy:SetText(Kit.Color("gold", L.STAT_LEGACY .. ": ") .. #mine.done
        .. (#mine.plan > 0 and Kit.Color("plan", " " .. L.N_PLANNED_PLUS:format(#mine.plan)) or "")
        .. (char.noLegacy and Kit.Color("muted", " · " .. L.IGNORED) or ""))
end

local function RefreshStats(chars, account)
    local me = parts.meChar
    local s = parts.chars
    local faction = UnitFactionGroup("player")
    s.icon:SetTexture(faction == "Alliance" and "Interface\\Icons\\INV_BannerPVP_02" or "Interface\\Icons\\INV_BannerPVP_01")
    s.label:SetText(L.STAT_CHARACTERS)
    s.value:SetText(tostring(#chars))
    local milestones = {}
    for _, lv in ipairs(Master.LV) do
        local n = 0
        for _, char in ipairs(chars) do if char.level >= lv[1] then n = n + 1 end end
        milestones[#milestones + 1] = L.AT_LEVEL_N:format(lv[1], n)
    end
    s.detail:SetText(table.concat(milestones, "\n"))

    -- Professions: how many of the nine anyone has, how many are at max, and this character's.
    local had, maxed = 0, 0
    local names = {}
    for _, craft in ipairs(Master.CRAFT) do names[#names + 1] = craft[1] end
    for _, name in ipairs(Master.GATHER) do names[#names + 1] = name end
    for _, name in ipairs(names) do
        local any, top = false, false
        for _, char in ipairs(chars) do
            for _, prof in ipairs({ char.profs[1], char.profs[2] }) do
                if prof.p == name then
                    any = true
                    if prof.skill >= 300 then top = true end
                end
            end
        end
        if any then had = had + 1 end
        if top then maxed = maxed + 1 end
    end
    local p = parts.profs
    p.label:SetText(L.PROFESSIONS)
    p.value:SetText(had .. Kit.Color("muted", " / " .. PROF_COUNT))
    local detail = L.N_AT_MAX_ACCOUNT:format(maxed)
    if me then
        local mine, mineMax = 0, 0
        for _, prof in ipairs({ me.profs[1], me.profs[2] }) do
            if prof.p ~= "" then
                mine = mine + 1
                if prof.skill >= 300 then mineMax = mineMax + 1 end
            end
        end
        detail = detail .. "\n\n" .. L.THIS_CHAR_OF:format(mineMax, mine)
    end
    p.detail:SetText(detail)

    local nextReward
    for _, reward in ipairs(Master.REWARDS) do
        if account.earned < reward[1] then nextReward = reward; break end
    end
    local g = parts.legacy
    g.label:SetText(L.STAT_LEGACY)
    g.value:SetText(account.earned .. Kit.Color("muted", " / " .. TOTAL))
    detail = Kit.Color("plan", L.N_PLANNED_PLUS:format(account.proj - account.earned))
        .. Kit.Color("muted", " · " .. (nextReward and L.N_TO_NEXT:format(nextReward[1] - account.earned) or L.STAT_ALL_REWARDS))
    if me and not me.noLegacy then
        detail = detail .. "\n\n" .. L.THIS_CHAR_EARNED:format(#Legacy.Contributions(account, me).done)
    end
    g.detail:SetText(detail)
end

local function SecondaryText(char)
    local out = {}
    for _, secondary in ipairs(Master.SECONDARY) do
        local value = char[secondary[1]]
        out[#out + 1] = Kit.Color(value == "Max" and "done" or value == "Levelling" and "short" or "muted", secondary[3])
    end
    return table.concat(out, " ")
end

local function Refresh()
    local state = State.Get()
    local chars, account = state.chars, Pages.Account()
    RefreshMe(account)
    RefreshStats(chars, account)
    local rows = {}
    for _, char in ipairs(chars) do
        rows[#rows + 1] = { data = char.id, selected = char.id == state.sel, cells = {
            Kit.ClassName(char.cls, Pages.FullName(char)),
            Kit.ClassIcon(char.cls) .. char.cls,
            Pages.Level(char) .. Kit.Color("muted", " " .. Kit.ARROW .. " " .. (char.levelGoal > 0 and char.levelGoal or "—")),
            Pages.ProfText(char.profs[1]),
            Pages.ProfText(char.profs[2]),
            SecondaryText(char),
            Pages.PointsText(account, char),
        } }
    end
    parts.table:SetRows(rows)
    RefreshSpread(chars)
    parts.isEmpty = #chars == 0
end

-- The top row: This character twice as wide, then the three tab cards; This character takes a
-- row of its own when the window is narrow.
local function LayoutTop(frame, inner, top)
    local cards = { parts.chars, parts.profs, parts.legacy }
    local wide = inner >= 760
    local gap = 10
    local unit = wide and math.floor((inner - 4 * gap) / 5) or math.floor((inner - 2 * gap) / 3)
    local meWidth = wide and (inner - 3 * unit - 3 * gap) or inner
    local tallest = 0
    for _, card in ipairs(cards) do tallest = math.max(tallest, card:Measure(unit)) end

    local me, y = parts.me, top
    if parts.meChar then
        local h = me.header:Layout(8, top, meWidth)
        me.legacy:ClearAllPoints()
        me.legacy:SetPoint("TOPLEFT", frame, "TOPLEFT", 8 + Style.Line("title") * 2 + 26, -(top + h - 2))
        me.legacy:Show()
        h = h + Style.Line("body") + 6
        if wide then
            tallest = math.max(tallest, h)
            me.header:Frame(8, top, meWidth, tallest)
        else
            me.header:Frame(8, top, meWidth, h)
            y = top + h + gap
        end
    else
        me.header:Hide()
        me.legacy:Hide()
    end
    local x = wide and parts.meChar and (8 + meWidth + gap) or 8
    if wide and not parts.meChar then unit = math.floor((inner - 2 * gap) / 3) end
    for _, card in ipairs(cards) do
        card:Place(x, y, unit, tallest)
        x = x + unit + gap
    end
    return y + tallest
end

local function SpreadCard(frame, card, lines, count, left, top, width)
    local column = Layout.Column(frame, left, top)
    local inside = column:BeginCard(card, width, 0)
    for i = 1, count do
        local line = lines[i] or lines.items[i]
        column:Add(line, W.Wrap(line, inside), 6)
    end
    column:EndCard(card)
    return column
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    column.y, column.first = LayoutTop(frame, inner, 8), false
    local empty = parts.isEmpty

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
        local more = parts.table:Hidden()
        parts.dragNote:SetText(L.ROSTER_DRAG_NOTE .. (more > 0 and ("  " .. Kit.Color("gold", L.SCROLL_FOR_MORE:format(more))) or ""))
        column:Add(parts.dragNote, W.Wrap(parts.dragNote, inside), 8)
        column:EndCard(parts.charCard)
    end

    -- Professions and classes: side by side when there's room, as tall as each other.
    local top = column.y + 12
    if inner >= 700 then
        local half = math.floor((inner - 12) / 2)
        local left = SpreadCard(frame, parts.profCard, parts.profLines, 2, 8, top, half)
        local right = SpreadCard(frame, parts.classes, parts.classLines, parts.groups, 8 + half + 12, top, half)
        local bottom = math.max(left.y, right.y)
        parts.profCard:Place(8, top, half, bottom - top)
        parts.classes:Place(8 + half + 12, top, half, bottom - top)
        column.y = bottom
    else
        local profs = SpreadCard(frame, parts.profCard, parts.profLines, 2, 8, top, inner)
        column.y = SpreadCard(frame, parts.classes, parts.classLines, parts.groups, 8, profs.y + 12, inner).y
    end
    if parts.noFaction:IsShown() then column:Add(parts.noFaction, W.Wrap(parts.noFaction, inner), 10) end
    return column.y + 8
end

ns.Window.AddPage("roster", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

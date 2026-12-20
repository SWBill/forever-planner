-- Game Plan -- UI/Pages/Advisor.lua
-- The Legacy Advisor: the quickest ways to earn more Legacy points, easiest first, as on the
-- website. Ratings can be changed for the account or, with a character picked, for them alone.

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Advisor = ns.Advisor

local CATEGORIES = { { "all", L.ADV_ALL }, { "cls", L.CLASSES }, { "prof", L.PROFESSIONS }, { "pvp", L.PVP },
    { "dng", L.DUNGEONS }, { "raid", L.RAIDS }, { "adv", L.ADVENTURE } }
local CAT_NAME = {}
for _, cat in ipairs(Master.CATS) do CAT_NAME[cat.key] = cat.name end

local view = { who = "any", cat = "all", msg = "" }
local parts = {}

local function WhoChar()
    return view.who ~= "any" and State.CharById(view.who) or nil
end

-- Sets or clears a rating: picking the default clears it, as on the website.
local function Rate(s, key)
    local char = WhoChar()
    local state = State.Get()
    local store
    if char then
        char.effort = char.effort or {}
        store = char.effort
    else
        state.account.effort = state.account.effort or {}
        store = state.account.effort
    end
    store[s.id] = key ~= s.levelDefault and key or nil
    view.msg = ""
    Pages.Changed("advisor")
end

local function NewRow(frame)
    local row = {}
    row.effort = W.Dropdown(frame,
        function()
            local list = {}
            for _, tag in ipairs(Master.EFFORT_TAGS) do
                local name = tag[2] .. (tag[1] == (row.s and row.s.levelDefault) and L.DEFAULT_SUFFIX or "")
                list[#list + 1] = { value = tag[1], text = Kit.Color(Kit.EFFORT_COLORS[tag[1]], name) }
            end
            return list
        end,
        function() return row.s and row.s.cur or "" end,
        function(key) if row.s then Rate(row.s, key) end end)
    row.name = W.Text(frame, "body")
    row.why = W.Text(frame, "small")
    row.status = W.Text(frame, "body")
    row.add = W.Button(frame, L.ADD_TO_PLAN, function()
        if not row.s then return end
        local said = Advisor.Apply(State.Get(), row.s)
        view.msg = said and (said .. ".") or ""
        Pages.Changed("advisor")
    end)
    row.mark = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    row.mark:SetTexture("Interface\\Buttons\\WHITE8X8")
    row.mark:SetGradient("HORIZONTAL", CreateColor(.43, .71, 1, .16), CreateColor(.43, .71, 1, .02))
    row.stripe = frame:CreateTexture(nil, "BACKGROUND", nil, -6)
    row.stripe:SetColorTexture(1, 1, 1, .035)
    function row:Hide()
        for _, region in ipairs({ self.effort, self.name, self.why, self.status, self.add, self.mark, self.stripe }) do region:Hide() end
    end
    function row:Show() end
    return row
end

local function Build(frame)
    parts.section = Kit.Card(frame, L.SUB_ADVISOR)
    parts.intro = W.Text(frame, "note")
    parts.intro:SetText(L.ADVISOR_INTRO)
    parts.whoLabel = W.Text(frame, "label")
    parts.whoLabel:SetText(L.WHO)
    parts.who = W.Dropdown(frame,
        function()
            local list = { { value = "any", text = L.ANY_CHARACTER } }
            for _, char in ipairs(State.Get().chars) do
                if not char.noLegacy then list[#list + 1] = { value = char.id, text = Pages.FullName(char) .. " · " .. char.cls } end
            end
            return list
        end,
        function() return view.who end,
        function(value) view.who, view.msg = value, ""; Pages.Changed("advisor") end)
    parts.whatLabel = W.Text(frame, "label")
    parts.whatLabel:SetText(L.WHAT)
    parts.cats = {}
    for i, cat in ipairs(CATEGORIES) do
        parts.cats[i] = W.Button(frame, cat[2], function() view.cat, view.msg = cat[1], ""; Pages.Changed("advisor") end)
        parts.cats[i].key = cat[1]
    end
    parts.tally = {}
    for i = 1, #Master.EFFORT_TAGS + 1 do
        local tag = Master.EFFORT_TAGS[i]
        local box = { card = Kit.Card(frame), accent = frame:CreateTexture(nil, "BORDER", nil, 3),
            label = W.Text(frame, "label"), value = W.Text(frame, "heading"), sub = W.Text(frame, "small") }
        local hex = tag and Kit.EFFORT_COLORS[tag[1]] or "ffd100"
        box.accent:SetColorTexture(tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255, .9)
        parts.tally[i] = box
    end
    parts.msg = W.Text(frame, "body")
    parts.planned = Kit.Card(frame, L.IN_YOUR_PLAN)
    parts.open = Kit.Card(frame, L.NOT_IN_PLAN)
    parts.next = W.Text(frame, "body")
    parts.empty = W.Text(frame, "note")
    parts.plannedRows = Kit.Pool(function() return NewRow(frame) end)
    parts.openRows = Kit.Pool(function() return NewRow(frame) end)
end

local function FillRow(row, s, marked)
    row.s, row.marked = s, marked
    row.effort:Update()
    row.name:SetText(s.name .. Kit.Color("muted", " · " .. (CAT_NAME[s.cat] or "")))
    local who = s.c and Pages.Name(s.c) or Kit.Color("muted", L.NEW_CHARACTER_WHO)
    local raised = s.raisedBy and (" " .. Kit.Color("plan", L.RAISED:format(Advisor.Tag(s.cur)[2], s.raisedBy.name))) or ""
    row.why:SetText(who .. " — " .. s.why .. "." .. raised)
    if s.status == "plan" then
        row.status:SetText(Kit.Color("plan", s.credit and L.PLANNED_ON_NAME:format(s.credit.name) or L.PLANNED))
    end
end

local function Refresh()
    local state = State.Get()
    local whoChar = WhoChar()
    if view.who ~= "any" and (not whoChar or whoChar.noLegacy) then view.who = "any" end
    local account = Pages.Account()
    local counts = Advisor.Counts(state, account, view.who)
    if view.cat ~= "all" and not counts[view.cat] then view.cat = "all" end
    for _, button in ipairs(parts.cats) do
        button.offered = button.key == "all" or counts[button.key] ~= nil
        W.SelectSubTab(button, button.key == view.cat)
    end
    parts.who:Update()

    local v = Advisor.View(state, account, view.who, view.cat)
    parts.view = v
    for i, tag in ipairs(Master.EFFORT_TAGS) do
        local t, box = v.tally[tag[1]], parts.tally[i]
        box.label:SetText(tag[2])
        box.value:SetText(Kit.Color(t.n > 0 and "ffffff" or "muted", tostring(t.n)))
        box.sub:SetText(Kit.Color("muted", t.p > 0 and L.N_PLANNED:format(t.p) or L.NONE_PLANNED))
    end
    local total = parts.tally[#parts.tally]
    total.label:SetText(L.TOTAL)
    total.value:SetText(tostring(#v.open + #v.planned))
    total.sub:SetText(Kit.Color("muted", L.TALLY_TOTAL:format(#v.planned, #v.open)))
    parts.msg:SetText(view.msg ~= "" and Kit.Color("done", view.msg) or "")

    for i, s in ipairs(v.planned) do FillRow(parts.plannedRows:Get(i), s, false) end
    parts.plannedRows:HideFrom(#v.planned + 1)
    for i, s in ipairs(v.open) do FillRow(parts.openRows:Get(i), s, i <= v.gap) end
    parts.openRows:HideFrom(#v.open + 1)
    parts.planned:SetNote(#v.planned == 1 and L.ONE_CHALLENGE or L.N_CHALLENGES:format(#v.planned))
    parts.open:SetNote(#v.open == 1 and L.ONE_CHALLENGE or L.N_CHALLENGES:format(#v.open))
    if v.next and #v.open > 0 then
        local reach = math.min(v.gap, #v.open)
        parts.next:SetText(L.NEXT_REWARD:format(v.gap, v.gap == 1 and L.POINT or L.POINTS, v.next[2], v.next[1],
            reach == 1 and L.HIGHLIGHT_ONE or L.HIGHLIGHT_N:format(reach), #v.open < v.gap and L.CLOSER or L.THERE))
    else
        parts.next:SetText("")
    end
    parts.empty:SetText(#v.list > 0 and L.ALL_PLANNED or L.NOTHING_LEFT)
end

-- The width the effort buttons need: their longest label, "Moderate (default)" or so.
local function EffortWidth(pool, count)
    local widest = 0
    for i = 1, count do
        local text = pool.items[i].effort:GetFontString()
        widest = math.max(widest, math.ceil(text:GetStringWidth()))
    end
    return math.max(100, widest + 28)
end

local function LayoutRows(column, pool, count, width)
    local effortWidth = EffortWidth(pool, count)
    for i = 1, count do
        local row = pool.items[i]
        local planned = row.s.status == "plan"
        local rightWidth
        if planned then
            row.add:Hide()
            row.status:SetWidth(0)
            rightWidth = math.ceil(row.status:GetStringWidth())
        else
            row.status:Hide()
            W.FitButton(row.add, 90)
            rightWidth = row.add:GetWidth()
        end
        local textLeft, textWidth = effortWidth + 10, width - effortWidth - 10 - rightWidth - 12
        local top = column.y + (i > 1 and 6 or 8)
        column.y, column.first = top, false
        row.effort:ClearAllPoints()
        row.effort:SetPoint("TOPLEFT", column.parent, "TOPLEFT", column.left, -top)
        row.effort:SetSize(effortWidth, Style.Line("button") + 8)
        row.effort:Show()
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", column.parent, "TOPLEFT", column.left + textLeft, -top)
        local h = W.Wrap(row.name, textWidth)
        row.why:ClearAllPoints()
        row.why:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
        h = h + 2 + W.Wrap(row.why, textWidth)
        row.name:Show(); row.why:Show()
        local right = planned and row.status or row.add
        right:ClearAllPoints()
        right:SetPoint("TOPRIGHT", column.parent, "TOPLEFT", column.left + width, -top)
        right:Show()
        h = math.max(h, Style.Line("button") + 8)
        row.mark:ClearAllPoints()
        row.mark:SetPoint("TOPLEFT", column.parent, "TOPLEFT", column.left - 4, -(top - 3))
        row.mark:SetSize(width + 8, h + 6)
        row.mark:SetShown(row.marked)
        row.stripe:ClearAllPoints()
        row.stripe:SetPoint("TOPLEFT", column.parent, "TOPLEFT", column.left - 4, -(top - 3))
        row.stripe:SetSize(width + 8, h + 6)
        row.stripe:SetShown(i % 2 == 0 and not row.marked)
        column.y = top + h
    end
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local v = parts.view
    local column = Layout.Column(frame, 8, 8)
    local inside = column:BeginCard(parts.section, inner)
    column:Add(parts.intro, W.Wrap(parts.intro, inside))

    column:Add(parts.whoLabel, Style.Line("label"), 12)
    column:Add(parts.who, Style.Line("button") + 8, 2)
    parts.who:SetWidth(math.min(300, inside))
    column:Add(parts.whatLabel, Style.Line("label"), 10)
    local x, y = 0, column.y + 2
    for _, button in ipairs(parts.cats) do
        if button.offered then
            W.FitButton(button, 60)
            if x > 0 and x + button:GetWidth() > inside then x, y = 0, y + button:GetHeight() + 4 end
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", frame, "TOPLEFT", column.left + x, -y)
            button:Show()
            x = x + button:GetWidth() + 4
        else
            button:Hide()
        end
    end
    column.y = y + Style.Line("button") + 8

    -- The tally: a small card per effort tag and one for the total, in a row.
    local boxWidth = math.floor((inside - (#parts.tally - 1) * 8) / #parts.tally)
    local top, tallest = column.y + 14, 0
    for _, box in ipairs(parts.tally) do
        tallest = math.max(tallest, W.Wrap(box.label, boxWidth - 16) + W.Wrap(box.value, boxWidth - 16) + W.Wrap(box.sub, boxWidth - 16) + 4)
    end
    tallest = tallest + 18
    for i, box in ipairs(parts.tally) do
        local bx = column.left + (i - 1) * (boxWidth + 8)
        box.card:Place(bx, top, boxWidth, tallest)
        box.accent:ClearAllPoints()
        box.accent:SetPoint("TOPLEFT", frame, "TOPLEFT", bx + 1, -(top + 1))
        box.accent:SetSize(boxWidth - 2, 2)
        box.label:ClearAllPoints()
        box.label:SetPoint("TOPLEFT", frame, "TOPLEFT", bx + 8, -(top + 9))
        box.value:ClearAllPoints()
        box.value:SetPoint("TOPLEFT", box.label, "BOTTOMLEFT", 0, -2)
        box.sub:ClearAllPoints()
        box.sub:SetPoint("TOPLEFT", box.value, "BOTTOMLEFT", 0, -2)
    end
    column.y = top + tallest
    if parts.msg:GetText() ~= "" then column:Add(parts.msg, W.Wrap(parts.msg, inside), 10) else parts.msg:Hide() end
    column:EndCard(parts.section)

    if #v.planned > 0 then
        inside = column:BeginCard(parts.planned, inner)
        LayoutRows(column, parts.plannedRows, #v.planned, inside)
        column:EndCard(parts.planned)
    else
        parts.planned:Hide()
    end
    inside = column:BeginCard(parts.open, inner)
    if parts.next:GetText() ~= "" then column:Add(parts.next, W.Wrap(parts.next, inside)) else parts.next:Hide() end
    if #v.open > 0 then
        parts.empty:Hide()
        LayoutRows(column, parts.openRows, #v.open, inside)
    else
        column:Add(parts.empty, W.Wrap(parts.empty, inside), 6)
    end
    column:EndCard(parts.open)
    return column.y + 8
end

ns.Window.AddPage("legacy/advisor", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

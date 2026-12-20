-- Game Plan -- UI/Pages/Legacy.lua
-- Legacy Points overview: the account's points and plan, the reward track, every category, and
-- who is credited with each challenge, as on the website. The game's own points sit beside ours.

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Legacy = ns.Legacy

local TOTAL, SPEND_CAP = Master.TOTAL, Master.SPEND_CAP
local parts = {}

local function Build(frame)
    parts.section = Kit.Card(frame, L.ACCOUNT_LEGACY_POINTS)
    parts.earned = W.Text(frame, "heading")
    parts.planned = W.Text(frame, "heading")
    parts.game = W.Text(frame, "body")
    parts.track = Kit.Track(frame)
    parts.legend = W.Text(frame, "small")
    parts.byCategory = W.Text(frame, "label")
    parts.byCategory:SetText(L.BY_CATEGORY)
    parts.cats = {}
    for i in ipairs(Master.CATS) do
        parts.cats[i] = { text = W.Text(frame, "body"), track = Kit.Track(frame) }
    end
    parts.hardcore = W.Text(frame, "note")
    parts.rewards = Kit.Card(frame, L.REWARD_TRACK)
    parts.rewardTable = Kit.Table(frame, {
        { header = L.COL_POINTS }, { header = L.COL_REWARD, wrap = true, min = 120 }, { header = L.COL_STATUS, wrap = true, min = 80 },
    })
    parts.rewardNote = W.Text(frame, "note")
    parts.rewardNote:SetText(L.REWARD_NOTE)

    parts.classes = Kit.Card(frame, L.CLASSES)
    parts.classes:SetNote(L.CLASSES_NOTE)
    local classColumns = { { header = "" } }
    for _, tier in ipairs(Master.LV) do classColumns[#classColumns + 1] = { header = tier[2] .. " · " .. tier[1], wrap = true, min = 60 } end
    parts.classTable = Kit.Table(frame, classColumns)

    parts.trades = Kit.Card(frame, L.TRADESKILLS)
    parts.trades:SetNote(L.TRADESKILLS_NOTE)
    local tradeColumns = { { header = "" } }
    for _, tier in ipairs(Master.SK) do tradeColumns[#tradeColumns + 1] = { header = tier[2] .. " · " .. tier[1], wrap = true, min = 60 } end
    parts.tradeTable = Kit.Table(frame, tradeColumns)

    parts.lists = {}
    for _, key in ipairs({ "pvp", "dng", "raid", "adv" }) do
        local name
        for _, cat in ipairs(Master.CATS) do if cat.key == key then name = cat.name end end
        parts.lists[#parts.lists + 1] = { key = key, section = Kit.Card(frame, name),
            table = Kit.Table(frame, { { header = L.COL_CHALLENGE, wrap = true, min = 120 }, { header = L.COL_WHO, wrap = true, min = 100 } }) }
    end
end

-- A grid cell: who is credited, coloured by status; a dash for nobody.
local function Cell(result)
    if result.status == "done" and not result.credit then return Kit.Color("done", L.DONE_IN_GAME) end
    if not result.credit then return Kit.Color("muted", "—") end
    return Kit.Color(result.status, result.credit.name)
end

local function Refresh()
    local state, account = State.Get(), Pages.Account()
    local summary = Legacy.Summary(account, state.chars)
    parts.earned:SetText(account.earned .. Kit.Color("muted", L.OF_N_EARNED:format(TOTAL)))
    parts.planned:SetText(Kit.Color("plan", tostring(account.proj)) .. Kit.Color("muted", L.OF_N_WITH_PLAN:format(TOTAL)))
    local points = ns.db.legacy.points
    if points then
        parts.game:SetText(points == account.earned and Kit.Color("muted", L.GAME_POINTS_SAME:format(points))
            or Kit.Color("warn", L.GAME_POINTS_DIFFER:format(points)))
    else
        parts.game:SetText("")
    end
    local marks = { { SPEND_CAP, L.CAP_MARK:format(SPEND_CAP), true } }
    for _, reward in ipairs(Master.REWARDS) do marks[#marks + 1] = { reward[1], tostring(reward[1]) } end
    parts.track:Set(TOTAL, account.earned, account.proj, marks)
    parts.legend:SetText(Kit.Color("done", L.EARNED) .. "   " .. Kit.Color("plan", L.PLANNED) .. "   "
        .. Kit.Color("muted", L.NOT_COVERED) .. "   " .. L.CAN_SPEND:format(summary.spend, SPEND_CAP))

    for i, cat in ipairs(summary.cats) do
        local row = parts.cats[i]
        row.text:SetText(cat.name .. "  " .. Kit.Color("muted", cat.earned .. (cat.planned > 0 and Kit.Color("plan", " +" .. cat.planned) or "") .. " / " .. cat.total))
        row.track:Set(cat.total, cat.earned, cat.earned + cat.planned, {})
    end
    if summary.hc then
        parts.hardcore:SetText(L.HARDCORE_POOL:format(summary.hc.earned, summary.hc.proj))
        parts.hardcore:Show()
    else
        parts.hardcore:SetText("")
    end

    local rewardRows = {}
    for i, reward in ipairs(Master.REWARDS) do
        local r = summary.rewards[i]
        local status = r.state == "got" and Kit.Color("got", L.UNLOCKED)
            or r.state == "plan" and Kit.Color("plan", L.ON_PLAN_TO_GO:format(r.n))
            or Kit.Color("short", L.SHORT_OF_PLAN:format(r.n))
        rewardRows[i] = { cells = { tostring(reward[1]), reward[2] .. Kit.Color("muted", " · " .. reward[3]), status } }
    end
    parts.rewardTable:SetRows(rewardRows)

    local classRows = {}
    for _, class in ipairs(Master.CLASSES) do
        local cells = { Kit.ClassIcon(class[1]) .. class[1] }
        for _, tier in ipairs(Master.LV) do cells[#cells + 1] = Cell(account.res["cls:" .. class[1] .. ":" .. tier[1]]) end
        classRows[#classRows + 1] = { cells = cells }
    end
    parts.classTable:SetRows(classRows)

    local tradeRows = {}
    for _, craft in ipairs(Master.CRAFT) do
        local cells = { craft[1] }
        for _, tier in ipairs(Master.SK) do cells[#cells + 1] = Cell(account.res["prof:" .. craft[1] .. ":" .. tier[1]]) end
        tradeRows[#tradeRows + 1] = { cells = cells }
    end
    parts.tradeTable:SetRows(tradeRows)

    for _, list in ipairs(parts.lists) do
        local rows, n = {}, 0
        for _, challenge in ipairs(Master.ALL) do
            if challenge.cat == list.key then
                n = n + 1
                local result = account.res[challenge.id]
                local who
                if result.status == "done" and not result.credit then who = Kit.Color("done", L.DONE_IN_GAME)
                elseif result.credit then
                    who = Kit.Color(result.status, (result.status == "done" and L.EARNED_BY or L.PLANNED_ON):format(result.credit.name))
                else
                    who = Kit.Color("muted", challenge.desc)
                end
                rows[#rows + 1] = { cells = { Kit.Color(result.status == "none" and "ffffff" or result.status, challenge.name), who } }
            end
        end
        list.table:SetRows(rows)
        list.section:SetNote(L.N_POINTS:format(n))
    end
end

-- One challenge list in a card, in a column of its own; returns where it ended.
local function ListCard(frame, list, left, top, width)
    local column = Layout.Column(frame, left, top)
    local inside = column:BeginCard(list.section, width, 0)
    column:Add(list.table.frame, list.table:Layout(inside))
    column:EndCard(list.section)
    return column.y
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    local inside = column:BeginCard(parts.section, inner)
    local half = math.floor((inside - 24) / 2)
    column:Add(parts.earned, W.Wrap(parts.earned, half))
    parts.planned:ClearAllPoints()
    parts.planned:SetPoint("TOPLEFT", parts.earned, "TOPLEFT", half + 24, 0)
    W.Wrap(parts.planned, half)
    if parts.game:GetText() ~= "" then column:Add(parts.game, W.Wrap(parts.game, inside), 4) else parts.game:Hide() end
    local trackHeight = parts.track:Layout(inside)
    column:Skip(12 + parts.track.above)
    column:Add(parts.track.frame, trackHeight - parts.track.above, 0)
    column:Add(parts.legend, W.Wrap(parts.legend, inside), 4)

    column:Add(parts.byCategory, Style.Line("label"), 14)
    local catWidth = math.floor((inside - 24) / 2)
    local startY = column.y
    for i, row in ipairs(parts.cats) do
        local slot, line = (i - 1) % 2, math.floor((i - 1) / 2)
        local x, y = column.left + slot * (catWidth + 24), startY + 6 + line * (Style.Line("body") + 22)
        row.text:ClearAllPoints()
        row.text:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
        W.Wrap(row.text, catWidth)
        row.track.frame:ClearAllPoints()
        row.track.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(y + Style.Line("body") + 3))
        row.track:Layout(catWidth)
    end
    column.y = startY + 6 + math.ceil(#parts.cats / 2) * (Style.Line("body") + 22) - 8
    if parts.hardcore:GetText() ~= "" then column:Add(parts.hardcore, W.Wrap(parts.hardcore, inside), 10) else parts.hardcore:Hide() end
    column:EndCard(parts.section)

    inside = column:BeginCard(parts.rewards, inner)
    column:Add(parts.rewardTable.frame, parts.rewardTable:Layout(inside))
    column:Add(parts.rewardNote, W.Wrap(parts.rewardNote, inside), 8)
    column:EndCard(parts.rewards)

    inside = column:BeginCard(parts.classes, inner)
    column:Add(parts.classTable.frame, parts.classTable:Layout(inside))
    column:EndCard(parts.classes)
    inside = column:BeginCard(parts.trades, inner)
    column:Add(parts.tradeTable.frame, parts.tradeTable:Layout(inside))
    column:EndCard(parts.trades)

    -- PvP, Dungeons, Raids and Adventure: two to a row when there's room.
    local y = column.y + 12
    if inner >= 760 then
        local w = math.floor((inner - 12) / 2)
        for i = 1, #parts.lists, 2 do
            local a, b = parts.lists[i], parts.lists[i + 1]
            local bottomA = ListCard(frame, a, 8, y, w)
            local bottomB = b and ListCard(frame, b, 8 + w + 12, y, w) or bottomA
            local bottom = math.max(bottomA, bottomB)
            a.section:Place(8, y, w, bottom - y)
            if b then b.section:Place(8 + w + 12, y, w, bottom - y) end
            y = bottom + 12
        end
    else
        for _, list in ipairs(parts.lists) do y = ListCard(frame, list, 8, y, inner) + 12 end
    end
    return y - 4
end

ns.Window.AddPage("legacy/overview", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

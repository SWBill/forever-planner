-- Game Plan -- UI/Pages/Legacy.lua
-- Legacy Points (ADDON_DESIGN.md 12, step 8d): the account's points, plan and reward track on
-- top; below, the raised list of categories and the picked category's card, with Progress (who
-- is credited with each challenge) and the Advisor as tabs. The game's own points sit beside ours.

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Legacy, Parts = ns.Legacy, ns.Parts

local TOTAL, SPEND_CAP = Master.TOTAL, Master.SPEND_CAP
local DONE_ICON = "|TInterface\\RAIDFRAME\\ReadyCheck-Ready:0|t"
local PLAN_ICON = "|TInterface\\RAIDFRAME\\ReadyCheck-Waiting:0|t"
local CAT_ICON = { all = ns.ICON, cls = "Interface\\Icons\\INV_Helmet_08", prof = "Interface\\Icons\\Trade_BlackSmithing",
    pvp = "Interface\\Icons\\INV_BannerPVP_01", dng = "Interface\\Icons\\INV_Misc_Key_10",
    raid = "Interface\\Icons\\INV_Misc_Head_Dragon_01", adv = "Interface\\Icons\\INV_Misc_Map_01" }
local CAT_NOTE = { all = L.CAT_NOTE_ALL, cls = L.CLASSES_NOTE, prof = L.TRADESKILLS_NOTE, pvp = L.CAT_NOTE_PVP,
    dng = L.CAT_NOTE_DNG, raid = L.CAT_NOTE_RAID, adv = L.CAT_NOTE_ADV }
local REWARD_ICON = { Toy = "Interface\\Icons\\INV_Musket_04", Pet = "Interface\\Icons\\INV_Box_PetCarrier_01",
    Tabard = "Interface\\Icons\\INV_Shirt_GuildTabard_01", ["Epic mount"] = "Interface\\Icons\\Ability_Hunter_Pet_Bear" }
local SUBS = { { key = "progress" }, { key = "advisor" } }

local parts = {}

-- The summary card ---------------------------------------------------------------------------------------

local function RewardTile(frame)
    local tile = CreateFrame("Button", nil, frame)
    tile.icon = tile:CreateTexture(nil, "ARTWORK")
    tile.icon:SetPoint("TOPLEFT", 1, -1)
    tile.icon:SetPoint("BOTTOMRIGHT", -1, 1)
    tile.icon:SetTexCoord(.08, .92, .08, .92)
    tile.edge = tile:CreateTexture(nil, "BACKGROUND")
    tile.edge:SetAllPoints()
    tile:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:AddLine(self.reward[2], 1, 1, 1)
        GameTooltip:AddLine(self.reward[3] .. " · " .. L.N_POINTS:format(self.reward[1]), 1, .82, 0)
        GameTooltip:AddLine(self.status, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    tile:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return tile
end

local function BuildSummary(frame)
    local s = { box = Parts.Box(frame, "box"), stats = {} }
    s.box:SetAccent(1, .82, 0)
    for i = 1, 3 do s.stats[i] = { label = W.Text(frame, "label"), value = W.Text(frame, "heading") } end
    s.stats[1].label:SetText(L.EARNED)
    s.stats[2].label:SetText(L.WITH_PLAN)
    s.stats[3].label:SetText(L.EACH_CAN_SPEND)
    s.game = W.Text(frame, "small")
    s.game:SetJustifyH("RIGHT")
    s.track = Kit.Track(frame)
    s.rewards = {}
    for i, reward in ipairs(Master.REWARDS) do
        s.rewards[i] = RewardTile(frame)
        s.rewards[i].reward = reward
        s.rewards[i].icon:SetTexture(REWARD_ICON[reward[3]] or ns.ICON)
    end
    s.legend = W.Text(frame, "small")
    s.note = W.Text(frame, "note")
    s.note:SetText(L.REWARD_NOTE)
    return s
end

local function RefreshSummary(account, summary)
    local s = parts.summary
    s.stats[1].value:SetText(account.earned .. Kit.Color("muted", " / " .. TOTAL))
    s.stats[2].value:SetText(Kit.Color("plan", tostring(account.proj)) .. Kit.Color("muted", " / " .. TOTAL))
    s.stats[3].value:SetText(summary.spend .. Kit.Color("muted", " / " .. SPEND_CAP))
    local points = ns.db.legacy.points
    if points then
        s.game:SetText(points == account.earned and Kit.Color("muted", L.GAME_POINTS_SAME:format(points))
            or Kit.Color("warn", L.GAME_POINTS_DIFFER:format(points)))
    else
        s.game:SetText("")
    end
    s.track:Set(TOTAL, account.earned, account.proj, { { SPEND_CAP, L.CAP_MARK:format(SPEND_CAP) } })
    for i, tile in ipairs(s.rewards) do
        local r = summary.rewards[i]
        tile.status = r.state == "got" and Kit.Color("got", L.UNLOCKED)
            or r.state == "plan" and Kit.Color("plan", L.ON_PLAN_TO_GO:format(r.n))
            or Kit.Color("short", L.SHORT_OF_PLAN:format(r.n))
        if r.state == "got" then tile.edge:SetColorTexture(1, .82, 0, 1)
        elseif r.state == "plan" then tile.edge:SetColorTexture(.43, .71, 1, 1)
        else tile.edge:SetColorTexture(.3, .25, .15, 1) end
        tile.icon:SetDesaturated(r.state == "short")
        tile.icon:SetAlpha(r.state == "short" and .6 or 1)
    end
    s.legend:SetText(Kit.Color("done", L.EARNED) .. "   " .. Kit.Color("plan", L.PLANNED) .. "   " .. Kit.Color("muted", L.NOT_COVERED))
end

local function LayoutSummary(frame, x, y, width)
    local s = parts.summary
    local inner = width - 24
    local statWidth = math.floor((inner - 140) / 3)
    for i, stat in ipairs(s.stats) do
        local sx = x + 12 + (i - 1) * statWidth
        stat.label:ClearAllPoints()
        stat.label:SetPoint("TOPLEFT", frame, "TOPLEFT", sx, -(y + 10))
        stat.label:Show()
        stat.value:ClearAllPoints()
        stat.value:SetPoint("TOPLEFT", stat.label, "BOTTOMLEFT", 0, -2)
        stat.value:Show()
    end
    s.game:ClearAllPoints()
    s.game:SetPoint("TOPRIGHT", frame, "TOPLEFT", x + width - 12, -(y + 12))
    s.game:SetWidth(160)
    s.game:Show()
    local cy = y + 10 + Style.Line("label") + 2 + Style.Line("heading") + 10
    -- Reward tiles above the bar at their point values.
    local size = Style.Line("body") + 8
    cy = cy + size + 4
    local barHeight = s.track:Layout(inner)
    s.track.frame:ClearAllPoints()
    s.track.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 12, -cy)
    s.track.frame:Show()
    for _, tile in ipairs(s.rewards) do
        local at = math.floor(inner * tile.reward[1] / TOTAL)
        tile:ClearAllPoints()
        tile:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 12 + at - math.floor(size / 2), -(cy - size - 4))
        tile:SetSize(size, size)
        tile:Show()
    end
    cy = cy + barHeight + 6
    s.legend:ClearAllPoints()
    s.legend:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 12, -cy)
    s.legend:Show()
    cy = cy + W.Wrap(s.legend, inner) + 4
    s.note:ClearAllPoints()
    s.note:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 12, -cy)
    s.note:Show()
    cy = cy + W.Wrap(s.note, inner) + 10
    s.box:Place(x, y, width, cy - y)
    return cy - y
end

-- Progress cards -------------------------------------------------------------------------------------------

local function Credit(result)
    if result.status == "done" and not result.credit then return Kit.Color("done", L.DONE_IN_GAME) end
    if not result.credit then return Kit.Color("muted", "—") end
    return Kit.ClassName(result.credit.cls, result.credit.name)
end

local function Icon(status)
    return status == "done" and DONE_ICON or status == "plan" and PLAN_ICON or Kit.Color("muted", "—")
end

local function Counts(results)
    local done, plan = 0, 0
    for _, r in ipairs(results) do
        if r.status == "done" then done = done + 1 elseif r.status == "plan" then plan = plan + 1 end
    end
    return done .. (plan > 0 and Kit.Color("plan", " +" .. plan) or "") .. Kit.Color("muted", " / " .. #results)
end

-- The cards for one category: { icon, coords, title, color, count, body }.
local function CardsFor(key, account)
    local cards = {}
    local function Tiers(id, tiers, title, icon, coords, color)
        local lines, results = {}, {}
        for _, tier in ipairs(tiers) do
            local result = account.res[id .. ":" .. tier[1]]
            results[#results + 1] = result
            lines[#lines + 1] = Icon(result.status) .. " " .. tier[2] .. Kit.Color("muted", " " .. tier[1]) .. "   " .. Credit(result)
        end
        cards[#cards + 1] = { icon = icon, coords = coords, title = title, color = color, count = Counts(results), body = table.concat(lines, "\n") }
    end
    if key == "cls" then
        for _, class in ipairs(Master.CLASSES) do
            local icon, coords = Pages.ClassTexture(class[1])
            Tiers("cls:" .. class[1], Master.LV, class[1], icon, coords, { Kit.ClassRGB(class[1]) })
        end
    elseif key == "prof" then
        for _, craft in ipairs(Master.CRAFT) do Tiers("prof:" .. craft[1], Master.SK, craft[1], Kit.PROF_ICON[craft[1]]) end
    else
        for _, challenge in ipairs(Master.ALL) do
            if challenge.cat == key then
                local result = account.res[challenge.id]
                cards[#cards + 1] = { icon = CAT_ICON[key], title = challenge.name,
                    body = Kit.Color("muted", challenge.desc) .. "\n" .. Icon(result.status) .. " " .. Credit(result) }
            end
        end
    end
    return cards
end

local function NewCard(frame)
    local card = { box = Parts.Box(frame, "box"), icon = frame:CreateTexture(nil, "ARTWORK"), title = W.Text(frame, "body"),
        count = W.Text(frame, "small"), body = W.Text(frame, "small") }
    card.count:SetJustifyH("RIGHT")
    card.body:SetSpacing(3)
    function card:Hide()
        self.box:Hide()
        for _, r in ipairs({ self.icon, self.title, self.count, self.body }) do r:Hide() end
    end
    return card
end

local function PlaceCard(frame, card, x, y, width)
    local spec, size = card.spec, Style.Line("body") + 6
    card.icon:ClearAllPoints()
    card.icon:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -(y + 8))
    card.icon:SetSize(size, size)
    card.icon:Show()
    card.count:SetWidth(0)
    local countWidth = (spec.count and math.ceil(card.count:GetStringWidth()) + 8) or 0
    card.count:ClearAllPoints()
    card.count:SetPoint("TOPRIGHT", frame, "TOPLEFT", x + width - 10, -(y + 11))
    card.count:SetShown(spec.count ~= nil)
    card.title:ClearAllPoints()
    card.title:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 16 + size, -(y + 10))
    local titleHeight = W.Wrap(card.title, width - 36 - size - countWidth)
    card.title:Show()
    local cy = y + 8 + math.max(size, titleHeight + 2) + 6
    card.body:ClearAllPoints()
    card.body:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -cy)
    card.body:Show()
    cy = cy + W.Wrap(card.body, width - 20) + 10
    card.box:Place(x, y, width, cy - y)
    return cy - y
end

-- The page ---------------------------------------------------------------------------------------------------

local function Build(frame)
    parts.frame = frame
    parts.summary = BuildSummary(frame)
    parts.list = Parts.SideList(frame, function(key)
        ns.db.ui.sub.legacyCat = key
        Pages.Changed("tab")
    end)
    parts.divider = Parts.Divider(frame)
    parts.header = Parts.Header(frame)
    parts.tabs = Parts.CardTabs(frame, function(key) Pages.SetSub("legacy", key) end)
    parts.ignoredNote = W.Text(frame, "note")

    local progress = CreateFrame("Frame", nil, frame)
    progress:SetAllPoints(frame)
    parts.progress = progress
    parts.heads = Kit.Pool(function() return Parts.SectionHead(progress) end)
    parts.cards = Kit.Pool(function() return NewCard(progress) end)

    local advisor = CreateFrame("Frame", nil, frame)
    advisor:SetAllPoints(frame)
    parts.advisor = advisor
    ns.AdvisorTab.Build(advisor)
end

local function Refresh()
    local state, account = State.Get(), Pages.Account()
    local summary = Legacy.Summary(account, state.chars)
    RefreshSummary(account, summary)

    local cat = ns.db.ui.sub.legacyCat or "all"
    local entries = { { key = "all", title = Kit.Icon(CAT_ICON.all) .. L.ALL_CATEGORIES, all = true, color = "ffd100", edge = "ffd100",
        value = account.earned .. Kit.Color("plan", " +" .. (account.proj - account.earned)) .. Kit.Color("muted", " / " .. TOTAL),
        bar = { TOTAL, account.earned, account.proj } } }
    local current = { key = "all", name = L.ALL_CATEGORIES, total = TOTAL, earned = account.earned, planned = account.proj - account.earned }
    for _, c in ipairs(summary.cats) do
        entries[#entries + 1] = { key = c.key, title = Kit.Icon(CAT_ICON[c.key]) .. c.name,
            value = c.earned .. (c.planned > 0 and Kit.Color("plan", " +" .. c.planned) or "") .. Kit.Color("muted", " / " .. c.total),
            bar = { c.total, c.earned, c.earned + c.planned } }
        if c.key == cat then current = c end
    end
    if current.key ~= cat then cat = "all" end
    parts.cat = cat
    parts.list:Set(L.CATEGORIES, nil, entries, cat)

    parts.header:Set({ icon = CAT_ICON[cat], name = current.name, line = Kit.Color("muted", CAT_NOTE[cat]),
        bar = { current.total, current.earned, current.earned + current.planned,
            L.EARNED_PLANNED_OF:format(current.earned, current.planned, current.total) } })
    parts.sub = Pages.Sub("legacy", SUBS)
    local advCat = cat
    parts.tabs:Set({ { key = "progress", label = L.TAB_PROGRESS },
        { key = "advisor", label = L.TAB_ADVISOR, count = ns.AdvisorTab.Count(state, account, advCat) } }, parts.sub.key)
    parts.progress:SetShown(parts.sub.key == "progress")
    parts.advisor:SetShown(parts.sub.key == "advisor")

    if parts.sub.key == "advisor" then
        ns.AdvisorTab.Refresh(advCat)
        return
    end
    -- Progress: one category's cards, or every category's under its heading.
    local groups, nHead, nCard = {}, 0, 0
    local keys = {}
    if cat == "all" then for _, c in ipairs(Master.CATS) do keys[#keys + 1] = c.key end else keys[1] = cat end
    for _, key in ipairs(keys) do
        local group = { first = nCard + 1 }
        if cat == "all" then
            nHead = nHead + 1
            group.head = parts.heads:Get(nHead)
            for _, c in ipairs(summary.cats) do
                if c.key == key then group.head:Set(c.name, c.earned, L.N_PLANNED_OF:format(c.planned, c.total)) end
            end
        end
        for _, spec in ipairs(CardsFor(key, account)) do
            nCard = nCard + 1
            local card = parts.cards:Get(nCard)
            card.spec = spec
            card.icon:SetTexture(spec.icon)
            if spec.coords then card.icon:SetTexCoord(unpack(spec.coords)) else card.icon:SetTexCoord(.08, .92, .08, .92) end
            card.title:SetText(spec.title)
            if spec.color then card.title:SetTextColor(unpack(spec.color)) else card.title:SetTextColor(1, 1, 1) end
            card.count:SetText(spec.count or "")
            card.body:SetText(spec.body)
        end
        group.last = nCard
        groups[#groups + 1] = group
    end
    parts.heads:HideFrom(nHead + 1)
    parts.cards:HideFrom(nCard + 1)
    parts.groups = groups
end

local function LayoutProgress(x, y, width)
    local frame = parts.progress
    local columns = width >= 600 and 3 or width >= 380 and 2 or 1
    local gap = 8
    local cardWidth = math.floor((width - (columns - 1) * gap) / columns)
    local cy = y
    for i, group in ipairs(parts.groups) do
        if group.head then
            if i > 1 then cy = cy + 12 end
            cy = cy + group.head:Layout(x, cy, width) + 8
        end
        local col, rowTop, rowBottom = 0, cy, cy
        for c = group.first, group.last do
            if col == columns then col, rowTop = 0, rowBottom + gap end
            local h = PlaceCard(frame, parts.cards.items[c], x + col * (cardWidth + gap), rowTop, cardWidth)
            rowBottom = math.max(rowBottom, rowTop + h)
            col = col + 1
        end
        cy = rowBottom
    end
    return cy - y
end

local function LayoutPage(frame, width)
    local top = 8 + LayoutSummary(frame, 8, 8, width - 16) + 14
    local left, right, listBottom, dividerX = Parts.SideLayout(parts.list, width, top)
    local y = top + parts.header:Layout(left, top, right)
    y = y + parts.tabs:Layout(left, y, right) + 12
    if parts.sub.key == "advisor" then
        local column = Layout.Column(parts.advisor, left + 12, y)
        ns.AdvisorTab.Layout(column, right - 24)
        y = column.y
    else
        y = y + LayoutProgress(left + 12, y, right - 24)
    end
    local bottom = math.max(y + 12, listBottom)
    parts.header:Frame(left, top, right, y + 12 - top)
    parts.divider:Place(dividerX, top, bottom - top)
    return bottom + 8
end

-- Window.Open("legacy", sub) picks a tab: "progress" or "advisor".
local function Open(sub)
    if sub then ns.db.ui.sub.legacy = sub end
end

ns.Window.AddPage("legacy", { Build = Build, Refresh = Refresh, Layout = LayoutPage, Open = Open })

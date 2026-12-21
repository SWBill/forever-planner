-- Game Plan -- UI/Pages/Professions.lua
-- Profession coverage (ADDON_DESIGN.md 12, step 8d, option A): a heading per group, a card per
-- profession with its status, and a row per character who has it: skill now against the goal.

local _, ns = ...
local L, Master, Style, W, Kit, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.State
local Parts, Legacy = ns.Parts, ns.Legacy

local parts = {}
local SECONDARY_ICON = { firstAid = "First Aid", fishing = "Fishing", cooking = "Cooking" }

local function Build(frame)
    parts.heads = { Parts.SectionHead(frame), Parts.SectionHead(frame), Parts.SectionHead(frame) }
    parts.cards = Kit.Pool(function()
        local card = { box = Parts.Box(frame, "box"), icon = frame:CreateTexture(nil, "ARTWORK"), name = W.Text(frame, "body"),
            status = W.Text(frame, "small"), foot = W.Text(frame, "small") }
        card.icon:SetTexCoord(.08, .92, .08, .92)
        card.status:SetJustifyH("RIGHT")
        card.rows = Kit.Pool(function()
            local row = { name = W.Text(frame, "small"), value = W.Text(frame, "small"), bar = Kit.Track(frame) }
            row.value:SetJustifyH("RIGHT")
            row.bar:SetFill(1, .82, 0)
            row.bar:SetTicks({ 150, 225 })
            function row:Hide() self.name:Hide(); self.value:Hide(); self.bar.frame:Hide() end
            return row
        end)
        function card:Hide()
            self.box:Hide()
            for _, r in ipairs({ self.icon, self.name, self.status, self.foot }) do r:Hide() end
            self.rows:HideFrom(1)
        end
        return card
    end)
    parts.legend = W.Text(frame, "note")
    parts.legend:SetText(Kit.Color("gold", L.LEGEND_SKILL) .. "   " .. Kit.Color("plan", L.LEGEND_GOAL) .. "   " .. Kit.Color("short", L.LEGEND_DROP))
end

-- One card: { icon, name, status, rows = { { name, skill, goal } } or a single text row, foot }.
local function FillCard(i, spec)
    local card = parts.cards:Get(i)
    card.spec = spec
    card.icon:SetTexture(spec.icon)
    card.name:SetText(spec.name)
    card.status:SetText(spec.status)
    card.foot:SetText(spec.foot or "")
    for r, row in ipairs(spec.rows) do
        local line = card.rows:Get(r)
        line.name:SetText(row.name)
        line.value:SetText(row.value or "")
        if row.skill then line.bar:Set(300, row.skill, 0, nil, row.goal) end
        line.hasBar = row.skill ~= nil
    end
    card.rows:HideFrom(#spec.rows + 1)
    return card
end

local function Holder(entry)
    local prof, char = entry.x, entry.c
    local name = Kit.ClassName(char.cls, char.name)
    if prof.drop then name = name .. Kit.Color("short", " " .. L.TAG_DROP) end
    if prof.after then name = name .. Kit.Color("short", " " .. L.TAG_FROM_60) end
    return { name = name, skill = prof.skill, goal = prof.goal, value = prof.skill .. Kit.Color("muted", " / " .. prof.goal) }
end

local function Status(row, isCraft)
    if row.status == "kept" or row.status == "covered" then return Kit.Color("ok", L.N_KEPT:format(row.kept)) end
    if row.status == "alldrop" then return Kit.Color(isCraft and "bad" or "short", L.ALL_DROP) end
    return Kit.Color(isCraft and "bad" or "short", L.NOBODY)
end

local function Refresh()
    local state = State.Get()
    local coverage = ns.Professions.Coverage(state.chars)
    local account = ns.Pages.Account()
    local groups, n = {}, 0
    local function Group(key, title, note, specs)
        local covered = 0
        for _, spec in ipairs(specs) do if spec.covered then covered = covered + 1 end end
        groups[#groups + 1] = { title = title, note = note, count = covered, first = n + 1 }
        for _, spec in ipairs(specs) do n = n + 1; FillCard(n, spec) end
        groups[#groups].last = n
    end
    local function ProfSpecs(rows, isCraft)
        local specs = {}
        for _, row in ipairs(rows) do
            local spec = { icon = Kit.PROF_ICON[row.p], name = row.p, status = Status(row, isCraft), rows = {}, covered = row.kept > 0 }
            for _, entry in ipairs(row.list) do spec.rows[#spec.rows + 1] = Holder(entry) end
            if #row.list == 0 then spec.rows[1] = { name = Kit.Color(isCraft and "bad" or "short", L.NOBODY_HAS_IT) } end
            if isCraft then
                local earned, planned = 0, 0
                for _, tier in ipairs(Master.SK) do
                    local status = account.res["prof:" .. row.p .. ":" .. tier[1]].status
                    if status == "done" then earned = earned + 1 elseif status == "plan" then planned = planned + 1 end
                end
                spec.foot = Kit.Color("muted", L.PROF_LEGACY:format(earned, planned, #Master.SK))
            end
            specs[#specs + 1] = spec
        end
        return specs
    end
    Group("craft", L.GROUP_CRAFTING, L.CRAFT_POINTS_NOTE, ProfSpecs(coverage.craft, true))
    Group("gather", L.GROUP_GATHERING, nil, ProfSpecs(coverage.gather, false))
    local secondary = {}
    for _, row in ipairs(coverage.secondary) do
        local spec = { icon = Kit.PROF_ICON[SECONDARY_ICON[row.key]], name = row.name, rows = {}, covered = #row.max > 0 }
        spec.status = #row.max > 0 and Kit.Color("ok", L.N_MAX:format(#row.max))
            or Kit.Color("short", (#row.lev > 0) and L.NONE_AT_MAX or L.NOBODY)
        for _, char in ipairs(row.max) do spec.rows[#spec.rows + 1] = { name = Kit.ClassName(char.cls, char.name), value = Kit.Color("ok", L.MAX) } end
        for _, char in ipairs(row.lev) do spec.rows[#spec.rows + 1] = { name = Kit.ClassName(char.cls, char.name), value = Kit.Color("short", L.LEVELLING) } end
        if #spec.rows == 0 then spec.rows[1] = { name = Kit.Color("short", L.NOBODY_HAS_IT) } end
        secondary[#secondary + 1] = spec
    end
    Group("secondary", L.GROUP_SECONDARY, nil, secondary)
    parts.cards:HideFrom(n + 1)
    parts.groups = groups
    for i, group in ipairs(groups) do parts.heads[i]:Set(group.title, group.count, group.note) end
end

local function PlaceCard(card, x, y, width)
    local spec, inner = card.spec, width - 20
    local size = Style.Line("body") + 6
    card.icon:ClearAllPoints()
    card.icon:SetPoint("TOPLEFT", card.box.parent, "TOPLEFT", x + 10, -(y + 8))
    card.icon:SetSize(size, size)
    card.icon:Show()
    card.status:SetWidth(0)
    local statusWidth = math.ceil(card.status:GetStringWidth())
    card.status:ClearAllPoints()
    card.status:SetPoint("TOPRIGHT", card.box.parent, "TOPLEFT", x + width - 10, -(y + 11))
    card.status:Show()
    card.name:ClearAllPoints()
    card.name:SetPoint("TOPLEFT", card.box.parent, "TOPLEFT", x + 16 + size, -(y + 10))
    card.name:SetWidth(inner - size - statusWidth - 12)
    card.name:SetWordWrap(false)
    card.name:Show()
    local cy = y + 8 + size + 6
    local line = Style.Line("small")
    for r, row in ipairs(spec.rows) do
        local entry = card.rows.items[r]
        entry.name:ClearAllPoints()
        entry.name:SetPoint("TOPLEFT", card.box.parent, "TOPLEFT", x + 10, -cy)
        entry.name:SetWidth(math.floor(inner * .42))
        entry.name:SetWordWrap(false)
        entry.name:Show()
        entry.value:ClearAllPoints()
        entry.value:SetPoint("TOPRIGHT", card.box.parent, "TOPLEFT", x + width - 10, -cy)
        entry.value:Show()
        if entry.hasBar then
            entry.value:SetWidth(0)
            local valueWidth = math.max(50, math.ceil(entry.value:GetStringWidth()))
            local barX = x + 10 + math.floor(inner * .42) + 6
            local barWidth = math.max(20, x + width - 10 - valueWidth - 8 - barX)
            entry.bar.frame:ClearAllPoints()
            entry.bar.frame:SetPoint("TOPLEFT", card.box.parent, "TOPLEFT", barX, -(cy + math.floor((line - 6) / 2)))
            entry.bar:Layout(barWidth, 6)
            entry.bar.frame:Show()
        else
            entry.bar.frame:Hide()
        end
        cy = cy + line + 4
    end
    if (spec.foot or "") ~= "" then
        card.foot:ClearAllPoints()
        card.foot:SetPoint("TOPLEFT", card.box.parent, "TOPLEFT", x + 10, -(cy + 2))
        card.foot:Show()
        cy = cy + 2 + W.Wrap(card.foot, inner)
    else
        card.foot:Hide()
    end
    local height = cy + 8 - y
    card.box:Place(x, y, width, height)
    return height
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local columns = inner >= 760 and 3 or inner >= 480 and 2 or 1
    local gap = 10
    local cardWidth = math.floor((inner - (columns - 1) * gap) / columns)
    local y = 8
    for i, group in ipairs(parts.groups) do
        if i > 1 then y = y + 16 end
        y = y + parts.heads[i]:Layout(8, y, inner) + 8
        -- Cards in rows, each row as tall as its tallest card.
        local col, rowTop, rowBottom = 0, y, y
        for c = group.first, group.last do
            local card = parts.cards.items[c]
            if col == columns then col, rowTop = 0, rowBottom + gap end
            local h = PlaceCard(card, 8 + col * (cardWidth + gap), rowTop, cardWidth)
            rowBottom = math.max(rowBottom, rowTop + h)
            col = col + 1
        end
        y = rowBottom
    end
    parts.legend:ClearAllPoints()
    parts.legend:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -(y + 12))
    parts.legend:Show()
    return y + 12 + W.Wrap(parts.legend, inner) + 8
end

ns.Window.AddPage("professions", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

-- Game Plan -- UI/Pages/GearShop.lua
-- The shopping list as icon cards (ADDON_DESIGN.md 12, step 8d): a heading per section with its
-- totals, a card per stop with a count, a tile per piece. Dungeons are split by wing here, after
-- the parity-tested Gear.ShoppingList, so the list's logic stays the website's.

local _, ns = ...
local L, Master, Style, W, Kit, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.State
local Parts, Gear, Text, Util = ns.Parts, ns.Gear, ns.GearText, ns.Util

local Shop = {}
ns.GearShop = Shop

local TRIBUTE_ZONE = 2557          -- Dire Maul

-- The wing a piece drops in: its boss's, else the item's own (shipped from AtlasLoot, which also
-- places trash drops). Returns the wing (nil for "any wing") and whether the instance has wings.
local BOSS_WING
local function WingOf(zone, piece)
    local src = piece.src
    if not BOSS_WING then
        BOSS_WING = {}
        for _, inst in ipairs(ns.Locations.INSTANCES) do
            local map = {}
            for _, boss in ipairs(inst.bosses) do
                if boss.wing then map[boss.npc and ("n:" .. boss.npc) or ("b:" .. (boss.name or ""))] = boss.wing end
            end
            if next(map) then BOSS_WING[inst.zone] = map end
        end
    end
    local map = BOSS_WING[zone]
    if not map then return nil, false end
    local items = ns.Locations.ITEM_WINGS[zone]
    return map[ns.LocationLogic.BossKey(src)] or (piece.idType == "item" and items and items[piece.id]), true
end

-- Dire Maul North's tribute chest: its items get a row of their own.
function Shop.IsTribute(zone, piece)
    return zone == TRIBUTE_ZONE and piece.idType == "item" and ns.Locations.TRIBUTE[piece.id] == true
end

-- The faction a shipped quartermaster sells for.
local VENDOR_FACTION
local function VendorFaction(npc)
    if not VENDOR_FACTION then
        VENDOR_FACTION = {}
        for _, v in ipairs(ns.Locations.VENDORS) do
            if v.faction then VENDOR_FACTION[v.npc] = v.faction end
        end
    end
    return VENDOR_FACTION[npc]
end

local function Count(entries)
    local n = 0
    for _, e in ipairs(entries) do if not e.p.have then n = n + 1 end end
    return n
end

-- A boss's name for a row; trash drops have none.
local function BossName(src, names)
    if (src.npc and src.npc ~= 0) or (src.boss and src.boss ~= "") then return Text.Boss(src, names) end
    return L.BOSS_TRASH
end

-- Who can make a crafted piece: class-coloured names with their skill.
local function Crafters(state, group)
    local src = group.entries[1].p.src
    local status = Gear.CraftStatus(state, src.spell, src.skill)
    local list = {}
    for _, char in ipairs(status.who) do
        local prof = Gear.ProfOf(char, src.skill)
        list[#list + 1] = Kit.ClassName(char.cls, char.name) .. Kit.Color("muted", " " .. prof.skill .. " / " .. prof.goal)
    end
    for _, low in ipairs(status.low) do
        list[#list + 1] = Kit.ClassName(low.c.cls, low.c.name) .. Kit.Color("warn", " " .. low.x.skill .. " / " .. low.x.goal)
    end
    return #list > 0 and table.concat(list, ", ") or Kit.Color("warn", L.CRAFT_NONE)
end

-- A tile's detail line: the price, the standing, or the skill a recipe needs.
local function Detail(piece, names, state)
    local src = piece.src
    if src.t == "craft" then
        local need = tonumber((state.account.recipeSkill or {})[tostring(src.spell)])
        return need and need > 0 and L.SKILL_N:format(need) or ""
    end
    if src.t == "rep" then return src.standing or "" end
    if src.cost then return Text.Money(src.cost, names) end
    return ""
end

-- The sections: { key, name, count, note, cards = { title, sub, count, best, rows = { label,
-- entries }, foot } }. held = { [piece] = true }: pieces ticked since the page was opened, kept
-- in place (shown ticked) until it's left.
function Shop.Sections(chars, names, held)
    local state = State.Get()
    local was = {}
    for piece in pairs(held) do was[piece], piece.have = piece.have, false end
    local list = Gear.ShoppingList(chars, names)
    for piece in pairs(held) do piece.have = was[piece] end
    local sections, total = {}, 0
    for _, cat in ipairs(list.cats) do
        local cards = {}
        for _, group in ipairs(cat.groups) do
            local stop = group.stop
            if cat.key == "dng" or cat.key == "raid" then
                -- A card per wing where the instance has wings, rows per boss.
                local byWing, order, zoneName = {}, {}, stop.name
                for _, entry in ipairs(group.entries) do
                    local wing, winged = WingOf(stop.zone, entry.p)
                    if Shop.IsTribute(stop.zone, entry.p) then wing = "North" end
                    local key = winged and (wing or "*") or ""
                    if not byWing[key] then
                        local title = zoneName
                        if winged then title = wing and L.ZONE_WING:format(zoneName, wing) or L.ANY_WING:format(zoneName) end
                        byWing[key] = { title = title, entries = {} }
                        order[#order + 1] = key
                    end
                    table.insert(byWing[key].entries, entry)
                end
                for _, key in ipairs(order) do
                    local card = byWing[key]
                    local rows, rowByBoss = {}, {}
                    for _, entry in ipairs(card.entries) do
                        local label = Shop.IsTribute(stop.zone, entry.p) and L.TRIBUTE_ROW or BossName(entry.p.src, names)
                        if not rowByBoss[label] then
                            rowByBoss[label] = { label = label, entries = {} }
                            rows[#rows + 1] = rowByBoss[label]
                        end
                        table.insert(rowByBoss[label].entries, entry)
                    end
                    for _, row in ipairs(rows) do
                        Text.BySlot(row.entries, function(e) return e.p end)
                        local n = Count(row.entries)
                        if n > 1 then row.label = row.label .. Kit.Color("muted", " · " .. n) end
                    end
                    cards[#cards + 1] = { title = card.title, rows = rows, entries = card.entries, zone = stop.zone, wing = key,
                        sub = stop.unknownZone and Kit.Color("warn", L.ZONE_UNKNOWN:format(stop.zone)) or nil }
                end
            else
                local entries = {}
                for _, entry in ipairs(group.entries) do entries[#entries + 1] = entry end
                Text.BySlot(entries, function(e) return e.p end)
                local card = { title = stop.name, rows = { { entries = entries } }, entries = entries }
                if cat.key == "craft" then card.sub = Crafters(state, group) end
                if cat.key == "rep" then card.faction = stop.faction end
                if cat.key == "vendor" then
                    local faction = VendorFaction(stop.npc)
                    card.sub = faction and names.Text("faction", faction) or nil
                end
                if next(group.cost) then card.foot = Kit.Color("gold", L.TOTAL_COLON .. Text.Costs(group.cost, names)) end
                if cat.key == "craft" and next(group.reag) then
                    local ids = {}
                    for id in pairs(group.reag) do ids[#ids + 1] = id end
                    table.sort(ids, function(a, b) return group.reag[a] > group.reag[b] or (group.reag[a] == group.reag[b] and a < b) end)
                    local mats = {}
                    for _, id in ipairs(ids) do mats[#mats + 1] = Text.Name("item", id, names) .. Kit.Color("muted", " x" .. group.reag[id]) end
                    card.foot = Kit.Color("muted", L.MATERIALS) .. table.concat(mats, ", ")
                end
                cards[#cards + 1] = card
            end
        end
        local count = 0
        for _, card in ipairs(cards) do
            card.count = Count(card.entries)
            count = count + card.count
        end
        -- Cards by how many pieces they cover; the top one is the best next stop.
        Util.StableSort(cards, function(a, b) return #a.entries > #b.entries end)
        if #cards > 1 then cards[1].best = true end
        local costs = Gear.SumCosts(cat.groups)
        local note = (#cat.groups == 1 and L.N_STOP or L.N_STOPS):format(#cat.groups)
            .. (next(costs) and (" · " .. Text.Costs(costs, names)) or "")
        sections[#sections + 1] = { key = cat.key, name = cat.name, count = count, note = note, cards = cards }
        total = total + count
    end
    return { sections = sections, total = total, stops = list.stops }
end

-- Drawing ----------------------------------------------------------------------------------------

-- Green when every piece's character has the standing it needs, red when one hasn't, white
-- while the game hasn't shown a character's reputations.
local function StandingColor(met)
    if met == true then return .12, 1, .12 end
    if met == false then return 1, .25, .25 end
    return 1, 1, 1
end

-- The cards of a shopping list on `frame`. onClick(entry, mouseButton) when a tile is clicked;
-- onFaction(char) when a reputation card's faction name is.
function Shop.View(frame, onClick, onFaction)
    local view = { frame = frame }
    view.heads = Kit.Pool(function() return Parts.SectionHead(frame) end)
    view.cards = Kit.Pool(function()
        local card = { box = Parts.Box(frame, "box"), badge = Parts.Badge(frame),
            sub = W.Text(frame, "small"), foot = W.Text(frame, "small"), ribbon = W.Text(frame, "small") }
        -- The title is a button: on a reputation card, clicking the faction opens the Reputation tab.
        card.titleButton = CreateFrame("Button", nil, frame)
        card.title = W.Text(card.titleButton, "body")
        card.titleButton:SetFontString(card.title)
        card.titleButton:SetScript("OnClick", function() if card.spec.faction then onFaction(card.repChar) end end)
        card.ribbonBg = frame:CreateTexture(nil, "ARTWORK")
        card.ribbonBg:SetColorTexture(.55, .43, .1, 1)
        card.ribbon:SetText(L.BEST_NEXT_STOP)
        card.ribbon:SetTextColor(1, .9, .5)
        card.labels = Kit.Pool(function() return W.Text(frame, "label") end)
        card.tiles = Parts.Tiles(frame, { onClick = function(data, button)
            onClick(data, button)
        end })
        card.tiles.width = 64
        function card:Hide()
            self.box:Hide()
            self.badge:Hide()
            for _, r in ipairs({ self.titleButton, self.sub, self.foot, self.ribbon, self.ribbonBg }) do r:Hide() end
            self.labels:HideFrom(1)
            self.tiles:HideFrom(1)
        end
        return card
    end)

    -- data from Shop.Sections; filter: a section key, or nil for all; account: names under tiles.
    function view:Set(data, filter, account, names)
        local state = State.Get()
        self.shown = {}
        local nHead, nCard = 0, 0
        for _, section in ipairs(data.sections) do
            if not filter or filter == section.key then
                nHead = nHead + 1
                local head = self.heads:Get(nHead)
                head:Set(section.name, section.count, section.note)
                local entry = { head = head, cards = {} }
                for _, spec in ipairs(section.cards) do
                    nCard = nCard + 1
                    local card = self.cards:Get(nCard)
                    card.spec = spec
                    card.titleButton:SetText(spec.title)
                    card.titleButton:EnableMouse(spec.faction ~= nil)
                    if spec.faction then
                        local met = true
                        for _, e in ipairs(spec.entries) do
                            local has = ns.Pages.HasStanding(e.c, spec.faction, e.p.src.standing)
                            if has == false then met = false elseif has == nil and met then met = nil end
                        end
                        card.title:SetTextColor(StandingColor(met))
                        card.repChar = spec.entries[1].c
                    else
                        card.title:SetTextColor(1, 1, 1)
                    end
                    card.badge:Set(tostring(spec.count))
                    card.sub:SetText(spec.sub or "")
                    card.foot:SetText(spec.foot or "")
                    local n, lines = 0, 1
                    for ri, row in ipairs(spec.rows) do
                        local label = card.labels:Get(ri)
                        label:SetText(row.label or "")
                        row.first = n + 1
                        for _, e in ipairs(row.entries) do
                            n = n + 1
                            local p = e.p
                            local detail = Detail(p, names, state)
                            if spec.faction and detail ~= "" then
                                local r, g, b = StandingColor(ns.Pages.HasStanding(e.c, spec.faction, p.src.standing))
                                detail = ("|cff%02x%02x%02x%s|r"):format(r * 255, g * 255, b * 255, detail)
                            end
                            local text = detail
                            if account then
                                text = Kit.ClassName(e.c.cls, e.c.name) .. (detail ~= "" and ("\n" .. detail) or "")
                                if detail ~= "" then lines = 2 end
                            end
                            local held = ns.Pages.HeldElsewhere(e.c, p)
                            local enchant = ns.Pages.EnchantState(e.c, e.c.gear, p)
                            card.tiles:Fill(n, { slot = p.slot, icon = Parts.IconFor(p.idType, p.id), quality = Parts.QualityOf(p.id),
                                round = p.idType == "spell", ticked = p.have, held = #held > 0, partial = enchant == "other",
                                detail = text, data = e,
                                tooltip = function(tooltip)
                                    Text.Tooltip(p.idType, p.id)(tooltip)
                                    ns.Pages.AddHeldLines(tooltip, held)
                                    if enchant == "other" then tooltip:AddLine(L.ENCHANT_ON_OTHER, 1, .72, .2, true) end
                                    tooltip:AddLine(L.TILE_HINT, .6, .6, .6)
                                end })
                        end
                        row.last = n
                    end
                    card.labels:HideFrom(#spec.rows + 1)
                    card.tiles:HideFrom(n + 1)
                    card.tiles.lines = lines
                    table.insert(entry.cards, card)
                end
                self.shown[#self.shown + 1] = entry
            end
        end
        self.heads:HideFrom(nHead + 1)
        self.cards:HideFrom(nCard + 1)
    end

    -- One card at x, y, `width` wide; returns its height.
    local function PlaceCard(card, x, y, width)
        local spec, inner = card.spec, width - 20
        local cy = y + 8
        if spec.best then
            card.ribbon:SetWidth(0)
            local w = math.ceil(card.ribbon:GetStringWidth()) + 12
            card.ribbonBg:ClearAllPoints()
            card.ribbonBg:SetPoint("TOPRIGHT", frame, "TOPLEFT", x + width - 1, -(y + 1))
            card.ribbonBg:SetSize(w, Style.Line("small") + 4)
            card.ribbon:ClearAllPoints()
            card.ribbon:SetPoint("CENTER", card.ribbonBg, "CENTER", 0, 0)
            card.ribbonBg:Show()
            card.ribbon:Show()
        else
            card.ribbonBg:Hide()
            card.ribbon:Hide()
        end
        card.title:ClearAllPoints()
        card.title:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -cy)
        card.title:SetWidth(0)
        local titleWidth = math.min(math.ceil(card.title:GetStringWidth()), inner - 40 - (spec.best and 90 or 0))
        card.title:SetWidth(titleWidth)
        card.title:SetWordWrap(false)
        card.titleButton:ClearAllPoints()
        card.titleButton:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -cy)
        card.titleButton:SetSize(titleWidth, Style.Line("body"))
        card.titleButton:Show()
        card.badge:Place(x + 10 + titleWidth + 6, cy, Style.Line("body"))
        cy = cy + Style.Line("body") + 3
        if (spec.sub or "") ~= "" then
            card.sub:ClearAllPoints()
            card.sub:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -cy)
            card.sub:Show()
            cy = cy + W.Wrap(card.sub, inner) + 3
        else
            card.sub:Hide()
        end
        for ri, row in ipairs(spec.rows) do
            local label = card.labels.items[ri]
            cy = cy + 4
            if (row.label or "") ~= "" then
                label:ClearAllPoints()
                label:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -cy)
                label:Show()
                cy = cy + W.Wrap(label, inner) + 2
            else
                label:Hide()
            end
            cy = cy + card.tiles:Flow(row.first, row.last, x + 8, cy, inner + 4)
        end
        if (spec.foot or "") ~= "" then
            card.foot:ClearAllPoints()
            card.foot:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -(cy + 6))
            card.foot:Show()
            cy = cy + 6 + W.Wrap(card.foot, inner)
        else
            card.foot:Hide()
        end
        local height = cy + 10 - y
        card.box:Place(x, y, width, height)
        return height
    end

    -- Places every section from x, y, `width` wide (cards in two columns when there's room);
    -- returns the height used.
    function view:Layout(x, y, width)
        local cy = y
        local columns = width >= 520 and 2 or 1
        local gap = 10
        local cardWidth = math.floor((width - (columns - 1) * gap) / columns)
        for i, entry in ipairs(self.shown) do
            if i > 1 then cy = cy + 14 end
            cy = cy + entry.head:Layout(x, cy, width) + 8
            local bottoms = {}
            for c = 1, columns do bottoms[c] = cy end
            for _, card in ipairs(entry.cards) do
                local col = 1
                for c = 2, columns do if bottoms[c] < bottoms[col] then col = c end end
                local h = PlaceCard(card, x + (col - 1) * (cardWidth + gap), bottoms[col], cardWidth)
                bottoms[col] = bottoms[col] + h + gap
            end
            local bottom = cy
            for c = 1, columns do bottom = math.max(bottom, bottoms[c] - gap) end
            cy = bottom
        end
        return cy - y
    end

    function view:Hide()
        self.heads:HideFrom(1)
        self.cards:HideFrom(1)
    end
    return view
end

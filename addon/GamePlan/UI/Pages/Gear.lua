-- Game Plan -- UI/Pages/Gear.lua
-- The Gear tab, as on the website: the Gear planner (import from Wowhead, the pieces, where each
-- comes from) and the Shopping list (every piece still needed, by stop). Either for one character
-- or the whole account. Pieces in the bags, bank or worn are ticked by the game (Model/FromGame).

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Gear, Text, Import = ns.Gear, ns.GearText, ns.WowheadImport

local PLANNER_URL = "https://www.wowhead.com/forever/gear-planner"
local view = { mode = "char", importOpen = false, msg = "", err = false, undo = nil }

local function Char()
    local state = State.Get()
    return Pages.Selected() or state.chars[1]
end
local function Names() return ns.Scan.Names.Source(State.Get()) end
local function Changed() Pages.Changed("gear") end

-- The bar both pages share: one character or the whole account, and which character -----------------

local function Bar(frame)
    local bar = {}
    bar.seg = W.Seg(frame, { { "char", L.ONE_CHARACTER }, { "acct", L.WHOLE_ACCOUNT } },
        function() return view.mode end,
        function(mode) view.mode, view.undo, view.importOpen = mode, nil, false; Changed() end)
    bar.label = W.Text(frame, "label")
    bar.label:SetText(L.COL_CHARACTERS)
    bar.pick = W.Dropdown(frame,
        function()
            local list = {}
            for _, char in ipairs(State.Get().chars) do list[#list + 1] = { value = char.id, text = Pages.FullName(char) .. " · " .. char.cls } end
            return list
        end,
        function() local c = Char(); return c and c.id or "" end,
        function(id)
            State.Get().sel = id
            view.msg, view.undo, view.importOpen = "", nil, false
            Changed()
        end)
    function bar:Refresh()
        self.seg:Update()
        self.pick:Update()
    end
    function bar:Layout(column, width)
        local segWidth, segHeight = self.seg:Fit()
        column:Add(self.seg, segHeight)
        local char = view.mode == "char"
        self.label:SetShown(char)
        self.pick:SetShown(char)
        if char then
            local pickWidth = math.min(260, width - segWidth - 24)
            self.pick:ClearAllPoints()
            self.pick:SetPoint("TOPRIGHT", column.parent, "TOPLEFT", column.left + width, -(column.y - segHeight))
            self.pick:SetSize(pickWidth, Style.Line("button") + 8)
            self.label:ClearAllPoints()
            self.label:SetPoint("BOTTOMLEFT", self.pick, "TOPLEFT", 0, 2)
        end
    end
    return bar
end

-- A table of shopping stops: categories, stops (with counts, materials and costs), and pieces.
local function StopRows(rows, list, account, names, brief, tick)
    local state = State.Get()
    for _, cat in ipairs(list.cats) do
        rows[#rows + 1] = { group = cat.name:upper() }
        for gi, group in ipairs(cat.groups) do
            local costs = next(group.cost) and Kit.Color("gold", " · " .. Text.Costs(group.cost, names)) or ""
            local who = ""
            if account then
                local parts = {}
                for _, char in ipairs(state.chars) do
                    if group.chars[char.id] then parts[#parts + 1] = Kit.ClassName(char.cls, char.name) .. " " .. group.chars[char.id] end
                end
                who = "   " .. table.concat(parts, ", ")
            end
            rows[#rows + 1] = { group = gi .. ". " .. group.stop.name .. Kit.Color("muted", " · " .. Text.Count(group)) .. costs .. who, sub = true }
            if group.stop.unknownZone then
                rows[#rows + 1] = { cells = { "", Kit.Color("warn", L.ZONE_UNKNOWN:format(group.stop.zone)), "" } }
            end
            local entries = {}
            for _, entry in ipairs(group.entries) do entries[#entries + 1] = entry end
            Text.BySlot(entries, function(e) return e.p end)
            for _, entry in ipairs(entries) do
                local p = entry.p
                local slot = p.slot .. (p.k == "e" and L.ENCHANT_SUFFIX or "")
                if account then slot = Kit.ClassIcon(entry.c.cls) .. slot end
                local where = group.stop.cat == "craft" and Text.Crafter(state, p.src) or (brief and Text.Brief(p.src, names) or "")
                rows[#rows + 1] = { cells = { slot, Text.Name(p.idType, p.id, names), where },
                    tooltip = Text.Tooltip(p.idType, p.id), data = tick and { char = entry.c, piece = p } or nil }
            end
            if group.stop.cat == "craft" and next(group.reag) then
                local ids = {}
                for id in pairs(group.reag) do ids[#ids + 1] = id end
                table.sort(ids, function(a, b) return group.reag[a] > group.reag[b] or (group.reag[a] == group.reag[b] and a < b) end)
                local mats = {}
                for _, id in ipairs(ids) do mats[#mats + 1] = Text.Name("item", id, names) .. Kit.Color("muted", " ×" .. group.reag[id]) end
                rows[#rows + 1] = { cells = { "", Kit.Color("muted", L.MATERIALS) .. table.concat(mats, ", "), "" } }
            end
        end
    end
    return rows
end

-- Gear planner ----------------------------------------------------------------------------------------

local planner = {}

local function PasteBox(frame)
    local holder = CreateFrame("Frame", nil, frame)
    local back = holder:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, .45)
    local scroll = CreateFrame("ScrollFrame", nil, holder, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 6, -6)
    scroll:SetPoint("BOTTOMRIGHT", -26, 6)
    local box = CreateFrame("EditBox", nil, scroll)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetMaxLetters(0)
    box:SetFontObject(Style.Font("small"))
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:SetScrollChild(box)
    holder:SetScript("OnMouseDown", function() box:SetFocus() end)
    holder.box, holder.scroll = box, scroll
    function holder:Fit(width, height)
        self:SetSize(width, height)
        box:SetWidth(width - 36)
        return height
    end
    return holder
end

local function DoImport()
    local char = Char()
    if not char then return end
    local text = planner.paste.box:GetText()
    local pieces, err = Import.Read(text)
    if not pieces then
        view.msg, view.err = err, true
        Changed()
        return
    end
    -- Pieces marked Have stay marked if they're still in the plan, as on the website.
    local had = {}
    for _, p in ipairs(char.gear.pieces) do
        if p.have then had[p.k .. ":" .. p.slot .. ":" .. p.id] = true end
    end
    for _, p in ipairs(pieces) do
        if had[p.k .. ":" .. p.slot .. ":" .. p.id] then p.have = true end
    end
    char.gear.pieces, char.gear.src = pieces, text
    local gear, ench = 0, 0
    for _, p in ipairs(pieces) do if p.k == "g" then gear = gear + 1 else ench = ench + 1 end end
    view.msg = L.IMPORTED:format(gear, gear == 1 and L.ITEM or L.ITEMS)
        .. (ench > 0 and L.IMPORTED_ENCHANTS:format(ench, ench == 1 and L.ENCHANT or L.ENCHANTS_WORD) or "") .. "."
    view.err, view.importOpen = false, false
    planner.paste.box:SetText("")
    -- The bags may already hold some of the new pieces.
    local facts = Pages.Facts(char)
    if facts and facts.items then ns.FromGame.Items(char, facts.items) end
    Changed()
end

-- A left click toggles Have; a right click edits the piece in the Add a piece form.
local function TogglePiece(data, button)
    if button == "RightButton" then
        ns.GearForm.Edit(planner.form, data.piece)
        return
    end
    data.piece.have = not data.piece.have
    Changed()
end

local function PieceRows(pieces, names)
    local state, rows = State.Get(), {}
    for _, p in ipairs(Text.BySlot(pieces)) do
        local where = Text.Where(p.src, names)
        if p.src.t == "craft" then where = where .. " " .. Text.Crafter(state, p.src) end
        rows[#rows + 1] = { cells = { p.slot, Text.Name(p.idType, p.id, names), where,
            p.have and Kit.Color("got", L.HAVE) or Kit.Color("short", L.NEED) },
            data = { piece = p }, tooltip = Text.Tooltip(p.idType, p.id) }
    end
    return rows
end

function planner.Build(frame)
    planner.bar = Bar(frame)
    planner.planCard = Kit.Card(frame, "")
    planner.intro = W.Text(frame, "note")
    planner.intro:SetText(L.GEAR_INTRO)
    planner.link = Kit.Field(frame, L.GEAR_LINK, W.Edit(frame, { maxLetters = 300 },
        function() local c = Char(); return c and c.gear.link or "" end,
        function(text) local c = Char(); if c then c.gear.link = text:match("^%s*(.-)%s*$"); Changed() end end))
    planner.reimport = W.Button(frame, L.REIMPORT, function() view.importOpen = not view.importOpen; view.msg = ""; Changed() end)
    planner.steps = W.Text(frame, "body")
    planner.steps:SetText(L.IMPORT_STEPS)
    planner.urlLabel = W.Text(frame, "label")
    planner.urlLabel:SetText(L.PLANNER_URL)
    planner.url = W.Edit(frame, { maxLetters = 200 }, function() return PLANNER_URL end, function() end)
    planner.url:SetScript("OnEditFocusGained", function(self) self:SetText(PLANNER_URL); self:HighlightText() end)
    planner.url:SetScript("OnTextChanged", function(self, user) if user then self:SetText(PLANNER_URL); self:HighlightText() end end)
    planner.pasteLabel = W.Text(frame, "label")
    planner.pasteLabel:SetText(L.PASTE_EXPORT)
    planner.paste = PasteBox(frame)
    planner.import = W.Button(frame, L.IMPORT_GEAR, DoImport)
    planner.keepNote = W.Text(frame, "note")
    planner.keepNote:SetText(L.IMPORT_KEEPS_HAVE)
    planner.msg = W.Text(frame, "body")

    local columns = function(label)
        return { { header = L.COL_SLOT }, { header = label, wrap = true, min = 100 },
            { header = L.COL_WHERE, wrap = true, min = 120 }, { header = L.COL_STATUS_HAVE } }
    end
    planner.gearCard = Kit.Card(frame, L.GEAR)
    planner.gearTable = Kit.Table(frame, columns(L.COL_ITEM), TogglePiece)
    planner.enchCard = Kit.Card(frame, L.ENCHANTS)
    planner.enchTable = Kit.Table(frame, columns(L.COL_ENCHANT), TogglePiece)
    planner.clickNote = W.Text(frame, "note")
    planner.clickNote:SetText(L.CLICK_TO_TICK)

    planner.form = ns.GearForm.New(frame)
    planner.shopCard = Kit.Card(frame, L.SHOPPING_LIST)
    planner.shopNote = W.Text(frame, "note")
    planner.best = W.Text(frame, "body")
    planner.shopTable = Kit.Table(frame, { { header = L.COL_SLOT }, { header = L.COL_ITEM, wrap = true, min = 100 },
        { header = L.COL_WHERE, wrap = true, min = 120 } })
    planner.empty = W.Text(frame, "note")
end

local function ShoppingSummary(list, account, names)
    local note
    if list.total + list.totalE > 0 then
        note = L.STILL_NEEDED:format(list.total, list.total == 1 and L.ITEM or L.ITEMS,
            list.totalE > 0 and L.AND_ENCHANTS:format(list.totalE, list.totalE == 1 and L.ENCHANT or L.ENCHANTS_WORD) or "",
            list.stops, list.stops == 1 and L.PLACE or L.PLACES)
    else
        note = L.EVERYTHING_COLLECTED
    end
    planner.shopNote:SetText(note)
    if #list.best > 1 then
        local lines = { Kit.Color("gold", L.BEST_NEXT_STOPS) }
        for i, group in ipairs(list.best) do
            local count = 0
            for _ in pairs(group.chars) do count = count + 1 end
            lines[#lines + 1] = i .. ". " .. group.stop.name .. Kit.Color("muted", " · " .. Text.Count(group)
                .. (account and (" · " .. (count == 1 and L.ONE_CHARACTER_N or L.N_CHARACTERS_SHORT):format(count)) or ""))
        end
        planner.best:SetText(table.concat(lines, "\n"))
    else
        planner.best:SetText("")
    end
    planner.shopTable:SetRows(StopRows({}, list, account, names, true, false))
    planner.shopCard:SetTitle(account and L.ACCOUNT_SHOPPING_LIST or L.SHOPPING_LIST)
end

function planner.Refresh()
    planner.bar:Refresh()
    local state, names = State.Get(), Names()
    planner.mode = "none"
    if #state.chars == 0 then
        planner.empty:SetText(L.GEAR_NO_CHARACTERS)
        return
    end
    if view.mode == "acct" then
        local any = false
        for _, char in ipairs(state.chars) do if #char.gear.pieces > 0 then any = true end end
        if not any then
            planner.empty:SetText(L.GEAR_NO_PLANS)
            return
        end
        planner.mode = "acct"
        ShoppingSummary(Gear.ShoppingList(state.chars, names), true, names)
        return
    end
    local char = Char()
    planner.mode = "char"
    planner.char = char
    planner.planCard:SetTitle(Kit.ClassIcon(char.cls) .. L.GEAR_PLAN_OF:format(Pages.FullName(char)))
    planner.link.control:Update()
    planner.hasGear = #char.gear.pieces > 0
    planner.showImport = not planner.hasGear or view.importOpen
    planner.reimport:SetText(view.importOpen and L.HIDE_IMPORT or L.REIMPORT)
    planner.msg:SetText(view.msg ~= "" and Kit.Color(view.err and "warn" or "done", view.msg) or "")
    local gear, ench = {}, {}
    for _, p in ipairs(char.gear.pieces) do
        if p.k == "e" then ench[#ench + 1] = p else gear[#gear + 1] = p end
    end
    local function Count(list) local n = 0; for _, p in ipairs(list) do if p.have then n = n + 1 end end; return n end
    planner.gearCard:SetNote(L.N_COLLECTED:format(Count(gear), #gear))
    planner.enchCard:SetNote(L.N_DONE:format(Count(ench), #ench))
    planner.gearTable:SetRows(PieceRows(gear, names))
    planner.enchTable:SetRows(PieceRows(ench, names))
    planner.nEnch = #ench
    ns.GearForm.Refresh(planner.form)
    ShoppingSummary(Gear.ShoppingList({ char }, names), false, names)
end

local PARTS = { "planCard", "gearCard", "enchCard", "shopCard" }
local REGIONS = { "intro", "reimport", "steps", "urlLabel", "url", "pasteLabel", "paste", "import", "keepNote", "msg",
    "clickNote", "shopNote", "best", "empty" }

function planner.Layout(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    for _, key in ipairs(PARTS) do planner[key]:Hide() end
    for _, key in ipairs(REGIONS) do planner[key]:Hide() end
    for _, t in ipairs({ planner.gearTable, planner.enchTable, planner.shopTable }) do t.frame:Hide() end
    planner.link.label:Hide(); planner.link.control:Hide()
    ns.GearForm.Hide(planner.form)
    planner.bar:Layout(column, inner)
    if planner.mode == "none" then
        column:Add(planner.empty, W.Wrap(planner.empty, inner), 12)
        return column.y + 8
    end

    local function Shopping()
        local inside = column:BeginCard(planner.shopCard, inner)
        column:Add(planner.shopNote, W.Wrap(planner.shopNote, inside))
        if planner.best:GetText() ~= "" then column:Add(planner.best, W.Wrap(planner.best, inside), 8) end
        if #planner.shopTable.rows > 0 then column:Add(planner.shopTable.frame, planner.shopTable:Layout(inside), 10) end
        column:EndCard(planner.shopCard)
    end
    if planner.mode == "acct" then
        Shopping()
        return column.y + 8
    end

    local inside = column:BeginCard(planner.planCard, inner)
    column:Add(planner.intro, W.Wrap(planner.intro, inside - (planner.hasGear and 160 or 0)))
    if planner.hasGear then
        W.FitButton(planner.reimport, 120)
        planner.reimport:ClearAllPoints()
        planner.reimport:SetPoint("TOPRIGHT", frame, "TOPLEFT", column.left + inside, -(column.y - W.Wrap(planner.intro, inside - 160)))
        planner.reimport:Show()
    end
    Kit.FlowFields(column, { planner.link }, inside, inside)
    if planner.showImport then
        column:Add(planner.steps, W.Wrap(planner.steps, inside), 12)
        column:Add(planner.urlLabel, Style.Line("label"), 8)
        column:Add(planner.url, Style.Line("button") + 8, 2, planner.url.inset)
        planner.url:SetWidth(math.min(360, inside) - planner.url.inset * 2)
        column:Add(planner.pasteLabel, Style.Line("label"), 10)
        column:Add(planner.paste, planner.paste:Fit(inside, math.max(90, Style.Line("small") * 7)), 2)
        W.FitButton(planner.import, 120)
        column:Add(planner.import, planner.import:GetHeight(), 8)
        if planner.hasGear then
            planner.keepNote:ClearAllPoints()
            planner.keepNote:SetPoint("LEFT", planner.import, "RIGHT", 10, 0)
            planner.keepNote:Show()
        end
    end
    if planner.msg:GetText() ~= "" then column:Add(planner.msg, W.Wrap(planner.msg, inside), 8) end
    column:EndCard(planner.planCard)
    ns.GearForm.Layout(planner.form, column, inner)
    if not planner.hasGear then return column.y + 8 end

    inside = column:BeginCard(planner.gearCard, inner)
    column:Add(planner.gearTable.frame, planner.gearTable:Layout(inside))
    column:Add(planner.clickNote, W.Wrap(planner.clickNote, inside), 8)
    column:EndCard(planner.gearCard)
    if planner.nEnch > 0 then
        inside = column:BeginCard(planner.enchCard, inner)
        column:Add(planner.enchTable.frame, planner.enchTable:Layout(inside))
        column:EndCard(planner.enchCard)
    end
    Shopping()
    return column.y + 8
end

-- Shopping list ---------------------------------------------------------------------------------------

local shop = {}

local function Tick(data, button)
    if button == "RightButton" then return end
    data.piece.have = true
    local label = (view.mode == "acct" and (data.char.name .. " · ") or "") .. data.piece.slot
        .. (data.piece.k == "e" and L.ENCHANT_SUFFIX or "")
    view.undo = { piece = data.piece, label = label }
    Changed()
end

function shop.Build(frame)
    shop.bar = Bar(frame)
    shop.head = Kit.Card(frame, "")
    shop.note = W.Text(frame, "note")
    shop.total = W.Text(frame, "body")
    shop.undoText = W.Text(frame, "body")
    shop.undo = W.Button(frame, L.UNDO, function()
        if view.undo then view.undo.piece.have = false end
        view.undo = nil
        Changed()
    end)
    shop.empty = W.Text(frame, "note")
    shop.cards = Kit.Pool(function()
        local card = { card = Kit.Card(frame, ""), table = Kit.Table(frame, { { header = L.COL_SLOT },
            { header = L.COL_ITEM, wrap = true, min = 100 }, { header = L.COL_COST, wrap = true, min = 60 } }, Tick) }
        function card:Hide() self.card:Hide(); self.table.frame:Hide() end
        function card:Show() end
        return card
    end)
end

function shop.Refresh()
    shop.bar:Refresh()
    local state, names = State.Get(), Names()
    local account = view.mode == "acct"
    local chars = account and state.chars or { Char() }
    shop.show = false
    if #state.chars == 0 then
        shop.empty:SetText(L.GEAR_NO_CHARACTERS)
        shop.cards:HideFrom(1)
        return
    end
    local any = false
    for _, char in ipairs(chars) do if #char.gear.pieces > 0 then any = true end end
    if not any then
        shop.empty:SetText(account and L.SHOP_NO_PLANS or L.SHOP_NO_PLAN:format(chars[1].name))
        shop.cards:HideFrom(1)
        return
    end
    shop.show = true
    local list = Gear.ShoppingList(chars, names)
    local char = chars[1]
    shop.head:SetTitle(account and L.ACCOUNT_LIST_OF:format(state.account.name ~= "" and state.account.name or L.ACCOUNT)
        or (Kit.ClassIcon(char.cls) .. L.SHOP_LIST_OF:format(Pages.FullName(char))))
    shop.note:SetText(list.stops > 0 and L.SHOP_NOTE:format(list.total, list.total == 1 and L.ITEM or L.ITEMS,
        list.totalE > 0 and L.PLUS_ENCHANTS:format(list.totalE, list.totalE == 1 and L.ENCHANT or L.ENCHANTS_WORD) or "",
        list.stops, list.stops == 1 and L.PLACE or L.PLACES) or L.EVERYTHING_COLLECTED)
    local all = {}
    for _, cat in ipairs(list.cats) do for _, g in ipairs(cat.groups) do all[#all + 1] = g end end
    local costs = Gear.SumCosts(all)
    shop.total:SetText(next(costs) and (Kit.Color("gold", L.TOTAL_COST) .. Text.Costs(costs, names)) or "")
    shop.undoText:SetText(view.undo and L.MARKED_HAVE:format(view.undo.label) or "")

    for i, cat in ipairs(list.cats) do
        local card = shop.cards:Get(i)
        card.card:SetTitle(cat.name)
        local catCost = Gear.SumCosts(cat.groups)
        card.card:SetNote(next(catCost) and ((cat.key == "vendor" and L.TOTAL_TO_SPEND or L.TOTAL_COLON) .. Text.Costs(catCost, names)) or "")
        local rows = {}
        StopRows(rows, { cats = { { name = cat.name, groups = cat.groups } } }, account, names, false, true)
        table.remove(rows, 1)          -- the card's title already names the category
        for _, row in ipairs(rows) do
            if row.data then
                local p = row.data.piece
                local cost = p.src.cost and Text.Money(p.src.cost, names) or ""
                row.cells[3] = (row.cells[3] ~= "" and (row.cells[3] .. " ") or "") .. Kit.Color("gold", cost)
            end
        end
        card.table:SetRows(rows)
    end
    shop.cards:HideFrom(#list.cats + 1)
    shop.nCards = #list.cats
end

function shop.Layout(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    for _, region in ipairs({ shop.note, shop.total, shop.undoText, shop.undo, shop.empty }) do region:Hide() end
    shop.head:Hide()
    shop.bar:Layout(column, inner)
    if not shop.show then
        column:Add(shop.empty, W.Wrap(shop.empty, inner), 12)
        return column.y + 8
    end
    local inside = column:BeginCard(shop.head, inner)
    column:Add(shop.note, W.Wrap(shop.note, inside))
    if shop.total:GetText() ~= "" then column:Add(shop.total, W.Wrap(shop.total, inside), 8) end
    if shop.undoText:GetText() ~= "" then
        W.FitButton(shop.undo, 70)
        column:Add(shop.undoText, W.Wrap(shop.undoText, inside - shop.undo:GetWidth() - 12), 8)
        shop.undo:ClearAllPoints()
        shop.undo:SetPoint("LEFT", shop.undoText, "RIGHT", 10, 0)
        shop.undo:Show()
    end
    column:EndCard(shop.head)
    for i = 1, shop.nCards do
        local card = shop.cards.items[i]
        inside = column:BeginCard(card.card, inner)
        column:Add(card.table.frame, card.table:Layout(inside))
        column:EndCard(card.card)
    end
    return column.y + 8
end

ns.Window.AddPage("gear/planner", { Build = planner.Build, Refresh = planner.Refresh, Layout = planner.Layout })
ns.Window.AddPage("gear/shopping", { Build = shop.Build, Refresh = shop.Refresh, Layout = shop.Layout })

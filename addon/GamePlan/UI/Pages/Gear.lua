-- Game Plan -- UI/Pages/Gear.lua
-- The Gear tab (ADDON_DESIGN.md 12, step 8d): the raised character list with All characters
-- first, and the picked character's card with the Gear planner (a tile per slot) and the
-- Shopping list (icon cards by stop) as tabs. Importing from Wowhead and adding a piece happen in
-- popups. Pieces in the bags, bank or worn are ticked by the game (Model/FromGame).

local _, ns = ...
local L, Master, Style, W, Kit, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Pages, ns.State
local Parts, Gear, Text, Import, Shop = ns.Parts, ns.Gear, ns.GearText, ns.WowheadImport, ns.GearShop

local PLANNER_URL = "https://www.wowhead.com/forever/gear-planner"
local ENCHANT_SLOTS = { "Head", "Shoulders", "Back", "Chest", "Wrist", "Hands", "Legs", "Feet", "Main Hand", "Off Hand", "Ranged" }
local SUBS = { { key = "planner" }, { key = "shopping" } }

-- all: All characters picked; held: pieces ticked on the shopping list since the page opened.
local view = { all = false, held = {} }
local parts = {}

local function Names() return ns.Scan.Names.Source(State.Get()) end
local function Changed() Pages.Changed("gear") end
local function Char() return Pages.Selected() or State.Get().chars[1] end

-- The import popup ------------------------------------------------------------------------------------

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
    holder.box = box
    function holder:Fit(width, height)
        self:SetSize(width, height)
        box:SetWidth(width - 36)
        return height
    end
    return holder
end

local importer = { msg = "" }

local function Undo(text, fn) parts.undo:Set(text, fn) end

-- Into the gear list being viewed. The list it replaces can be had back with Undo.
local function DoImport()
    local char = Char()
    if not char then return end
    local list = Pages.ViewedList(char)
    local text = importer.paste.box:GetText()
    local pieces, err = Import.Read(text)
    if not pieces then
        importer.msg = err
        Changed()
        return
    end
    -- Pieces marked Have stay marked if they're still in the plan, as on the website.
    local had = {}
    for _, p in ipairs(list.pieces) do
        if p.have then had[p.k .. ":" .. p.slot .. ":" .. p.id] = true end
    end
    for _, p in ipairs(pieces) do
        if had[p.k .. ":" .. p.slot .. ":" .. p.id] then p.have = true end
    end
    local oldPieces, oldSrc = list.pieces, list.src
    list.pieces, list.src = pieces, text
    Undo(L.IMPORTED_N:format(#pieces), function() list.pieces, list.src = oldPieces, oldSrc; Changed() end)
    importer.paste.box:SetText("")
    importer.msg = ""
    -- The bags may already hold some of the new pieces.
    local facts = Pages.Facts(char)
    if facts and facts.items then ns.FromGame.Items(char, facts.items) end
    importer.popup:Close()
    Changed()
end

local function Importer()
    if importer.popup then return importer.popup end
    local popup = Parts.Popup(ns.Window.Frame(), "import", 460)
    importer.popup = popup
    local frame = popup.content
    importer.steps = W.Text(frame, "body")
    importer.steps:SetText(L.IMPORT_STEPS)
    importer.urlLabel = W.Text(frame, "label")
    importer.urlLabel:SetText(L.PLANNER_URL)
    importer.url = W.Edit(frame, { maxLetters = 200 }, function() return PLANNER_URL end, function() end)
    importer.url:SetScript("OnEditFocusGained", function(self) self:SetText(PLANNER_URL); self:HighlightText() end)
    importer.url:SetScript("OnTextChanged", function(self, user) if user then self:SetText(PLANNER_URL); self:HighlightText() end end)
    importer.pasteLabel = W.Text(frame, "label")
    importer.pasteLabel:SetText(L.PASTE_EXPORT)
    importer.paste = PasteBox(frame)
    importer.import = W.Button(frame, L.IMPORT_GEAR, DoImport)
    importer.cancel = W.Button(frame, L.CANCEL, function() popup:Close() end)
    importer.keep = W.Text(frame, "note")
    importer.keep:SetText(L.IMPORT_KEEPS_HAVE)
    importer.err = W.Text(frame, "body")
    popup.onClose = function() importer.msg = "" end
    return popup
end

local function LayoutImporter()
    local popup = importer.popup
    local width = popup:Inside()
    local column = ns.Layout.Column(popup.content, 0, 0)
    column:Add(importer.steps, W.Wrap(importer.steps, width))
    column:Add(importer.urlLabel, Style.Line("label"), 10)
    column:Add(importer.url, Style.Line("button") + 8, 2, importer.url.inset)
    importer.url:SetWidth(width - importer.url.inset * 2)
    column:Add(importer.pasteLabel, Style.Line("label"), 10)
    column:Add(importer.paste, importer.paste:Fit(width, math.max(90, Style.Line("small") * 7)), 2)
    importer.err:SetText(importer.msg ~= "" and Kit.Color("warn", importer.msg) or "")
    if importer.msg ~= "" then column:Add(importer.err, W.Wrap(importer.err, width), 8) else importer.err:Hide() end
    column:Add(importer.keep, W.Wrap(importer.keep, width), 8)
    W.FitButton(importer.import, 110)
    W.FitButton(importer.cancel, 80)
    column:Add(importer.import, importer.import:GetHeight(), 10)
    importer.cancel:ClearAllPoints()
    importer.cancel:SetPoint("LEFT", importer.import, "RIGHT", 8, 0)
    importer.cancel:Show()
    popup:Layout(column.y)
end

local function OpenImport()
    Importer():Open(L.IMPORT_FROM_WOWHEAD)
    LayoutImporter()
    Changed()
end

-- The Add popup -----------------------------------------------------------------------------------------

local adder = {}

local function Adder()
    if adder.popup then return adder.popup end
    adder.popup = Parts.Popup(ns.Window.Frame(), "add", 440)
    adder.form = ns.GearForm.New(adder.popup.content, function() adder.popup:Close() end)
    return adder.popup
end

local function LayoutAdder()
    local popup, form = adder.popup, adder.form
    ns.GearForm.Refresh(form)
    popup.title:SetText(ns.GearForm.Title(form))
    local column = ns.Layout.Column(popup.content, 0, 0)
    ns.GearForm.Layout(form, column, popup:Inside())
    popup:Layout(column.y)
end

-- The list a piece is in, of a character's lists.
local function ListOf(char, piece)
    for n = 0, ns.GearLists.Count(char) - 1 do
        local list = ns.GearLists.Get(char, n)
        for _, p in ipairs(list.pieces) do if p == piece then return list end end
    end
end

local function OpenAdd(kind, slot, piece)
    local popup = Adder()
    local char = Char()
    if piece then
        ns.GearForm.Edit(adder.form, ListOf(char, piece), piece)
    else
        ns.GearForm.Start(adder.form, (Pages.ViewedList(char)), kind, slot)
    end
    popup:Open(ns.GearForm.Title(adder.form))
    LayoutAdder()
    Changed()
end

-- Gear lists: the picker, and the popup that names, adds, deletes and makes lists active ------------

local lists = { rows = nil }

local function MakeActive(char, n)
    ns.GearLists.MakeActive(char, n)
    Pages.ViewList(char, 0)
    Changed()
end

local function ListsPopup()
    if lists.popup then return lists.popup end
    local popup = Parts.Popup(ns.Window.Frame(), "lists", 460)
    lists.popup = popup
    local frame = popup.content
    lists.rows = Kit.Pool(function()
        local row = {}
        row.name = W.Edit(frame, { maxLetters = 40 }, function() return row.list and row.list.name or "" end, function(text)
            row.list.name = text:match("^%s*(.-)%s*$")
            Changed()
        end)
        row.active = W.Text(frame, "small")
        row.active:SetText(Kit.Color("done", L.ACTIVE_LIST))
        row.make = W.Button(frame, L.MAKE_ACTIVE, function() MakeActive(Char(), row.n) end)
        row.delete = W.ConfirmButton(frame, L.DELETE, L.CLICK_AGAIN, function()
            local char = Char()
            if ns.GearLists.Delete(char, row.n) then Pages.ViewList(char, 0) end
            Changed()
        end)
        function row:Hide() self.name:Hide(); self.active:Hide(); self.make:Hide(); self.delete:Hide() end
        return row
    end)
    lists.new = W.Button(frame, L.NEW_LIST, function()
        local char = Char()
        Pages.ViewList(char, ns.GearLists.New(char, L.LIST_N:format(ns.GearLists.Count(char) + 1)))
        Changed()
    end)
    return popup
end

local function LayoutLists()
    local popup, char = lists.popup, Char()
    local width = popup:Inside()
    local count = ns.GearLists.Count(char)
    local y, buttonH = 0, Style.Line("button") + 8
    for n = 0, count - 1 do
        local row = lists.rows:Get(n + 1)
        row.n, row.list = n, ns.GearLists.Get(char, n)
        row.name:Update()
        W.FitButton(row.make, 90)
        W.FitButton(row.delete, 70)
        local nameWidth = width - row.make:GetWidth() - row.delete:GetWidth() - 20
        row.name:ClearAllPoints()
        row.name:SetPoint("TOPLEFT", popup.content, "TOPLEFT", row.name.inset, -y)
        row.name:SetSize(nameWidth - row.name.inset * 2, buttonH)
        row.name:Show()
        local status = n == 0 and row.active or row.make
        ;(n == 0 and row.make or row.active):Hide()
        status:ClearAllPoints()
        status:SetPoint("LEFT", row.name, "RIGHT", row.name.inset + 8, 0)
        status:Show()
        row.delete:ClearAllPoints()
        row.delete:SetPoint("TOPRIGHT", popup.content, "TOPLEFT", width, -y)
        row.delete:SetShown(count > 1)
        y = y + buttonH + 6
    end
    lists.rows:HideFrom(count + 1)
    W.FitButton(lists.new, 100)
    lists.new:ClearAllPoints()
    lists.new:SetPoint("TOPLEFT", popup.content, "TOPLEFT", 0, -(y + 6))
    lists.new:Show()
    popup:Layout(y + 6 + lists.new:GetHeight())
end

local function OpenLists()
    ListsPopup():Open(L.GEAR_LISTS)
    LayoutLists()
    Changed()
end

-- Ticking, clearing and undoing ----------------------------------------------------------------------

-- Where the game found a piece, or that it was ticked by hand.
local function FoundIn(char, piece)
    if not piece.have then return nil end
    local facts = Pages.Facts(char)
    local seen = facts and facts.items and facts.items[piece.id]
    if seen and (seen.equipped or 0) > 0 then return L.FOUND_EQUIPPED end
    if seen and (seen.bags or 0) > 0 then return L.FOUND_BAGS end
    if seen and (seen.bank or 0) > 0 then return L.FOUND_BANK end
    return L.TICKED_BY_HAND
end

local function PlannerClick(data, button)
    if button == "RightButton" then
        OpenAdd(nil, nil, data.piece)
        return
    end
    data.piece.have = not data.piece.have
    Changed()
end

local function ClearSlot(data)
    local pieces = Pages.ViewedList(data.char).pieces
    for i, p in ipairs(pieces) do
        if p == data.piece then
            table.remove(pieces, i)
            Undo(L.CLEARED_SLOT:format(p.slot), function() table.insert(pieces, math.min(i, #pieces + 1), p); Changed() end)
            break
        end
    end
    Changed()
end

-- Empties the viewed list (Undo puts it back).
local function ClearAll()
    local char = Char()
    local list = Pages.ViewedList(char)
    local old = list.pieces
    list.pieces = {}
    Undo(L.CLEARED_LIST:format(#old), function() list.pieces = old; Changed() end)
    Changed()
end

local function ShopClick(entry, button)
    local piece = entry.p
    if button == "RightButton" then
        -- The popup edits the picked character's plan: pick whose piece it is.
        State.Get().sel = entry.c.id
        OpenAdd(nil, nil, piece)
        return
    end
    piece.have = not piece.have
    if piece.have then
        view.held[piece] = true
        local label = (view.all and (entry.c.name .. " · ") or "") .. piece.slot .. (piece.k == "e" and L.ENCHANT_SUFFIX or "")
        Undo(L.MARKED_HAVE:format(label), function() piece.have = false; Changed() end)
    end
    Changed()
end

-- Building ----------------------------------------------------------------------------------------------

local function Build(frame)
    parts.frame = frame
    parts.list = Parts.SideList(frame, function(key)
        view.all = key == "all"
        if not view.all then State.Get().sel = key end
        view.held = {}
        Pages.Changed("selection")
    end)
    parts.divider = Parts.Divider(frame)
    parts.header = Parts.Header(frame)
    parts.tabs = Parts.CardTabs(frame, function(key) Pages.SetSub("gear", key) end)
    parts.importButton = W.Button(frame, L.IMPORT_FROM_WOWHEAD, OpenImport)
    parts.undo = Parts.Undo(frame)
    parts.empty = W.Text(frame, "note")

    -- Gear planner: the gear and enchant cards, and the prompt over empty sockets.
    local planner = CreateFrame("Frame", nil, frame)
    planner:SetAllPoints(frame)
    parts.planner = planner
    parts.gearHead = Parts.SectionHead(planner)
    parts.enchHead = Parts.SectionHead(planner)
    local function Empty(data) OpenAdd(data.kind, data.slot) end
    parts.gearTiles = Parts.Tiles(planner, { onClick = PlannerClick, onEmpty = Empty, onClear = ClearSlot })
    parts.enchTiles = Parts.Tiles(planner, { onClick = PlannerClick, onEmpty = Empty, onClear = ClearSlot })
    parts.gearTiles.width, parts.enchTiles.width = 72, 72
    parts.prompt = Parts.Box(planner, "deep")
    parts.promptText = W.Text(planner, "body")
    parts.promptText:SetText(L.NO_PLAN_PROMPT)
    parts.promptButton = W.Button(planner, L.IMPORT_FROM_WOWHEAD, OpenImport)
    parts.clickNote = W.Text(planner, "note")
    parts.clickNote:SetText(L.TILE_HELP)
    parts.listPick = W.Dropdown(planner,
        function()
            local char, out = Char(), {}
            for n = 0, ns.GearLists.Count(char) - 1 do
                local name = Pages.ListName(ns.GearLists.Get(char, n), n)
                out[#out + 1] = { value = n, text = n == 0 and L.LIST_ACTIVE_N:format(name) or name }
            end
            return out
        end,
        function() return select(2, Pages.ViewedList(Char())) end,
        function(n) Pages.ViewList(Char(), n); Changed() end)
    parts.manage = W.Button(planner, L.MANAGE_LISTS, OpenLists)
    parts.clearAll = W.ConfirmButton(planner, L.CLEAR_ALL, L.CLICK_AGAIN, ClearAll)
    parts.ahead = Parts.Box(planner, "deep")
    parts.aheadText = W.Text(planner, "body")
    parts.aheadButton = W.Button(planner, L.MAKE_ACTIVE, function()
        local char = Char()
        MakeActive(char, select(2, Pages.ViewedList(char)))
    end)

    -- Shopping list: section tabs and the cards.
    local shopping = CreateFrame("Frame", nil, frame)
    shopping:SetAllPoints(frame)
    parts.shopping = shopping
    parts.sections = Parts.SectionTabs(shopping, function(key) ns.db.ui.sub.shopping = key; Changed() end)
    parts.shop = Shop.View(shopping, ShopClick, function(char)
        State.Get().sel = char.id
        ns.Window.Open("character", "reputation")
    end)
    parts.allDone = W.Text(shopping, "note")
end

-- Refreshing ----------------------------------------------------------------------------------------------

-- A slot's tile for a piece, or an empty socket.
local function SlotTile(tiles, i, char, slot, piece, kind, names)
    if piece then
        local found = FoundIn(char, piece)
        local tribute = Shop.IsTribute(piece.src.zone, piece)
        local held = Pages.HeldElsewhere(char, piece)
        local enchant = Pages.EnchantState(char, (Pages.ViewedList(char)), piece)
        tiles:Fill(i, { slot = slot, icon = Parts.IconFor(piece.idType, piece.id), quality = Parts.QualityOf(piece.id),
            round = piece.idType == "spell", ticked = piece.have, held = #held > 0, partial = enchant == "other",
            detail = tribute and L.TRIBUTE or Text.Brief(piece.src, Names()),
            data = { char = char, piece = piece }, canClear = true,
            tooltip = function(tooltip)
                Text.Tooltip(piece.idType, piece.id)(tooltip)
                tooltip:AddLine(" ")
                tooltip:AddLine(Text.Where(piece.src, names), 1, 1, 1, true)
                if found then tooltip:AddLine(found, .37, .82, .41) end
                Pages.AddHeldLines(tooltip, held)
                if enchant == "other" then tooltip:AddLine(L.ENCHANT_ON_OTHER, 1, .72, .2, true) end
                tooltip:AddLine(L.TILE_HINT, .6, .6, .6)
            end })
    else
        tiles:Fill(i, { slot = slot, empty = slot, detail = "", data = { kind = kind, slot = slot } })
    end
end

local function RefreshPlanner(char, names)
    local list, n = Pages.ViewedList(char)
    parts.listPick:Update()
    parts.viewingOther = n ~= 0
    if n ~= 0 then parts.aheadText:SetText(L.PLANNING_AHEAD:format(Pages.ListName(char.gear, 0))) end
    W.SetLocked(parts.clearAll, #list.pieces == 0)
    local gear, ench = {}, {}
    for _, p in ipairs(list.pieces) do
        if p.k == "e" then ench[p.slot] = p else gear[p.slot] = p end
    end
    local slots = {}
    for _, slot in ipairs(Master.GEAR_SLOTS) do slots[#slots + 1] = slot end
    for _, extra in ipairs({ "Quiver", "Ammo" }) do if gear[extra] then slots[#slots + 1] = extra end end
    local have, planned = 0, 0
    for i, slot in ipairs(slots) do
        local piece = gear[slot]
        if piece then
            planned = planned + 1
            if piece.have then have = have + 1 end
        end
        SlotTile(parts.gearTiles, i, char, slot, piece, "item", names)
    end
    parts.gearTiles:HideFrom(#slots + 1)
    parts.nGear = #slots
    parts.gearHead:Set(L.GEAR, nil, L.N_COLLECTED_EMPTY:format(have, planned, #slots - planned))

    local enchSlots = {}
    for _, slot in ipairs(ENCHANT_SLOTS) do enchSlots[#enchSlots + 1] = slot end
    for slot in pairs(ench) do
        local listed = false
        for _, s in ipairs(enchSlots) do if s == slot then listed = true end end
        if not listed then enchSlots[#enchSlots + 1] = slot end
    end
    local done, nEnch = 0, 0
    for i, slot in ipairs(enchSlots) do
        local piece = ench[slot]
        if piece then
            nEnch = nEnch + 1
            if piece.have then done = done + 1 end
        end
        SlotTile(parts.enchTiles, i, char, slot, piece, "spell", names)
    end
    parts.enchTiles:HideFrom(#enchSlots + 1)
    parts.nEnch = #enchSlots
    parts.enchHead:Set(L.ENCHANTS, nil, L.N_DONE_EMPTY:format(done, nEnch, #enchSlots - nEnch))
    parts.noPlan = #list.pieces == 0
    return have, planned, done, nEnch
end

local function RefreshShopping(chars, names)
    local data = Shop.Sections(chars, names, view.held)
    parts.shopData = data
    local key = ns.db.ui.sub.shopping
    local tabs, found = { { key = "all", label = L.ALL, count = data.total } }, false
    for _, section in ipairs(data.sections) do
        tabs[#tabs + 1] = { key = section.key, label = section.name, count = section.count }
        if section.key == key then found = true end
    end
    if not found then key = "all" end
    parts.sections:Set(tabs, key)
    parts.shop:Set(data, key ~= "all" and key or nil, view.all, names)
    parts.anyShopping = #data.sections > 0
    local any = false
    for _, char in ipairs(chars) do if #char.gear.pieces > 0 then any = true end end
    parts.allDone:SetText(not any and (view.all and L.SHOP_NO_PLANS or L.SHOP_NO_PLAN:format(chars[1].name)) or L.EVERYTHING_COLLECTED)
    return data
end

local function Refresh()
    local state, names = State.Get(), Names()
    local chars = state.chars
    local entries = Pages.CharEntries(function(char)
        local n = Pages.ToGet(char)
        return #char.gear.pieces == 0 and Kit.Color("muted", L.NO_PLAN) or tostring(n)
    end, nil, { title = L.ALL_CHARACTERS, sub = L.WHOLE_ACCOUNT_SHOPPING, value = nil })
    local total = 0
    for _, char in ipairs(chars) do total = total + Pages.ToGet(char) end
    entries[1].value = tostring(total)
    parts.list:Set(L.STAT_CHARACTERS, tostring(#chars), entries, view.all and "all" or state.sel)

    parts.mode = #chars == 0 and "none" or view.all and "all" or "char"
    parts.sub = Pages.Sub("gear", SUBS)
    parts.planner:SetShown(parts.mode == "char" and parts.sub.key == "planner")
    parts.shopping:SetShown(parts.mode == "all" or (parts.mode == "char" and parts.sub.key == "shopping"))
    if parts.mode == "none" then
        parts.empty:SetText(L.GEAR_NO_CHARACTERS)
        return
    end

    if parts.mode == "all" then
        local data = RefreshShopping(chars, names)
        local name = state.account.name ~= "" and state.account.name or L.ALL_CHARACTERS
        local withPlan = 0
        for _, char in ipairs(chars) do if #char.gear.pieces > 0 then withPlan = withPlan + 1 end end
        parts.header:Set({ icon = ns.ICON, name = name, line = Kit.Color("gold", L.N_WITH_PLAN:format(withPlan, #chars)),
            chips = { L.STILL_TO_GET_N:format(data.total), L.FROM_N_STOPS:format(data.stops) } })
        return
    end

    local char = Char()
    parts.char = char
    local have, planned, done, nEnch = RefreshPlanner(char, names)
    local data = RefreshShopping({ char }, names)
    local line = { (char.race ~= "" and (char.race .. " ") or "") .. char.cls }
    local faction = Pages.FactionOf(char)
    if faction ~= "" then line[#line + 1] = faction end
    line[#line + 1] = L.LEVEL_N:format(Pages.Level(char))
    parts.header:Set(Pages.CharHeader(char, table.concat(line, " · "), {
        L.GEAR_CHIP:format(have, planned), L.ENCHANTS_CHIP:format(done, nEnch), L.FROM_N_STOPS:format(data.stops) }))
    parts.tabs:Set({ { key = "planner", label = L.SUB_GEAR_PLANNER },
        { key = "shopping", label = L.SUB_SHOPPING, count = data.total > 0 and data.total or nil } }, parts.sub.key)
end

-- Laying out -----------------------------------------------------------------------------------------------

local function LayoutPlanner(x, y, width)
    local cy = y
    -- The list picker and its buttons.
    local frame = parts.planner
    W.FitButton(parts.listPick, 200)
    W.FitButton(parts.manage, 100)
    W.FitButton(parts.clearAll, 90)
    parts.listPick:ClearAllPoints()
    parts.listPick:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -cy)
    parts.listPick:Show()
    parts.manage:ClearAllPoints()
    parts.manage:SetPoint("LEFT", parts.listPick, "RIGHT", 8, 0)
    parts.manage:Show()
    parts.clearAll:ClearAllPoints()
    parts.clearAll:SetPoint("TOPRIGHT", frame, "TOPLEFT", x + width, -cy)
    parts.clearAll:Show()
    cy = cy + math.max(parts.listPick:GetHeight(), parts.manage:GetHeight()) + 10
    if parts.viewingOther then
        W.FitButton(parts.aheadButton, 100)
        local h = math.max(W.Wrap(parts.aheadText, width - parts.aheadButton:GetWidth() - 40), parts.aheadButton:GetHeight()) + 16
        parts.ahead:SetAccent(.43, .71, 1)
        parts.ahead:Place(x, cy, width, h)
        parts.aheadText:ClearAllPoints()
        parts.aheadText:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 12, -(cy + 8))
        parts.aheadText:Show()
        parts.aheadButton:ClearAllPoints()
        parts.aheadButton:SetPoint("TOPRIGHT", frame, "TOPLEFT", x + width - 10, -(cy + 8))
        parts.aheadButton:Show()
        cy = cy + h + 12
    else
        parts.ahead:Hide()
        parts.aheadText:Hide()
        parts.aheadButton:Hide()
    end
    if parts.noPlan then
        W.FitButton(parts.promptButton, 140)
        local h = math.max(W.Wrap(parts.promptText, width - parts.promptButton:GetWidth() - 40), parts.promptButton:GetHeight()) + 20
        parts.prompt:Place(x, cy, width, h)
        parts.promptText:ClearAllPoints()
        parts.promptText:SetPoint("TOPLEFT", parts.planner, "TOPLEFT", x + 12, -(cy + 10))
        parts.promptText:Show()
        parts.promptButton:ClearAllPoints()
        parts.promptButton:SetPoint("TOPRIGHT", parts.planner, "TOPLEFT", x + width - 10, -(cy + 10))
        parts.promptButton:Show()
        cy = cy + h + 12
    else
        parts.prompt:Hide()
        parts.promptText:Hide()
        parts.promptButton:Hide()
    end
    cy = cy + parts.gearHead:Layout(x, cy, width) + 8
    cy = cy + parts.gearTiles:Flow(1, parts.nGear, x, cy, width) + 16
    cy = cy + parts.enchHead:Layout(x, cy, width) + 8
    cy = cy + parts.enchTiles:Flow(1, parts.nEnch, x, cy, width) + 12
    parts.clickNote:ClearAllPoints()
    parts.clickNote:SetPoint("TOPLEFT", parts.planner, "TOPLEFT", x, -cy)
    parts.clickNote:Show()
    return cy + W.Wrap(parts.clickNote, width) - y
end

local function LayoutShopping(x, y, width)
    local cy = y
    if parts.anyShopping then
        parts.allDone:Hide()
        cy = cy + parts.sections:Layout(x, cy, width) + 12
        cy = cy + parts.shop:Layout(x, cy, width)
    else
        parts.sections:Hide()
        parts.shop:Hide()
        parts.allDone:ClearAllPoints()
        parts.allDone:SetPoint("TOPLEFT", parts.shopping, "TOPLEFT", x, -cy)
        parts.allDone:Show()
        cy = cy + W.Wrap(parts.allDone, width)
    end
    return cy - y
end

local function LayoutPage(frame, width)
    local left, right, listBottom, dividerX = Parts.SideLayout(parts.list, width, 8)
    parts.empty:SetShown(parts.mode == "none")
    local bottom
    if parts.mode == "none" then
        parts.header:Hide()
        parts.tabs:Hide()
        parts.importButton:Hide()
        parts.undo:Hide()
        parts.empty:ClearAllPoints()
        parts.empty:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -8)
        bottom = 8 + W.Wrap(parts.empty, right)
    else
        local y = 8 + parts.header:Layout(left, 8, right)
        if parts.mode == "char" then
            local th = parts.tabs:Layout(left, y, right)
            W.FitButton(parts.importButton, 120)
            parts.importButton:ClearAllPoints()
            parts.importButton:SetPoint("BOTTOMRIGHT", frame, "TOPLEFT", left + right - 10, -(y + th - 3))
            parts.importButton:Show()
            y = y + th
        else
            parts.tabs:Hide()
            parts.importButton:Hide()
            y = y + 4
        end
        y = y + 12
        local x, inner = left + 12, right - 24
        if parts.undo:Active() then
            y = y + parts.undo:Layout(x, y, inner) + 10
        else
            parts.undo:Hide()
        end
        if parts.planner:IsShown() then y = y + LayoutPlanner(x, y, inner) end
        if parts.shopping:IsShown() then y = y + LayoutShopping(x, y, inner) end
        bottom = y + 12
        parts.header:Frame(left, 8, right, bottom - 8)
    end
    bottom = math.max(bottom, listBottom)
    parts.divider:Place(dividerX, 8, bottom - 8)
    if importer.popup and importer.popup:IsOpen() then LayoutImporter() end
    if lists.popup and lists.popup:IsOpen() then LayoutLists() end
    if adder.popup and adder.popup:IsOpen() then LayoutAdder() end
    return bottom + 8
end

-- Window.Open("gear", sub) picks a tab. Leaving and coming back settles ticked pieces and closes
-- any popup.
local function Open(sub)
    if sub then
        ns.db.ui.sub.gear = sub
        view.all = false
    end
    view.held = {}
    for _, popup in pairs({ importer.popup, adder.popup, lists.popup }) do popup:Close() end
end

ns.Window.AddPage("gear", { Build = Build, Refresh = Refresh, Layout = LayoutPage, Open = Open })

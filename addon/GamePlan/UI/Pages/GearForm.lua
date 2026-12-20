-- Game Plan -- UI/Pages/GearForm.lua
-- The Add a piece form on the Gear planner (ADDON_DESIGN.md 8.7): an item (typed, shift-clicked
-- or dropped from the bags) or an enchant, its slot, and where it comes from. An item in the
-- shipped list fills its own source in. The same form edits or removes a piece.

local _, ns = ...
local L, Master, Style, W, Kit, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Pages, ns.State
local Logic, Text = ns.LocationLogic, ns.GearText

local Form = {}
ns.GearForm = Form

local FIELD = 170
local STANDINGS = { "Friendly", "Honored", "Revered", "Exalted" }
local TYPE_LABEL = { drop = L.T_DROP, zonedrop = L.T_ZONEDROP, worlddrop = L.T_WORLDDROP, quest = L.T_QUEST,
    vendor = L.T_VENDOR, token = L.T_TOKEN, craft = L.T_CRAFT, rep = L.T_REP, other = L.T_OTHER }
-- Types where a price is part of the source.
local PRICED = { vendor = true, quest = true, token = true, rep = true }

local function Blank()
    return { kind = "item", idText = "", id = nil, slot = "", t = "", loc = "", new = { npc = "", name = "", zone = 0, quest = "", item = "", faction = "", zoneId = "" },
        spell = "", costType = "", gold = "", cur = "", amt = "", standing = "", note = "", editing = nil, msg = "" }
end

local function Names() return ns.Scan.Names.Source(State.Get()) end

-- Labels for a location, for the Location dropdown.
local function LocationLabel(template, names)
    local k = template.kind
    local zone = template.zone and template.zone ~= 0 and (" · " .. names.Zone(template.zone).name) or ""
    if k == "npc" then return names.Text("npc", template.npc) .. zone end
    if k == "zone" then return names.Zone(template.zone).name end
    if k == "quest" then return (template.quest ~= 0 and names.Text("quest", template.quest) or L.SRC_QUEST_ANY) .. zone end
    if k == "token" then return names.Text("item", template.item) end
    if k == "faction" then return names.Text("faction", template.faction) end
    if k == "craft" then return Master.SKILLS[template.skill] or ("Skill " .. template.skill) end
end

local function Known()
    return Logic.Known(State.Get(), ns.Locations.ITEM_SOURCES, ns.db.locations.list)
end

-- Zones to pick from: dungeons, raids, then the rest, each by name.
local function ZoneChoices(noneText)
    local groups = { D = {}, R = {}, W = {} }
    for id, zone in pairs(Master.ZONES) do table.insert(groups[zone[2]] or groups.W, { value = id, text = zone[1] }) end
    local list = { { value = 0, text = noneText } }
    for _, g in ipairs({ { "D", L.DUNGEONS }, { "R", L.RAIDS }, { "W", L.ZONES_OUTDOORS } }) do
        local items = groups[g[1]]
        ns.Util.StableSort(items, function(a, b) return ns.Util.CompareText(a.text, b.text) < 0 end)
        list[#list + 1] = { title = true, text = g[2] }
        for _, item in ipairs(items) do list[#list + 1] = item end
    end
    return list
end

function Form.New(frame)
    local f = { v = Blank() }
    local v = function() return f.v end
    local function Changed() Pages.Changed("gearform") end

    f.card = Kit.Card(frame, L.ADD_PIECE)
    f.intro = W.Text(frame, "note")
    f.intro:SetText(L.ADD_PIECE_INTRO)
    f.kind = W.Seg(frame, { { "item", L.ITEM_CAP }, { "spell", L.ENCHANT_CAP } },
        function() return f.v.kind end,
        function(kind) f.v.kind = kind; Changed() end)

    -- Fills the source in from the shipped list when it knows the item, and guesses the slot.
    local function Read(text)
        local fv = v()
        fv.idText = text
        local id, kind = Logic.ParseId(text)
        fv.id = id
        if kind then fv.kind = kind end
        if id and fv.kind == "item" then
            local item = rawget(_G, "C_Item")
            if item and item.GetItemInfoInstant then
                local ok, _, _, _, equipLoc = pcall(item.GetItemInfoInstant, id)
                local char = Pages.Selected()
                local taken = {}
                for _, p in ipairs(char and char.gear.pieces or {}) do if p.k == "g" and p ~= fv.editing then taken[p.slot] = true end end
                local slot = ok and Logic.SlotFor(equipLoc, taken)
                if slot then fv.slot = slot end
            end
            local shipped = ns.Locations.ITEM_SOURCES[id]
            if shipped and not fv.editing then Form.FillSource(f, shipped) end
        end
        Changed()
    end

    local function Edit(key, opts, transform)
        return W.Edit(frame, opts or { maxLetters = 12, numeric = true },
            function() return f.v[key] end,
            function(text) f.v[key] = transform and transform(text) or text; Changed() end)
    end
    local function NewEdit(key, opts)
        return W.Edit(frame, opts or { maxLetters = 12, numeric = true },
            function() return f.v.new[key] end,
            function(text) f.v.new[key] = text; Changed() end)
    end

    f.idBox = W.Edit(frame, { maxLetters = 400 }, function() return f.v.idText end, Read)
    f.idBox:SetScript("OnReceiveDrag", function(self)
        local what, id = GetCursorInfo()
        if what == "item" and id then ClearCursor(); Read(tostring(id)) end
    end)
    f.idBox:SetScript("OnMouseUp", function(self)
        local what, id = GetCursorInfo()
        if what == "item" and id then ClearCursor(); Read(tostring(id)) end
    end)
    Form.WatchLinks(f)

    local slots = {}
    for _, slot in ipairs(Master.GEAR_SLOTS) do slots[#slots + 1] = { value = slot, text = slot } end
    slots[#slots + 1] = { value = "Quiver", text = "Quiver" }
    slots[#slots + 1] = { value = "Ammo", text = "Ammo" }

    f.fields = {}
    local function Field(key, label, control) local field = Kit.Field(frame, label, control); f.fields[key] = field; return field end
    Field("id", L.F_ITEM_ID, f.idBox)
    Field("slot", L.F_SLOT, W.Dropdown(frame, function() return slots end, function() return f.v.slot end,
        function(slot) f.v.slot = slot; Changed() end))
    Field("t", L.F_SOURCE_TYPE, W.Dropdown(frame,
        function()
            local list = { { value = "", text = L.CHOOSE } }
            for _, t in ipairs(Logic.TYPES) do list[#list + 1] = { value = t, text = TYPE_LABEL[t] } end
            return list
        end,
        function() return f.v.t end,
        function(t) f.v.t, f.v.loc = t, ""; Changed() end))
    Field("loc", L.F_LOCATION, W.Dropdown(frame,
        function()
            local kind = Logic.KindOf(f.v.t)
            local names, list = Names(), {}
            for key, template in pairs(kind and Known()[kind] or {}) do list[#list + 1] = { value = key, text = LocationLabel(template, names) } end
            ns.Util.StableSort(list, function(a, b) return ns.Util.CompareText(a.text, b.text) < 0 end)
            table.insert(list, 1, { value = "", text = L.CHOOSE })
            if kind ~= "craft" then list[#list + 1] = { value = "new", text = L.NEW_LOCATION } end
            return list
        end,
        function() return f.v.loc end,
        function(key) f.v.loc = key; Changed() end))
    Field("newNpc", L.F_NPC_ID, NewEdit("npc"))
    Field("newName", L.F_NPC_NAME, NewEdit("name", { maxLetters = 60 }))
    Field("newZone", L.F_ZONE, W.Dropdown(frame, function() return ZoneChoices(L.NONE) end,
        function() return f.v.new.zone end, function(zone) f.v.new.zone = zone; Changed() end))
    Field("newQuest", L.F_QUEST_ID, NewEdit("quest"))
    Field("newItem", L.F_TOKEN_ID, NewEdit("item"))
    Field("newFaction", L.F_FACTION_ID, NewEdit("faction"))
    Field("newZoneId", L.F_ZONE_ID, NewEdit("zoneId"))
    Field("spell", L.F_RECIPE_ID, Edit("spell"))
    Field("costType", L.F_COST, W.Dropdown(frame,
        function() return { { value = "", text = L.COST_NONE }, { value = "gold", text = L.COST_GOLD }, { value = "cur", text = L.COST_CURRENCY } } end,
        function() return f.v.costType end, function(c) f.v.costType = c; Changed() end))
    Field("gold", L.F_GOLD, Edit("gold"))
    Field("cur", L.F_CURRENCY_ID, Edit("cur"))
    Field("amt", L.F_AMOUNT, Edit("amt"))
    Field("standing", L.F_STANDING, W.Dropdown(frame,
        function()
            local list = { { value = "", text = "—" } }
            for _, s in ipairs(STANDINGS) do list[#list + 1] = { value = s, text = s } end
            return list
        end,
        function() return f.v.standing end, function(s) f.v.standing = s; Changed() end))
    Field("note", L.F_WHERE_NOTE, Edit("note", { maxLetters = 120 }))
    f.order = { "id", "slot", "t", "loc", "newNpc", "newName", "newZone", "newQuest", "newItem", "newFaction", "newZoneId",
        "spell", "costType", "gold", "cur", "amt", "standing", "note" }

    f.preview = W.Text(frame, "body")
    f.msg = W.Text(frame, "body")
    f.save = W.Button(frame, L.ADD_PIECE_BUTTON, function() Form.Save(f) end)
    f.cancel = W.Button(frame, L.CANCEL, function() f.v = Blank(); Changed() end)
    f.remove = W.ConfirmButton(frame, L.REMOVE_PIECE, L.REMOVE_PIECE_CONFIRM, function() Form.Remove(f) end)
    return f
end

-- Fills the form's source from an existing source (the shipped list's, or a piece being edited).
function Form.FillSource(f, src)
    local fv = f.v
    fv.t = src.t
    local template = Logic.Template(src)
    fv.loc = template and Logic.Key(template) or ""
    fv.spell = src.spell and tostring(src.spell) or ""
    fv.standing = src.standing or ""
    fv.note = src.t == "other" and (src.raw or "") or ""
    local cost = src.cost
    if cost and cost.cur and cost.cur ~= 0 then
        fv.costType, fv.cur, fv.amt, fv.gold = "cur", tostring(cost.cur), tostring(cost.amt), ""
    elseif cost then
        -- The box takes whole gold; the exact price is kept unless the player changes the number.
        fv.costType, fv.gold, fv.cur, fv.amt = "gold", tostring(math.floor(cost.copper / 10000 + .5)), "", ""
        fv.exactCopper = cost.copper
    else
        fv.costType, fv.gold, fv.cur, fv.amt = "", "", "", ""
    end
end

-- Starts editing a piece of the picked character.
function Form.Edit(f, piece)
    f.v = Blank()
    local fv = f.v
    fv.editing = piece
    fv.kind, fv.id, fv.idText, fv.slot = piece.idType, piece.id, tostring(piece.id), piece.slot
    Form.FillSource(f, piece.src)
    Pages.Changed("gearform")
end

-- The location the form points at: a known one, or one being added.
local function Location(fv)
    if fv.loc == "" then return nil end
    if fv.loc ~= "new" then
        local kind = Logic.KindOf(fv.t)
        return kind and Known()[kind][fv.loc] or nil, false
    end
    local n, kind = fv.new, Logic.KindOf(fv.t)
    local function num(s) return tonumber(s) end
    if kind == "npc" and num(n.npc) then return { kind = "npc", npc = num(n.npc), zone = n.zone or 0 }, true end
    if kind == "quest" and num(n.quest) then return { kind = "quest", quest = num(n.quest), zone = n.zone or 0 }, true end
    if kind == "token" and num(n.item) then return { kind = "token", item = num(n.item) }, true end
    if kind == "faction" and num(n.faction) then return { kind = "faction", faction = num(n.faction) }, true end
    if kind == "zone" and num(n.zoneId) then return { kind = "zone", zone = num(n.zoneId) }, true end
end

-- The source and piece the form describes, or nil and why not.
function Form.Piece(f)
    local fv = f.v
    if not fv.id then return nil, L.NEED_ITEM end
    if fv.slot == "" then return nil, L.NEED_SLOT end
    if fv.t == "" then return nil, L.NEED_TYPE end
    local location = Location(fv)
    local cost
    if fv.costType == "gold" and tonumber(fv.gold) then
        local gold = tonumber(fv.gold)
        local exact = fv.exactCopper
        cost = { copper = (exact and math.floor(exact / 10000 + .5) == gold) and exact or gold * 10000 }
    elseif fv.costType == "cur" and tonumber(fv.cur) and tonumber(fv.amt) then cost = { cur = tonumber(fv.cur), amt = tonumber(fv.amt) } end
    local src, missing = Logic.Source({ t = fv.t, location = location, spell = tonumber(fv.spell), cost = cost,
        standing = fv.standing, note = fv.note })
    if not src then
        return nil, missing == "cost" and L.NEED_COST or missing == "spell" and L.NEED_RECIPE or L.NEED_LOCATION
    end
    return { k = fv.kind == "spell" and "e" or "g", slot = fv.slot, idType = fv.kind, id = fv.id, src = src, have = false }
end

function Form.Save(f)
    local fv, char = f.v, Pages.Selected()
    if not char then return end
    local piece, why = Form.Piece(f)
    if not piece then fv.msg = why; Pages.Changed("gearform"); return end
    -- A location the player added is remembered, and its NPC name with it.
    local location, isNew = Location(fv)
    if isNew then
        local list, key = ns.db.locations.list, Logic.Key(location)
        local found = false
        for _, template in ipairs(list) do if Logic.Key(template) == key then found = true end end
        if not found then list[#list + 1] = location end
        local name = fv.new.name:match("^%s*(.-)%s*$")
        if location.kind == "npc" and name ~= "" then ns.db.locations.npcs[location.npc] = name end
    end
    local label = ns.GearText.Name(piece.idType, piece.id, Names())
    if fv.editing then
        local target = fv.editing
        target.k, target.slot, target.idType, target.id, target.src = piece.k, piece.slot, piece.idType, piece.id, piece.src
        f.v = Blank()
        f.v.msg = L.SAVED_PIECE:format(label)
    else
        char.gear.pieces[#char.gear.pieces + 1] = piece
        f.v = Blank()
        f.v.msg = L.ADDED_PIECE:format(label, piece.slot)
    end
    local facts = Pages.Facts(char)
    if facts and facts.items then ns.FromGame.Items(char, facts.items) end
    Pages.Changed("gear")
end

function Form.Remove(f)
    local char, piece = Pages.Selected(), f.v.editing
    if not (char and piece) then return end
    for i, p in ipairs(char.gear.pieces) do
        if p == piece then table.remove(char.gear.pieces, i); break end
    end
    f.v = Blank()
    f.v.msg = L.REMOVED_PIECE:format(piece.slot)
    Pages.Changed("gear")
end

-- Shift-clicking an item or spell link while the item box has focus puts it there. The game
-- sends shift-clicks to the chat box; a hook after it (not a replacement) sees them too.
local watched
function Form.WatchLinks(f)
    watched = f
    if Form.hooked then return end
    Form.hooked = true
    local function Take(link)
        local form = watched
        if form and form.idBox:HasFocus() and type(link) == "string" then
            form.idBox:SetText(link)
            form.idBox:ClearFocus()
        end
    end
    local util = rawget(_G, "ChatFrameUtil")
    if type(util) == "table" and type(util.InsertLink) == "function" then hooksecurefunc(util, "InsertLink", Take) end
    if type(rawget(_G, "ChatEdit_InsertLink")) == "function" then hooksecurefunc("ChatEdit_InsertLink", Take) end
end

function Form.Refresh(f)
    local fv, names = f.v, Names()
    f.card:SetTitle(fv.editing and L.EDIT_PIECE:format(fv.editing.slot) or L.ADD_PIECE)
    f.kind:Update()
    f.fields.id.label:SetText(fv.kind == "spell" and L.F_SPELL_ID or L.F_ITEM_ID)
    for _, key in ipairs(f.order) do
        local control = f.fields[key].control
        if control.Update then control:Update() end
    end
    local kind, new = Logic.KindOf(fv.t), fv.loc == "new"
    local shown = {
        id = true, slot = true, t = true,
        loc = kind ~= nil,
        newNpc = new and kind == "npc", newName = new and kind == "npc", newZone = new and (kind == "npc" or kind == "quest"),
        newQuest = new and kind == "quest", newItem = new and kind == "token", newFaction = new and kind == "faction",
        newZoneId = new and kind == "zone",
        spell = fv.t == "craft",
        costType = PRICED[fv.t] or false,
        gold = PRICED[fv.t] and fv.costType == "gold" or false,
        cur = PRICED[fv.t] and fv.costType == "cur" or false,
        amt = PRICED[fv.t] and fv.costType == "cur" or false,
        standing = fv.t == "rep",
        note = fv.t == "other",
    }
    for key, field in pairs(f.fields) do field.shown = shown[key] or false end

    local piece, why = Form.Piece(f)
    if piece then
        f.preview:SetText(Text.Name(piece.idType, piece.id, names) .. Kit.Color("muted", " · " .. piece.slot .. " — ")
            .. Text.Where(piece.src, names))
    elseif fv.id then
        f.preview:SetText(Text.Name(fv.kind, fv.id, names) .. Kit.Color("muted", " — " .. why))
    else
        f.preview:SetText(Kit.Color("muted", why))
    end
    f.msg:SetText(fv.msg ~= "" and Kit.Color("done", fv.msg) or "")
    f.save:SetText(fv.editing and L.SAVE_PIECE or L.ADD_PIECE_BUTTON)
end

function Form.Layout(f, column, width)
    local inside = column:BeginCard(f.card, width)
    column:Add(f.intro, W.Wrap(f.intro, inside))
    local segWidth, segHeight = f.kind:Fit()
    column:Add(f.kind, segHeight, 8)
    local fields = {}
    for _, key in ipairs(f.order) do fields[#fields + 1] = f.fields[key] end
    Kit.FlowFields(column, fields, inside, math.min(FIELD, inside))
    column:Add(f.preview, W.Wrap(f.preview, inside), 10)
    W.FitButton(f.save, 100)
    column:Add(f.save, f.save:GetHeight(), 8)
    local editing = f.v.editing ~= nil
    f.cancel:SetShown(editing)
    f.remove:SetShown(editing)
    if editing then
        W.FitButton(f.cancel, 80)
        W.FitButton(f.remove, 100)
        f.cancel:ClearAllPoints()
        f.cancel:SetPoint("LEFT", f.save, "RIGHT", 8, 0)
        f.remove:ClearAllPoints()
        f.remove:SetPoint("LEFT", f.cancel, "RIGHT", 8, 0)
    end
    if f.msg:GetText() ~= "" then column:Add(f.msg, W.Wrap(f.msg, inside), 8) else f.msg:Hide() end
    column:EndCard(f.card)
end

function Form.Hide(f)
    f.card:Hide()
    for _, region in ipairs({ f.intro, f.kind, f.preview, f.msg, f.save, f.cancel, f.remove }) do region:Hide() end
    for _, field in pairs(f.fields) do field.label:Hide(); field.control:Hide() end
end

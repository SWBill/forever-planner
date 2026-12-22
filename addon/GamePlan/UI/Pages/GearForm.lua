-- Game Plan -- UI/Pages/GearForm.lua
-- The Add popup on the Gear planner (ADDON_DESIGN.md 8.7, 12 step 8d): opened from an empty
-- socket, it takes an item (typed, shift-clicked or dropped from the bags) or an enchant, finds
-- its slot, and where it comes from, picked from lists: a dungeon or raid and its boss, a
-- quartermaster, a faction, a zone or a profession. An item in the shipped list fills its own
-- source in. Right-clicking a piece edits or removes it in the same popup.

local _, ns = ...
local L, Master, W, Kit, Pages, State = ns.L, ns.Master, ns.Widgets, ns.Kit, ns.Pages, ns.State
local Logic, Text, Util = ns.LocationLogic, ns.GearText, ns.Util

local Form = {}
ns.GearForm = Form

local FIELD = 170
local STANDINGS = { "Friendly", "Honored", "Revered", "Exalted" }
local TYPE_LABEL = { drop = L.T_DROP, zonedrop = L.T_ZONEDROP, worlddrop = L.T_WORLDDROP, quest = L.T_QUEST,
    vendor = L.T_VENDOR, token = L.T_TOKEN, craft = L.T_CRAFT, rep = L.T_REP, other = L.T_OTHER }
-- Types where a price is part of the source.
local PRICED = { vendor = true, quest = true, token = true, rep = true }

local function Blank()
    -- 0 and "" mean nothing picked (a menu choice can't carry nil).
    return { kind = "item", idText = "", id = nil, slot = "", t = "", zone = 0, boss = "", vendor = "", faction = 0,
        quest = 0, skill = 0, spellText = "", spell = 0, keep = nil, costType = "", gold = "", cur = 0, amt = "",
        standing = "", note = "", editing = nil, asked = nil, list = nil, msg = "" }
end

local function Names() return ns.Scan.Names.Source(State.Get()) end
local function ByText(a, b) return Util.CompareText(a.text, b.text) < 0 end

local function Instances() return Logic.Instances(State.Get(), ns.Locations.INSTANCES) end
local function Vendors() return Logic.Vendors(State.Get(), ns.Locations.VENDORS) end

local function BossesOf(zone)
    for _, inst in ipairs(Instances()) do
        if inst.zone == zone then return inst.bosses end
    end
    return {}
end

-- Choices ------------------------------------------------------------------------------------

local function InstanceChoices()
    local names, groups = Names(), { D = {}, R = {} }
    for _, inst in ipairs(Instances()) do
        table.insert(inst.raid and groups.R or groups.D, { value = inst.zone, text = names.Zone(inst.zone).name })
    end
    local list = { { value = 0, text = L.CHOOSE } }
    for _, g in ipairs({ { "D", L.DUNGEONS }, { "R", L.RAIDS } }) do
        Util.StableSort(groups[g[1]], ByText)
        list[#list + 1] = { title = true, text = g[2] }
        for _, item in ipairs(groups[g[1]]) do list[#list + 1] = item end
    end
    return list
end

-- An instance's bosses in the shipped order, under their wing's name where it has wings.
local function BossChoices(zone)
    local names, list, wing = Names(), { { value = "", text = L.CHOOSE } }, nil
    for _, boss in ipairs(BossesOf(zone)) do
        if boss.wing and boss.wing ~= wing then list[#list + 1] = { title = true, text = boss.wing } end
        wing = boss.wing
        list[#list + 1] = { value = boss.key, text = Text.Boss(boss, names) }
    end
    list[#list + 1] = { value = Logic.TRASH, text = L.BOSS_TRASH }
    return list
end

local function VendorChoices()
    local names, list = Names(), {}
    for _, v in ipairs(Vendors()) do
        local where = v.faction and names.Text("faction", v.faction) or (v.zone ~= 0 and names.Zone(v.zone).name or nil)
        list[#list + 1] = { value = v.key, text = names.Text("npc", v.npc) .. (where and (" · " .. where) or "") }
    end
    Util.StableSort(list, ByText)
    table.insert(list, 1, { value = "", text = L.CHOOSE })
    return list
end

local function SetChoices(set, kind, first)
    local names, list = Names(), {}
    for id in pairs(set) do list[#list + 1] = { value = id, text = names.Text(kind, id) } end
    Util.StableSort(list, ByText)
    table.insert(list, 1, first)
    return list
end

-- Zones to pick from: dungeons, raids, then the rest, each by name.
local function ZoneChoices(noneText)
    local groups = { D = {}, R = {}, W = {} }
    for id, zone in pairs(Master.ZONES) do table.insert(groups[zone[2]] or groups.W, { value = id, text = zone[1] }) end
    local list = { { value = 0, text = noneText } }
    for _, g in ipairs({ { "D", L.DUNGEONS }, { "R", L.RAIDS }, { "W", L.ZONES_OUTDOORS } }) do
        local items = groups[g[1]]
        Util.StableSort(items, ByText)
        list[#list + 1] = { title = true, text = g[2] }
        for _, item in ipairs(items) do list[#list + 1] = item end
    end
    return list
end

local function ProfessionChoices()
    local list = {}
    for line, name in pairs(Master.SKILLS) do
        for _, craft in ipairs(Master.CRAFT) do
            if craft[1] == name then list[#list + 1] = { value = line, text = name } end
        end
    end
    Util.StableSort(list, ByText)
    table.insert(list, 1, { value = 0, text = L.CHOOSE })
    return list
end

-- The form -----------------------------------------------------------------------------------

-- The form on `frame` (the popup's content). onDone() closes the popup.
function Form.New(frame, onDone)
    local f = { v = Blank(), onDone = onDone }
    local function Changed() Pages.Changed("gearform") end

    -- Fills the source in from the shipped list when it knows the item, and guesses the slot.
    local function Read(text)
        local fv = f.v
        fv.idText = text
        local id, kind = Logic.ParseId(text)
        fv.id = id
        if kind then fv.kind = kind end
        if id and fv.kind == "item" then
            local item = rawget(_G, "C_Item")
            if item and item.GetItemInfoInstant then
                local ok, _, _, _, equipLoc = pcall(item.GetItemInfoInstant, id)
                local taken = {}
                for _, p in ipairs(fv.list and fv.list.pieces or {}) do if p.k == "g" and p ~= fv.editing then taken[p.slot] = true end end
                local slot = ok and Logic.SlotFor(equipLoc, taken)
                -- A ring or trinket keeps the socket it was added from.
                local asked = fv.asked or ""
                if slot and asked:gsub(" %d$", "") == slot:gsub(" %d$", "") then slot = asked end
                if slot then fv.slot = slot end
            end
            local shipped = ns.Locations.ITEM_SOURCES[id]
            if shipped and not fv.editing then Form.FillSource(f, shipped) end
        end
        Changed()
    end

    local function ReadRecipe(text)
        f.v.spellText = text
        f.v.spell = Logic.ParseId(text) or 0
        Changed()
    end

    local function Edit(key, opts)
        return W.Edit(frame, opts or { maxLetters = 12, numeric = true },
            function() return f.v[key] end,
            function(text) f.v[key] = text; Changed() end)
    end
    local function Pick(key, choices, after)
        return W.Dropdown(frame, choices, function() return f.v[key] end,
            function(value) f.v[key] = value; if after then after(value) end; Changed() end)
    end

    f.idBox = W.Edit(frame, { maxLetters = 400 }, function() return f.v.idText end, Read)
    local function Dropped()
        local what, id = GetCursorInfo()
        if what == "item" and id then ClearCursor(); Read(tostring(id)) end
    end
    f.idBox:SetScript("OnReceiveDrag", Dropped)
    f.idBox:SetScript("OnMouseUp", Dropped)
    f.recipeBox = W.Edit(frame, { maxLetters = 400 }, function() return f.v.spellText end, ReadRecipe)
    Form.WatchLinks(f.idBox)
    Form.WatchLinks(f.recipeBox)

    local slots = {}
    for _, slot in ipairs(Master.GEAR_SLOTS) do slots[#slots + 1] = { value = slot, text = slot } end
    slots[#slots + 1] = { value = "Quiver", text = "Quiver" }
    slots[#slots + 1] = { value = "Ammo", text = "Ammo" }

    f.fields = {}
    local function Field(key, label, control) f.fields[key] = Kit.Field(frame, label, control) end
    Field("id", L.F_ITEM_ID, f.idBox)
    Field("slot", L.F_SLOT, Pick("slot", function() return slots end))
    Field("t", L.F_SOURCE_TYPE, Pick("t",
        function()
            local list = { { value = "", text = L.CHOOSE } }
            for _, t in ipairs(Logic.TYPES) do list[#list + 1] = { value = t, text = TYPE_LABEL[t] } end
            if f.v.keep then list[#list + 1] = { value = f.v.keep.t, text = TYPE_LABEL[f.v.keep.t] } end
            return list
        end,
        function() f.v.zone, f.v.boss = 0, "" end))
    Field("instance", L.F_INSTANCE, Pick("zone", InstanceChoices, function() f.v.boss = "" end))
    Field("boss", L.F_BOSS, Pick("boss", function() return BossChoices(f.v.zone) end))
    Field("vendor", L.F_VENDOR, Pick("vendor", VendorChoices))
    Field("faction", L.F_REP_FACTION, Pick("faction", function()
        return SetChoices(Logic.Factions(State.Get(), ns.Locations.FACTIONS), "faction", { value = 0, text = L.CHOOSE })
    end))
    Field("zone", L.F_ZONE, Pick("zone", function() return ZoneChoices(f.v.t == "quest" and L.ZONE_ANY or L.CHOOSE) end))
    Field("skill", L.F_PROFESSION, Pick("skill", ProfessionChoices))
    Field("recipe", L.F_RECIPE, f.recipeBox)
    Field("costType", L.F_COST, Pick("costType", function()
        return { { value = "", text = L.COST_NONE }, { value = "gold", text = L.COST_GOLD }, { value = "cur", text = L.COST_CURRENCY } }
    end))
    Field("gold", L.F_GOLD, Edit("gold"))
    Field("cur", L.F_CURRENCY, Pick("cur", function()
        return SetChoices(Logic.Currencies(State.Get(), ns.Locations.CURRENCIES), "currency", { value = 0, text = L.CHOOSE })
    end))
    Field("amt", L.F_AMOUNT, Edit("amt"))
    Field("standing", L.F_STANDING, Pick("standing", function()
        local list = { { value = "", text = "—" } }
        for _, s in ipairs(STANDINGS) do list[#list + 1] = { value = s, text = s } end
        return list
    end))
    Field("note", L.F_WHERE_NOTE, Edit("note", { maxLetters = 120 }))
    f.order = { "id", "slot", "t", "instance", "boss", "vendor", "faction", "zone", "skill", "recipe",
        "costType", "gold", "cur", "amt", "standing", "note" }

    f.icon = frame:CreateTexture(nil, "ARTWORK")
    f.icon:SetTexCoord(.08, .92, .08, .92)
    f.preview = W.Text(frame, "body")
    f.msg = W.Text(frame, "body")
    f.save = W.Button(frame, L.ADD_PIECE_BUTTON, function() Form.Save(f) end)
    f.cancel = W.Button(frame, L.CANCEL, function() f.onDone() end)
    f.remove = W.ConfirmButton(frame, L.REMOVE_PIECE, L.REMOVE_PIECE_CONFIRM, function() Form.Remove(f) end)
    return f
end

-- Starts a new piece for a socket of gear list `list`: kind "item" or "spell", and its slot.
function Form.Start(f, list, kind, slot)
    f.v = Blank()
    f.v.list, f.v.kind, f.v.slot, f.v.asked = list, kind, slot, slot
end

-- Fills the form's source from an existing source (the shipped list's, or a piece being edited).
function Form.FillSource(f, src)
    local fv, form = f.v, Logic.FormOf(src)
    fv.t, fv.zone, fv.boss, fv.vendor, fv.faction = form.t, form.zone or 0, form.boss or "", form.vendor or "", form.faction or 0
    fv.quest, fv.skill, fv.spell, fv.keep = form.quest or 0, form.skill or 0, form.spell or 0, form.keep
    fv.spellText = fv.spell ~= 0 and tostring(fv.spell) or ""
    fv.standing, fv.note = form.standing, form.note
    local cost = form.cost
    fv.exactCopper = nil
    if cost and cost.cur and cost.cur ~= 0 then
        fv.costType, fv.cur, fv.amt, fv.gold = "cur", cost.cur, tostring(cost.amt), ""
    elseif cost then
        -- The box takes whole gold; the exact price is kept unless the player changes the number.
        fv.costType, fv.gold, fv.cur, fv.amt = "gold", tostring(math.floor(cost.copper / 10000 + .5)), 0, ""
        fv.exactCopper = cost.copper
    else
        fv.costType, fv.gold, fv.cur, fv.amt = "", "", 0, ""
    end
end

-- Starts editing a piece of the picked character.
-- Edits `piece` of gear list `list`.
function Form.Edit(f, list, piece)
    f.v = Blank()
    local fv = f.v
    fv.editing, fv.list = piece, list
    fv.kind, fv.id, fv.idText, fv.slot, fv.asked = piece.idType, piece.id, tostring(piece.id), piece.slot, piece.slot
    Form.FillSource(f, piece.src)
end

-- The source and piece the form describes, or nil and why not.
function Form.Piece(f)
    local fv = f.v
    if not fv.id then return nil, L.NEED_ITEM end
    if fv.slot == "" then return nil, L.NEED_SLOT end
    if fv.t == "" then return nil, L.NEED_TYPE end
    local cost
    if fv.costType == "gold" and tonumber(fv.gold) then
        local gold = tonumber(fv.gold)
        local exact = fv.exactCopper
        cost = { copper = (exact and math.floor(exact / 10000 + .5) == gold) and exact or gold * 10000 }
    elseif fv.costType == "cur" and fv.cur ~= 0 and tonumber(fv.amt) then cost = { cur = fv.cur, amt = tonumber(fv.amt) } end
    local src, missing = Logic.Source({ t = fv.t, zone = fv.zone, boss = fv.boss, bosses = fv.t == "drop" and BossesOf(fv.zone) or nil,
        vendor = fv.vendor, vendors = fv.t == "vendor" and Vendors() or nil, faction = fv.faction, quest = fv.quest,
        skill = fv.skill, spell = fv.spell, cost = PRICED[fv.t] and cost or nil, standing = fv.standing, note = fv.note, keep = fv.keep })
    if not src then return nil, missing == "cost" and L.NEED_COST or L.NEED_PLACE end
    return { k = fv.kind == "spell" and "e" or "g", slot = fv.slot, idType = fv.kind, id = fv.id, src = src, have = false }
end

function Form.Save(f)
    local fv, char = f.v, Pages.Selected()
    if not char then return end
    local piece, why = Form.Piece(f)
    if not piece then fv.msg = why; Pages.Changed("gearform"); return end
    -- A piece for a slot that already has one replaces it.
    local pieces, target = fv.list.pieces, fv.editing
    for i = #pieces, 1, -1 do
        if pieces[i] ~= target and pieces[i].k == piece.k and pieces[i].slot == piece.slot then table.remove(pieces, i) end
    end
    if target then
        target.k, target.slot, target.idType, target.id, target.src = piece.k, piece.slot, piece.idType, piece.id, piece.src
    else
        pieces[#pieces + 1] = piece
    end
    f.v = Blank()
    local facts = Pages.Facts(char)
    if facts and facts.items then ns.FromGame.Items(char, facts.items) end
    f.onDone()
    Pages.Changed("gear")
end

function Form.Remove(f)
    local piece, pieces = f.v.editing, f.v.list and f.v.list.pieces
    if not (piece and pieces) then return end
    for i, p in ipairs(pieces) do
        if p == piece then table.remove(pieces, i); break end
    end
    f.v = Blank()
    f.onDone()
    Pages.Changed("gear")
end

-- Shift-clicking an item or spell link while one of the form's link boxes has focus puts it
-- there. The game sends shift-clicks to the chat box; a hook after it (not a replacement) sees
-- them too.
local watched = {}
function Form.WatchLinks(box)
    watched[#watched + 1] = box
    if Form.hooked then return end
    Form.hooked = true
    local function Take(link)
        if type(link) ~= "string" then return end
        for _, each in ipairs(watched) do
            if each:HasFocus() then
                each:SetText(link)
                each:ClearFocus()
                return
            end
        end
    end
    local util = rawget(_G, "ChatFrameUtil")
    if type(util) == "table" and type(util.InsertLink) == "function" then hooksecurefunc(util, "InsertLink", Take) end
    if type(rawget(_G, "ChatEdit_InsertLink")) == "function" then hooksecurefunc("ChatEdit_InsertLink", Take) end
end

-- The popup's title for what the form is doing.
function Form.Title(f)
    local fv = f.v
    if fv.editing then return L.EDIT_PIECE:format(fv.editing.slot) end
    return (fv.kind == "spell" and L.ADD_ENCHANT_FOR or L.ADD_PIECE_FOR):format(fv.asked or "")
end

function Form.Refresh(f)
    local fv, names = f.v, Names()
    f.fields.id.label:SetText(fv.kind == "spell" and L.F_SPELL_ID or L.F_ITEM_ID)
    for _, key in ipairs(f.order) do
        local control = f.fields[key].control
        if control.Update then control:Update() end
    end
    local t, priced = fv.t, PRICED[fv.t] or false
    local shown = {
        id = true, slot = true, t = true,
        instance = t == "drop", boss = t == "drop" and fv.zone ~= 0,
        vendor = t == "vendor", faction = t == "rep",
        zone = t == "quest" or t == "zonedrop",
        skill = t == "craft", recipe = t == "craft",
        costType = priced,
        gold = priced and fv.costType == "gold",
        cur = priced and fv.costType == "cur",
        amt = priced and fv.costType == "cur",
        standing = t == "rep",
        note = t == "other",
    }
    for key, field in pairs(f.fields) do field.shown = shown[key] or false end

    local piece, why = Form.Piece(f)
    local moved = fv.asked and fv.slot ~= "" and fv.slot ~= fv.asked and Kit.Color("warn", " " .. L.GOES_IN_SLOT:format(fv.slot)) or ""
    if piece then
        f.preview:SetText(Text.Name(piece.idType, piece.id, names) .. Kit.Color("muted", " · " .. piece.slot .. " — ")
            .. Text.Where(piece.src, names) .. moved)
    elseif fv.id then
        f.preview:SetText(Text.Name(fv.kind, fv.id, names) .. moved .. Kit.Color("muted", " — " .. why))
    else
        f.preview:SetText(Kit.Color("muted", why))
    end
    f.hasIcon = fv.id ~= nil
    if fv.id then f.icon:SetTexture(ns.Parts.IconFor(fv.kind, fv.id)) end
    f.msg:SetText(fv.msg ~= "" and Kit.Color("warn", fv.msg) or "")
    f.save:SetText(fv.editing and L.SAVE_PIECE or L.ADD_PIECE_BUTTON)
end

-- Lays the form out in the popup's column; returns nothing (the column knows the height).
function Form.Layout(f, column, width)
    local fields = {}
    for _, key in ipairs(f.order) do fields[#fields + 1] = f.fields[key] end
    Kit.FlowFields(column, fields, width, math.min(FIELD, math.floor((width - 12) / 2)))
    local size = ns.Style.Line("body") * 2
    local textWidth = f.hasIcon and (width - size - 10) or width
    local h = math.max(f.hasIcon and size or 0, W.Wrap(f.preview, textWidth))
    column:Add(f.preview, h, 12, f.hasIcon and (size + 10) or 0)
    f.icon:SetShown(f.hasIcon)
    if f.hasIcon then
        f.icon:ClearAllPoints()
        f.icon:SetPoint("TOPRIGHT", f.preview, "TOPLEFT", -10, 0)
        f.icon:SetSize(size, size)
    end
    if f.msg:GetText() ~= "" then column:Add(f.msg, W.Wrap(f.msg, width), 8) else f.msg:Hide() end
    W.FitButton(f.save, 100)
    column:Add(f.save, f.save:GetHeight(), 12)
    W.FitButton(f.cancel, 80)
    f.cancel:ClearAllPoints()
    f.cancel:SetPoint("LEFT", f.save, "RIGHT", 8, 0)
    f.cancel:Show()
    local editing = f.v.editing ~= nil
    f.remove:SetShown(editing)
    if editing then
        W.FitButton(f.remove, 100)
        f.remove:ClearAllPoints()
        f.remove:SetPoint("LEFT", f.cancel, "RIGHT", 8, 0)
    end
end

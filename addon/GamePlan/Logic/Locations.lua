-- Game Plan -- Logic/Locations.lua
-- Adding gear by hand (ADDON_DESIGN.md 8.7): reading what the player typed or shift-clicked, the
-- slot an item goes in, the places a piece can come from, and the source a filled-in form
-- describes. Pure: no game calls.
--
-- Every place is picked from a list, never typed: the shipped dungeons and raids with their
-- bosses, the quartermasters, the factions and currencies (Data/Locations.lua), plus any place a
-- piece already in the plan names (an imported list may name a boss or vendor we don't ship).
-- Sources stay in the website's shape, so sync and the Gear logic read hand-added pieces exactly
-- as imported ones. A boss with no known NPC ID is a drop with a boss name instead of an npc.

local _, ns = ...
local Master = ns.Master

local Locations = {}
ns.LocationLogic = Locations

-- The id in what the player typed: an item or spell link, a Wowhead address, or a bare number.
-- Returns id, and "item" or "spell" when the text says which.
function Locations.ParseId(text)
    text = tostring(text or "")
    local id = text:match("|Hitem:(%d+)")
    if id then return tonumber(id), "item" end
    id = text:match("|Hspell:(%d+)") or text:match("|Henchant:(%d+)")
    if id then return tonumber(id), "spell" end
    local kind
    kind, id = text:lower():match("(%a+)=(%d+)")
    if id and (kind == "item" or kind == "spell") then return tonumber(id), kind end
    id = text:match("^%s*(%d+)%s*$")
    return id and tonumber(id) or nil
end

-- The website's slot for an item's equip location (C_Item.GetItemInfoInstant's fourth value).
local SLOTS = {
    INVTYPE_HEAD = "Head", INVTYPE_NECK = "Neck", INVTYPE_SHOULDER = "Shoulders", INVTYPE_CLOAK = "Back",
    INVTYPE_CHEST = "Chest", INVTYPE_ROBE = "Chest", INVTYPE_WRIST = "Wrist", INVTYPE_HAND = "Hands",
    INVTYPE_WAIST = "Waist", INVTYPE_LEGS = "Legs", INVTYPE_FEET = "Feet", INVTYPE_FINGER = "Ring 1",
    INVTYPE_TRINKET = "Trinket 1", INVTYPE_WEAPON = "Main Hand", INVTYPE_2HWEAPON = "Main Hand",
    INVTYPE_WEAPONMAINHAND = "Main Hand", INVTYPE_WEAPONOFFHAND = "Off Hand", INVTYPE_SHIELD = "Off Hand",
    INVTYPE_HOLDABLE = "Off Hand", INVTYPE_RANGED = "Ranged", INVTYPE_RANGEDRIGHT = "Ranged",
    INVTYPE_THROWN = "Ranged", INVTYPE_RELIC = "Ranged", INVTYPE_AMMO = "Ammo", INVTYPE_QUIVER = "Quiver",
}

-- The slot for an item, given the slots already taken in the plan: a second ring or trinket
-- goes in slot 2.
function Locations.SlotFor(equipLoc, taken)
    local slot = SLOTS[equipLoc or ""]
    if not slot then return nil end
    taken = taken or {}
    if slot == "Ring 1" and taken["Ring 1"] and not taken["Ring 2"] then return "Ring 2" end
    if slot == "Trinket 1" and taken["Trinket 1"] and not taken["Trinket 2"] then return "Trinket 2" end
    return slot
end

-- Where a piece can come from, in the form's order. A token (hand in an item at a vendor) is
-- only ever imported; the form keeps one as it is.
Locations.TYPES = { "drop", "vendor", "rep", "quest", "craft", "zonedrop", "worlddrop", "other" }

-- A boss's key in its instance's list: "n:<npc>" or "b:<name>". TRASH is the instance itself
-- (a drop from anything in it: the website's zone drop).
Locations.TRASH = "trash"
local function BossKey(src) return src.npc and src.npc ~= 0 and ("n:" .. src.npc) or ("b:" .. (src.boss or "")) end
Locations.BossKey = BossKey

local function VendorKey(npc, zone) return npc .. ":" .. (zone or 0) end
Locations.VendorKey = VendorKey

-- Every piece in the plan, in every gear list, for the places they name.
local function EachSource(state, fn)
    for _, char in ipairs(state.chars) do
        for _, piece in ipairs(char.gear and char.gear.pieces or {}) do fn(piece.src) end
        for _, list in ipairs(char.gearLists or {}) do
            for _, piece in ipairs(list.pieces) do fn(piece.src) end
        end
    end
end

-- Dungeons and raids to pick from: the shipped ones, then any other dungeon or raid zone a drop
-- in the plan names. Each is { zone, raid, bosses = { { key, npc or boss, wing }, ... } }, the
-- shipped bosses in their order, then bosses only the plan names.
function Locations.Instances(state, shipped)
    local list, byZone = {}, {}
    local function Instance(zone, raid)
        local inst = byZone[zone]
        if not inst then
            inst = { zone = zone, raid = raid, bosses = {}, keys = {} }
            byZone[zone] = inst
            list[#list + 1] = inst
        end
        return inst
    end
    local function Boss(inst, boss)
        local key = BossKey(boss)
        if inst.keys[key] then return end
        inst.keys[key] = true
        inst.bosses[#inst.bosses + 1] = { key = key, npc = boss.npc, boss = boss.boss, wing = boss.wing }
    end
    for _, entry in ipairs(shipped or {}) do
        local inst = Instance(entry.zone, entry.raid or false)
        for _, boss in ipairs(entry.bosses) do Boss(inst, boss) end
    end
    EachSource(state, function(src)
        if src.t ~= "drop" and src.t ~= "zonedrop" then return end
        local zone = Master.ZONES[src.zone or 0]
        if not zone or (zone[2] ~= "D" and zone[2] ~= "R") then return end
        local inst = Instance(src.zone, zone[2] == "R")
        if src.t == "drop" then Boss(inst, src) end
    end)
    for _, inst in ipairs(list) do inst.keys = nil end
    return list
end

-- Vendors to pick from: the shipped quartermasters and currency vendor, then any other vendor a
-- piece in the plan names. Each is { key, npc, zone, faction }.
function Locations.Vendors(state, shipped)
    local list, seen = {}, {}
    local function Add(npc, zone, faction)
        local key = VendorKey(npc, zone)
        if seen[key] then return end
        seen[key] = true
        list[#list + 1] = { key = key, npc = npc, zone = zone or 0, faction = faction }
    end
    for _, v in ipairs(shipped or {}) do Add(v.npc, v.zone, v.faction) end
    EachSource(state, function(src) if src.t == "vendor" then Add(src.npc, src.zone) end end)
    return list
end

-- Faction IDs to pick from: the shipped ones and any a piece in the plan names, as a set.
function Locations.Factions(state, shipped)
    local set = {}
    for id in pairs(shipped or {}) do set[id] = true end
    EachSource(state, function(src) if src.t == "rep" then set[src.faction] = true end end)
    return set
end

-- Currency IDs to pick from: the shipped ones, the account's named ones and any a price in the
-- plan uses, as a set.
function Locations.Currencies(state, shipped)
    local set = {}
    for id in pairs(shipped or {}) do set[id] = true end
    for id in pairs(state.account.currencies or {}) do
        if tonumber(id) then set[tonumber(id)] = true end
    end
    EachSource(state, function(src)
        if src.cost and src.cost.cur and src.cost.cur ~= 0 then set[src.cost.cur] = true end
    end)
    return set
end

-- The form's fields for an existing source, for editing it or filling it in from the shipped
-- list. Fields a type doesn't use are left out.
function Locations.FormOf(src)
    local t = src.t
    local form = { t = t, standing = src.standing or "", note = "", cost = src.cost }
    if t == "drop" then form.zone, form.boss = src.zone or 0, BossKey(src)
    elseif t == "zonedrop" then
        local zone = Master.ZONES[src.zone or 0]
        if zone and (zone[2] == "D" or zone[2] == "R") then form.t, form.zone, form.boss = "drop", src.zone, Locations.TRASH
        else form.zone = src.zone or 0 end
    elseif t == "vendor" then form.vendor = VendorKey(src.npc, src.zone)
    elseif t == "rep" then form.faction = src.faction
    elseif t == "quest" then form.zone, form.quest = src.zone or 0, src.quest or 0
    elseif t == "craft" then form.skill, form.spell = src.skill, src.spell or 0
    elseif t == "token" then form.keep = src
    elseif t == "other" then form.note = src.raw or "" end
    return form
end

-- The source a filled-in form describes, or nil and what's missing ("place", "cost").
-- form = { t, zone, boss (a key), bosses (the instance's list), vendor (a key), vendors,
-- faction, quest, skill, spell, cost = { copper } or { cur, amt }, standing, note, keep }.
function Locations.Source(form)
    local t = form.t
    if t == "drop" then
        if not form.zone or form.zone == 0 then return nil, "place" end
        if form.boss == Locations.TRASH then return { t = "zonedrop", zone = form.zone, raw = "" } end
        for _, boss in ipairs(form.bosses or {}) do
            if boss.key == form.boss then
                if boss.npc then return { t = "drop", npc = boss.npc, zone = form.zone, raw = "" } end
                return { t = "drop", boss = boss.boss, zone = form.zone, raw = "" }
            end
        end
        return nil, "place"
    end
    if t == "vendor" then
        for _, v in ipairs(form.vendors or {}) do
            if v.key == form.vendor then
                if not form.cost then return nil, "cost" end
                return { t = "vendor", npc = v.npc, zone = v.zone, cost = form.cost, raw = "" }
            end
        end
        return nil, "place"
    end
    if t == "rep" then
        if (form.faction or 0) == 0 then return nil, "place" end
        return { t = "rep", faction = form.faction, standing = form.standing or "", cost = form.cost, raw = "" }
    end
    if t == "quest" then return { t = "quest", quest = form.quest or 0, zone = form.zone or 0, cost = form.cost, raw = "" } end
    if t == "craft" then
        if (form.skill or 0) == 0 then return nil, "place" end
        return { t = "craft", spell = form.spell or 0, skill = form.skill, reag = {}, raw = "" }
    end
    if t == "zonedrop" then
        if not form.zone or form.zone == 0 then return nil, "place" end
        return { t = "zonedrop", zone = form.zone, raw = "" }
    end
    if t == "worlddrop" then return { t = "worlddrop", raw = "" } end
    if t == "token" and form.keep then return form.keep end
    return { t = "other", raw = form.note or "" }
end

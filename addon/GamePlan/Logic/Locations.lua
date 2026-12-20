-- Game Plan -- Logic/Locations.lua
-- Adding gear by hand (ADDON_DESIGN.md 8.7): reading what the player typed or shift-clicked, the
-- slot an item goes in, the places a piece can come from, and the source a form describes. Also
-- the share code for the player's own added locations. Pure: no game calls.
--
-- A location is a source with the piece's own details taken off: a boss, a vendor, a zone, a quest,
-- a token, a faction, or a profession. Sources stay in the website's shape, so sync and the
-- Gear logic read hand-added pieces exactly as imported ones.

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

-- Source types a player can choose, and which location kind each takes.
Locations.TYPES = { "drop", "zonedrop", "worlddrop", "quest", "vendor", "token", "craft", "rep", "other" }
local KIND = { drop = "npc", vendor = "npc", zonedrop = "zone", quest = "quest", token = "token", rep = "faction", craft = "craft" }
function Locations.KindOf(t) return KIND[t] end

-- A source's location: the source without the piece's own details (cost, spell, reagents,
-- standing, raw text).
function Locations.Template(src)
    local t = src.t
    if t == "drop" or t == "vendor" then return { kind = "npc", npc = src.npc, zone = src.zone or 0 } end
    if t == "zonedrop" then return { kind = "zone", zone = src.zone } end
    if t == "quest" then return { kind = "quest", quest = src.quest, zone = src.zone or 0 } end
    if t == "token" then return { kind = "token", item = src.item } end
    if t == "rep" then return { kind = "faction", faction = src.faction } end
    if t == "craft" then return { kind = "craft", skill = src.skill } end
end

function Locations.Key(template)
    local k = template.kind
    if k == "npc" then return "n:" .. template.npc .. ":" .. (template.zone or 0) end
    if k == "zone" then return "z:" .. template.zone end
    if k == "quest" then return "q:" .. template.quest .. ":" .. (template.zone or 0) end
    if k == "token" then return "t:" .. template.item end
    if k == "faction" then return "f:" .. template.faction end
    if k == "craft" then return "s:" .. template.skill end
end

-- Every known location by kind: { npc = { key = template, ... }, ... }, from the shipped item
-- sources, every piece in the plan, and the player's own added list. Zones also include every
-- zone in the master data, and crafts every crafting profession.
function Locations.Known(state, shipped, added)
    local out = { npc = {}, zone = {}, quest = {}, token = {}, faction = {}, craft = {} }
    local function Add(template)
        if template and template.kind and out[template.kind] then out[template.kind][Locations.Key(template)] = template end
    end
    for _, src in pairs(shipped or {}) do Add(Locations.Template(src)) end
    for _, char in ipairs(state.chars) do
        for _, piece in ipairs(char.gear and char.gear.pieces or {}) do Add(Locations.Template(piece.src)) end
    end
    for _, template in ipairs(added or {}) do Add(template) end
    for id in pairs(Master.ZONES) do Add({ kind = "zone", zone = id }) end
    for line, name in pairs(Master.SKILLS) do
        for _, craft in ipairs(Master.CRAFT) do
            if craft[1] == name then Add({ kind = "craft", skill = line }) end
        end
    end
    return out
end

-- The source a filled-in form describes, or nil and what's missing. form = { t, location (a
-- template), spell, cost = { copper } or { cur, amt }, standing, note }.
function Locations.Source(form)
    local t, at = form.t, form.location
    local kind = KIND[t]
    if kind and not (at and at.kind == kind) then return nil, "location" end
    if t == "drop" then return { t = "drop", npc = at.npc, zone = at.zone or 0, raw = "" } end
    if t == "vendor" then
        if not form.cost then return nil, "cost" end
        return { t = "vendor", npc = at.npc, zone = at.zone or 0, cost = form.cost, raw = "" }
    end
    if t == "zonedrop" then return { t = "zonedrop", zone = at.zone, raw = "" } end
    if t == "worlddrop" then return { t = "worlddrop", raw = "" } end
    if t == "quest" then return { t = "quest", quest = at.quest, zone = at.zone or 0, cost = form.cost, raw = "" } end
    if t == "token" then return { t = "token", item = at.item, cost = form.cost, raw = "" } end
    if t == "rep" then return { t = "rep", faction = at.faction, standing = form.standing or "", cost = form.cost, raw = "" } end
    if t == "craft" then
        if not form.spell then return nil, "spell" end
        return { t = "craft", spell = form.spell, skill = at.skill, reag = {}, raw = "" }
    end
    return { t = "other", raw = form.note or "" }
end

-- The share code ----------------------------------------------------------------------------------

-- Written as a small, ordered text of numbers, strings and tables, then base64, so a code is the
-- same for the same locations and survives being pasted anywhere.
local function Write(value, out)
    local kind = type(value)
    if kind == "number" then out[#out + 1] = "n" .. value .. ";"
    elseif kind == "string" then out[#out + 1] = "s" .. #value .. ":" .. value
    elseif kind == "table" then
        local keys = {}
        for k in pairs(value) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b)
            if type(a) == type(b) then return a < b end
            return type(a) == "number"
        end)
        out[#out + 1] = "t" .. #keys .. ";"
        for _, k in ipairs(keys) do Write(k, out); Write(value[k], out) end
    else
        out[#out + 1] = "b" .. (value and "1" or "0")
    end
end

local function Read(text, at)
    local tag = text:sub(at, at)
    if tag == "n" then
        local stop = text:find(";", at, true)
        return tonumber(text:sub(at + 1, stop - 1)), stop + 1
    elseif tag == "s" then
        local colon = text:find(":", at, true)
        local len = tonumber(text:sub(at + 1, colon - 1))
        return text:sub(colon + 1, colon + len), colon + len + 1
    elseif tag == "t" then
        local stop = text:find(";", at, true)
        local count = tonumber(text:sub(at + 1, stop - 1))
        local t, pos = {}, stop + 1
        for _ = 1, count do
            local k, v
            k, pos = Read(text, pos)
            v, pos = Read(text, pos)
            t[k] = v
        end
        return t, pos
    elseif tag == "b" then
        return text:sub(at + 1, at + 1) == "1", at + 2
    end
    error("not a share code")
end

local B64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local function Encode(data)
    local out = {}
    for i = 1, #data, 3 do
        local a, b, c = data:byte(i, i + 2)
        local n = a * 65536 + (b or 0) * 256 + (c or 0)
        local chars = {}
        for j = 4, 1, -1 do
            local index = n % 64
            n = (n - index) / 64
            chars[j] = B64:sub(index + 1, index + 1)
        end
        if not b then chars[3], chars[4] = "=", "=" elseif not c then chars[4] = "=" end
        out[#out + 1] = table.concat(chars)
    end
    return table.concat(out)
end

local function Decode(code)
    code = code:gsub("[^%w%+/=]", "")
    local out = {}
    for i = 1, #code, 4 do
        local n, pad = 0, 0
        for j = 0, 3 do
            local ch = code:sub(i + j, i + j)
            local index = ch == "=" and 0 or (B64:find(ch, 1, true) or 1) - 1
            if ch == "=" then pad = pad + 1 end
            n = n * 64 + index
        end
        local a = math.floor(n / 65536)
        local b = math.floor(n / 256) % 256
        local c = n % 256
        out[#out + 1] = string.char(a) .. (pad < 2 and string.char(b) or "") .. (pad < 1 and string.char(c) or "")
    end
    return table.concat(out)
end

Locations.SHARE_PREFIX = "GPL1:"

-- The code for the player's added locations ({ npcs = { [id] = name }, list = { templates } }).
function Locations.ShareCode(added)
    local out = {}
    Write({ npcs = added.npcs or {}, list = added.list or {} }, out)
    return Locations.SHARE_PREFIX .. Encode(table.concat(out))
end

-- Reads a share code back, for checking codes before they're merged into the shipped table.
-- Returns the locations, or nil if it isn't one.
function Locations.ReadShareCode(code)
    code = tostring(code or ""):match("^%s*(.-)%s*$")
    if code:sub(1, #Locations.SHARE_PREFIX) ~= Locations.SHARE_PREFIX then return nil end
    local ok, value = pcall(function() return (Read(Decode(code:sub(#Locations.SHARE_PREFIX + 1)), 1)) end)
    if ok and type(value) == "table" then return value end
end

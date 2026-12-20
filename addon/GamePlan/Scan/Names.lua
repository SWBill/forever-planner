-- Game Plan -- Scan/Names.lua
-- Names for the ids in gear plans: items, spells, quests, factions and currencies from the game
-- (factions and currencies fall back to the shipped English names), NPCs from the shipped table
-- (the game can't tell an addon an NPC's name), zones from the plan, the master data or the game.
-- Reads only.
--
-- Item and quest names may not be loaded yet. A miss asks the game to load it and listens for
-- the answer; when names arrive, NAMES_CHANGED is announced once, and the listener goes.

local _, ns = ...
local Plain, Util, Master = ns.Util.Plain, ns.Util, ns.Master

ns.Scan = ns.Scan or {}
local Names = {}
ns.Scan.Names = Names

local FALLBACK = { item = "Item ", spell = "Spell ", npc = "NPC ", quest = "Quest ", currency = "Currency ", faction = "Faction " }
local waiting = false

local Announce = Util.Coalesce(.5, function()
    waiting = false
    ns.Events.OffAll("Names")
    ns.Bus.Fire(ns.MSG.NAMES_CHANGED)
end)

local function Wait()
    if waiting then return end
    waiting = true
    ns.Events.On("Names", "GET_ITEM_INFO_RECEIVED", Announce)
    ns.Events.On("Names", "ITEM_DATA_LOAD_RESULT", Announce)
end

local function Call(api, name, ...)
    local fn = api and api[name]
    if not fn then return nil end
    local ok, result = pcall(fn, ...)
    if ok then return Plain(result) end
end

local function C(name) return rawget(_G, name) end

function Names.Item(id)
    local name = Call(C("C_Item"), "GetItemNameByID", id)
    if name and name ~= "" then return name end
    Call(C("C_Item"), "RequestLoadItemDataByID", id)
    Wait()
end

-- The item's quality colour as a hex string ("a335ee"), once it's loaded.
function Names.ItemColor(id)
    local quality = Call(C("C_Item"), "GetItemQualityByID", id)
    local colors = C("ITEM_QUALITY_COLORS")
    local color = quality and colors and colors[quality]
    if not color then return nil end
    return ("%02x%02x%02x"):format(color.r * 255, color.g * 255, color.b * 255)
end

function Names.Spell(id)
    local name = Call(C("C_Spell"), "GetSpellName", id)
    return name ~= "" and name or nil
end

function Names.Quest(id)
    local name = Call(C("C_QuestLog"), "GetTitleForQuestID", id)
    return name ~= "" and name or nil
end

function Names.Faction(id)
    local data = Call(C("C_Reputation"), "GetFactionDataByID", id)
    local name = type(data) == "table" and Plain(data.name) or nil
    if not name and C("GetFactionInfoByID") then name = Plain((C("GetFactionInfoByID")(id))) end
    if name and name ~= "" then return name end
    return ns.Locations.FACTIONS[id]
end

function Names.Currency(id)
    local info = Call(C("C_CurrencyInfo"), "GetCurrencyInfo", id)
    local name = type(info) == "table" and Plain(info.name) or nil
    if name and name ~= "" then return name end
    return ns.Locations.CURRENCIES[id]
end

function Names.Npc(id)
    return ns.Locations.NPCS[id]
end

-- A zone's name by its Wowhead (area) id, from the game, if the client has the call.
function Names.Area(id)
    local name = Call(C("C_Map"), "GetAreaInfo", id)
    return name ~= "" and name or nil
end

local LOOKUP = { item = Names.Item, spell = Names.Spell, quest = Names.Quest, faction = Names.Faction,
    currency = Names.Currency, npc = Names.Npc }

-- A names source for Logic/Gear.lua: as the website's, with the game's names where it has them.
-- The plan's own zone and currency names (from the website) come first.
function Names.Source(state)
    local account = state.account
    return {
        Zone = function(id)
            local own = account.zones and account.zones[tostring(id)]
            if own and own.n and own.n ~= "" then return { name = own.n, type = own.t or "W", known = true } end
            local zone = Master.ZONES[id]
            if zone then return { name = zone[1], type = zone[2], known = true } end
            local name = Names.Area(id)
            if name then return { name = name, type = "W", known = true } end
            return { name = "Zone " .. id, type = "W", known = false }
        end,
        Text = function(kind, id)
            local own = kind == "currency" and account.currencies and account.currencies[tostring(id)]
            if own and own ~= "" then return own end
            local lookup = LOOKUP[kind]
            return (lookup and lookup(id)) or ((FALLBACK[kind] or "") .. id)
        end,
    }
end

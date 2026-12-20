-- Tests for Logic/Locations.lua: reading typed ids and links, slots, the places to pick from,
-- and sources a form describes. Also the shipped place data itself.

local T = {}

local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function yes(value, what) if not value then error(what, 2) end end

local function logic(ns) return ns.LocationLogic end

function T.ids_from_links_addresses_and_numbers(ns)
    local P = logic(ns).ParseId
    local id, kind = P("|cffa335ee|Hitem:22150::::::::60:::::|h[Choker]|h|r")
    eq(id, 22150, "item link"); eq(kind, "item", "item link kind")
    id, kind = P("|cff71d5ff|Hspell:20011|h[Enchant]|h|r")
    eq(id, 20011, "spell link"); eq(kind, "spell", "spell link kind")
    id, kind = P("|Henchant:13948|h")
    eq(id, 13948, "enchant link"); eq(kind, "spell", "enchant link kind")
    id, kind = P("https://www.wowhead.com/forever/item=12936/battleborn-armbraces")
    eq(id, 12936, "address"); eq(kind, "item", "address kind")
    id, kind = P("  272411 ")
    eq(id, 272411, "number"); eq(kind, nil, "a bare number says nothing")
    eq(P("Choker"), nil, "words")
    eq(P(""), nil, "nothing")
end

function T.slots_from_equip_locations(ns)
    local S = logic(ns).SlotFor
    eq(S("INVTYPE_ROBE"), "Chest", "robe")
    eq(S("INVTYPE_2HWEAPON"), "Main Hand", "two-hander")
    eq(S("INVTYPE_HOLDABLE"), "Off Hand", "held in off hand")
    eq(S("INVTYPE_FINGER", { ["Ring 1"] = true }), "Ring 2", "second ring")
    eq(S("INVTYPE_FINGER", { ["Ring 1"] = true, ["Ring 2"] = true }), "Ring 1", "both rings taken")
    eq(S("INVTYPE_TRINKET", { ["Trinket 1"] = true }), "Trinket 2", "second trinket")
    eq(S("INVTYPE_BAG"), nil, "not wearable")
end

local function find(list, fn) for _, v in ipairs(list) do if fn(v) then return v end end end

function T.places_from_the_shipped_lists_and_the_plan(ns)
    STUB.Login("GamePlan")
    local state, data, L = ns.State.Get(), ns.Locations, logic(ns)
    state.account.currencies = { ["123"] = "Coins" }
    state.chars[1].gear.pieces = {
        { k = "g", slot = "Head", idType = "item", id = 1, src = { t = "drop", npc = 250076, zone = 16597, raw = "" }, have = false },
        { k = "g", slot = "Legs", idType = "item", id = 2, src = { t = "drop", npc = 12057, zone = 2717, raw = "" }, have = false },
        { k = "g", slot = "Feet", idType = "item", id = 3, src = { t = "vendor", npc = 777, zone = 0, cost = { cur = 456, amt = 2 }, raw = "" }, have = false },
        { k = "g", slot = "Hands", idType = "item", id = 4, src = { t = "rep", faction = 999, standing = "", raw = "" }, have = false },
    }
    local inst = L.Instances(state, data.INSTANCES)
    local thanes = find(inst, function(i) return i.zone == 16919 end)
    eq(thanes.raid, false, "a dungeon")
    eq(thanes.bosses[1].key, "n:261306", "its first boss, by NPC")
    local deeps = find(inst, function(i) return i.zone == 16871 end)
    eq(deeps.raid, true, "a raid")
    eq(deeps.bosses[1].key, "b:Chillhowl", "a boss with no NPC ID, by name")
    local summit = find(inst, function(i) return i.zone == 16597 end)
    eq(summit.bosses[#summit.bosses].key, "n:250076", "a boss only the plan names comes last")
    local core = find(inst, function(i) return i.zone == 2717 end)
    yes(core and core.raid, "a raid only the plan names")
    eq(find(inst, function(i) return i.zone == 796 end).bosses[1].wing, "Graveyard", "wings kept")
    local vendors = L.Vendors(state, data.VENDORS)
    yes(find(vendors, function(v) return v.key == "227853:33" end), "the currency vendor")
    yes(find(vendors, function(v) return v.key == "777:0" end), "a vendor only the plan names")
    eq(find(vendors, function(v) return v.npc == 263569 end).faction, 2799, "a quartermaster's faction")
    local factions = L.Factions(state, data.FACTIONS)
    yes(factions[2799] and factions[999], "shipped and plan factions")
    local currencies = L.Currencies(state, data.CURRENCIES)
    yes(currencies[3469] and currencies[123] and currencies[456], "shipped, named and priced currencies")
end

function T.shipped_places_are_complete(ns)
    local data, names = ns.Locations, ns.Locations.NPCS
    local zones = {}
    for _, inst in ipairs(data.INSTANCES) do
        local zone = ns.Master.ZONES[inst.zone]
        yes(zone, "instance zone " .. inst.zone .. " is in the master data")
        eq(zone[2], inst.raid and "R" or "D", zone[1] .. "'s type")
        yes(not zones[inst.zone], "instance listed once: " .. zone[1])
        zones[inst.zone] = true
        yes(#inst.bosses > 0, zone[1] .. " has bosses")
        for _, boss in ipairs(inst.bosses) do
            yes(boss.boss or names[boss.npc], "boss named: " .. tostring(boss.npc))
        end
    end
    for _, v in ipairs(data.VENDORS) do
        yes(names[v.npc], "vendor named: " .. v.npc)
        yes(not v.faction or data.FACTIONS[v.faction], "vendor's faction named: " .. tostring(v.faction))
        yes(not v.zone or ns.Master.ZONES[v.zone], "vendor's zone known: " .. tostring(v.zone))
    end
    eq(names[227853], "Pix Xizzix", "the Tarnished Undermine Real vendor")
    eq(data.CURRENCIES[3469], "Tarnished Undermine Real", "its currency")
end

function T.sources_from_forms(ns)
    local Source, TRASH = logic(ns).Source, logic(ns).TRASH
    local bosses = { { key = "n:10363", npc = 10363 }, { key = "b:Chillhowl", boss = "Chillhowl" } }
    local src = Source({ t = "drop", zone = 1583, boss = "n:10363", bosses = bosses })
    eq(src.t, "drop", "drop"); eq(src.npc, 10363, "npc"); eq(src.zone, 1583, "zone")
    src = Source({ t = "drop", zone = 16871, boss = "b:Chillhowl", bosses = bosses })
    eq(src.boss, "Chillhowl", "a boss by name"); eq(src.npc, nil, "no NPC")
    src = Source({ t = "drop", zone = 1583, boss = TRASH, bosses = bosses })
    eq(src.t, "zonedrop", "trash is a zone drop"); eq(src.zone, 1583, "in the instance")
    local _, missing = Source({ t = "drop", zone = 0 })
    eq(missing, "place", "a drop needs an instance")
    _, missing = Source({ t = "drop", zone = 1583, boss = "" , bosses = bosses })
    eq(missing, "place", "and a boss")
    local vendors = { { key = "227853:33", npc = 227853, zone = 33 } }
    _, missing = Source({ t = "vendor", vendor = "227853:33", vendors = vendors })
    eq(missing, "cost", "a vendor needs a price")
    src = Source({ t = "vendor", vendor = "227853:33", vendors = vendors, cost = { cur = 3469, amt = 75 } })
    eq(src.npc, 227853, "vendor"); eq(src.zone, 33, "vendor's zone"); eq(src.cost.amt, 75, "vendor cost")
    _, missing = Source({ t = "vendor", vendor = "", vendors = vendors, cost = { copper = 1 } })
    eq(missing, "place", "a vendor must be picked")
    src = Source({ t = "quest", zone = 0 })
    eq(src.quest, 0, "a quest needs no quest ID"); eq(src.zone, 0, "nor a zone")
    src = Source({ t = "craft", skill = 197, spell = 0 })
    eq(src.spell, 0, "a craft needs no recipe"); eq(src.skill, 197, "but a profession")
    _, missing = Source({ t = "craft", skill = 0 })
    eq(missing, "place", "no profession")
    src = Source({ t = "rep", faction = 2799, standing = "Exalted", cost = { copper = 680000 } })
    eq(src.standing, "Exalted", "standing")
    _, missing = Source({ t = "rep", faction = 0 })
    eq(missing, "place", "a faction must be picked")
    eq(Source({ t = "worlddrop" }).t, "worlddrop", "world drop needs nothing")
    eq(Source({ t = "other", note = "Fishing" }).raw, "Fishing", "other keeps the note")
end

-- Every source the form can show comes back unchanged when saved as it is.
function T.forms_round_trip(ns)
    STUB.Login("GamePlan")
    local L, state, data = logic(ns), ns.State.Get(), ns.Locations
    local sources = {
        { t = "drop", npc = 10363, zone = 1583, raw = "" },
        { t = "drop", boss = "Chillhowl", zone = 16871, raw = "" },
        { t = "zonedrop", zone = 2017, raw = "" },
        { t = "zonedrop", zone = 33, raw = "" },
        { t = "vendor", npc = 227853, zone = 33, cost = { cur = 3469, amt = 100 }, raw = "" },
        { t = "rep", faction = 2799, standing = "Exalted", cost = { copper = 191778 }, raw = "" },
        { t = "quest", quest = 8949, zone = 1583, raw = "" },
        { t = "craft", spell = 18560, skill = 197, reag = {}, raw = "" },
        { t = "token", item = 227404, cost = { copper = 228529 }, raw = "" },
        { t = "worlddrop", raw = "" },
        { t = "other", raw = "Fishing" },
    }
    for _, src in ipairs(sources) do
        local form = L.FormOf(src)
        local inst = form.t == "drop" and find(L.Instances(state, data.INSTANCES), function(i) return i.zone == form.zone end)
        form.bosses = inst and inst.bosses
        form.vendors = L.Vendors(state, data.VENDORS)
        local back = L.Source(form)
        for key, value in pairs(src) do
            if type(value) ~= "table" then eq(back[key], value, src.t .. "." .. key) end
        end
        if src.cost then eq(back.cost.copper or back.cost.amt, src.cost.copper or src.cost.amt, src.t .. " cost") end
    end
end

function T.a_dungeon_zone_drop_shows_as_its_trash(ns)
    local form = logic(ns).FormOf({ t = "zonedrop", zone = 2017, raw = "" })
    eq(form.t, "drop", "picked under Dungeon or raid")
    eq(form.boss, logic(ns).TRASH, "as its trash")
    eq(logic(ns).FormOf({ t = "zonedrop", zone = 33, raw = "" }).t, "zonedrop", "an outdoor zone stays a zone drop")
end

function T.hand_added_pieces_read_like_imported_ones(ns)
    STUB.Login("GamePlan")
    local state = ns.State.Get()
    local src = logic(ns).Source({ t = "vendor", vendor = "227853:33", vendors = logic(ns).Vendors(state, ns.Locations.VENDORS),
        cost = { cur = 3469, amt = 75 } })
    state.chars[1].gear.pieces = { { k = "g", slot = "Back", idType = "item", id = 272411, src = src, have = false } }
    local list = ns.Gear.ShoppingList(state.chars, ns.Gear.Names(state))
    eq(list.cats[1].key, "vendor", "a vendor stop")
    eq(list.cats[1].groups[1].cost.c3469, 75, "its cost")
end

function T.a_boss_by_name_and_a_craft_without_a_recipe(ns)
    STUB.Login("GamePlan")
    local state = ns.State.Get()
    local names = ns.Scan.Names.Source(state)
    eq(ns.GearText.Where({ t = "drop", boss = "Chillhowl", zone = 16871 }, names):find("Chillhowl", 1, true) ~= nil, true, "the boss's name")
    eq(ns.GearText.Where({ t = "drop", npc = 10363, zone = 1583 }, names):find("General Drakkisath", 1, true) ~= nil, true, "an NPC's name")
    eq(ns.GearText.Where({ t = "craft", spell = 0, skill = 197 }, names), "Tailoring", "no recipe shown")
    state.chars[1].gear.pieces = { { k = "g", slot = "Back", idType = "item", id = 5, src = { t = "craft", spell = 0, skill = 197, reag = {}, raw = "" }, have = false } }
    eq(#ns.Gear.WantedRecipes(state), 0, "no recipe wanted")
    local list = ns.Gear.ShoppingList(state.chars, ns.Gear.Names(state))
    eq(list.cats[1].key, "craft", "still on the shopping list")
end

return T

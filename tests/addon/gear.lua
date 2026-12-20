-- Tests for Logic/Locations.lua: reading typed ids and links, slots, known locations, sources a
-- form describes, and the share code.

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

function T.known_locations_from_every_place(ns)
    STUB.Login("GamePlan")
    local state = ns.State.Get()
    state.chars[1].gear.pieces = { { k = "g", slot = "Head", idType = "item", id = 1,
        src = { t = "quest", quest = 4004, zone = 1584, raw = "" }, have = false } }
    local known = logic(ns).Known(state, ns.Locations.ITEM_SOURCES, { { kind = "npc", npc = 99, zone = 0 } })
    yes(known.npc["n:10363:1583"], "a boss from the shipped sources")
    yes(known.npc["n:99:0"], "the player's own")
    yes(known.quest["q:4004:1584"], "a quest from the plan")
    yes(known.zone["z:2017"], "a zone from the master data")
    yes(known.craft["s:333"], "Enchanting")
    eq(known.craft["s:186"], nil, "Mining isn't a craft")
    yes(known.token["t:227404"], "a token from the shipped sources")
    yes(known.faction["f:730"], "a faction")
end

function T.sources_from_forms(ns)
    local Source = logic(ns).Source
    local boss = { kind = "npc", npc = 10363, zone = 1583 }
    local src = Source({ t = "drop", location = boss })
    eq(src.t, "drop", "drop"); eq(src.npc, 10363, "npc"); eq(src.zone, 1583, "zone")
    local _, missing = Source({ t = "vendor", location = boss })
    eq(missing, "cost", "a vendor needs a price")
    src = Source({ t = "vendor", location = boss, cost = { cur = 3469, amt = 75 } })
    eq(src.cost.amt, 75, "vendor cost")
    _, missing = Source({ t = "quest", location = boss })
    eq(missing, "location", "a quest needs a quest, not a boss")
    _, missing = Source({ t = "craft", location = { kind = "craft", skill = 333 } })
    eq(missing, "spell", "a craft needs its recipe")
    src = Source({ t = "rep", location = { kind = "faction", faction = 730 }, standing = "Exalted", cost = { copper = 680000 } })
    eq(src.standing, "Exalted", "standing")
    eq(Source({ t = "worlddrop" }).t, "worlddrop", "world drop needs nothing")
    eq(Source({ t = "other", note = "Fishing" }).raw, "Fishing", "other keeps the note")
end

function T.hand_added_pieces_read_like_imported_ones(ns)
    STUB.Login("GamePlan")
    local state = ns.State.Get()
    local src = logic(ns).Source({ t = "vendor", location = { kind = "npc", npc = 227853, zone = 33 }, cost = { cur = 3469, amt = 75 } })
    state.chars[1].gear.pieces = { { k = "g", slot = "Back", idType = "item", id = 272411, src = src, have = false } }
    local list = ns.Gear.ShoppingList(state.chars, ns.Gear.Names(state))
    eq(list.cats[1].key, "vendor", "a vendor stop")
    eq(list.cats[1].groups[1].cost.c3469, 75, "its cost")
end

function T.share_code_round_trip(ns)
    local L = logic(ns)
    local added = { npcs = { [227853] = "A Vendor's Name", [9] = "Ünïcode" },
        list = { { kind = "npc", npc = 227853, zone = 33 }, { kind = "quest", quest = 5, zone = 0 } } }
    local code = L.ShareCode(added)
    eq(code:sub(1, 5), "GPL1:", "prefix")
    yes(not code:find("[^%w%+/=:]"), "only safe characters: " .. code)
    eq(L.ShareCode(added), code, "the same code for the same locations")
    local back = L.ReadShareCode("  " .. code .. "\n")
    eq(back.npcs[227853], "A Vendor's Name", "name")
    eq(back.npcs[9], "Ünïcode", "non-English letters")
    eq(back.list[1].npc, 227853, "first location")
    eq(back.list[2].kind, "quest", "second location")
    eq(L.ReadShareCode("GPL2:abc"), nil, "another prefix")
    eq(L.ReadShareCode("GPL1:@@@"), nil, "nonsense")
end

function T.empty_share_code(ns)
    local back = logic(ns).ReadShareCode(logic(ns).ShareCode({ npcs = {}, list = {} }))
    eq(next(back.npcs), nil, "no names")
    eq(next(back.list), nil, "no locations")
end

return T

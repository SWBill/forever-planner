-- Game Plan -- Logic/Gear.lua
-- The shopping list and who can craft what. Ports of the website's stopOf, shoppingList,
-- profOf, craftStatus, wantedRecipes and sumCosts, checked against them by the parity tests.
-- Pure: plan in, plain tables out.
--
-- Names of NPCs, factions and zones come from a `names` source, { Zone(id), Text(type, id) }:
-- the website's come from Wowhead; the addon's will come from the game and the location tables
-- (step 8). Gear.Names(state) works as the website does before it has looked any up.

local _, ns = ...
local Master, Util = ns.Master, ns.Util
local AllProfs = ns.Legacy.AllProfs

local Gear = {}
ns.Gear = Gear

local FALLBACK = { item = "Item ", spell = "Spell ", npc = "NPC ", quest = "Quest ", currency = "Currency ", faction = "Faction " }

-- zoneInfo(), nameOf() and textName() with no Wowhead names: the plan's own zone and currency
-- names, then the master data, then "Zone 123" / "NPC 123".
function Gear.Names(state)
    local account = state.account
    return {
        Zone = function(id)
            local own = account.zones and account.zones[tostring(id)]
            if own and own.n and own.n ~= "" then return { name = own.n, type = own.t or "W", known = true } end
            local zone = Master.ZONES[id]
            if zone then return { name = zone[1], type = zone[2], known = true } end
            return { name = "Zone " .. id, type = "W", known = false }
        end,
        Text = function(kind, id)
            local own = kind == "currency" and account.currencies and account.currencies[tostring(id)]
            if own and own ~= "" then return own end
            return (FALLBACK[kind] or "") .. id
        end,
    }
end

-- stopOf(): where a piece is got, as a stop on the shopping route: { cat, key, name, ... }.
function Gear.StopOf(piece, names)
    local src = piece.src
    if src.t == "craft" then
        return { cat = "craft", key = "s:" .. src.skill, name = Master.SKILLS[src.skill] or ("Skill " .. src.skill), skill = src.skill }
    end
    if src.t == "vendor" then
        local zone = (src.zone and src.zone ~= 0) and names.Zone(src.zone).name or ""
        return { cat = "vendor", key = "v:" .. src.npc, name = names.Text("npc", src.npc) .. (zone ~= "" and " (" .. zone .. ")" or ""),
            npc = src.npc, zone = src.zone }
    end
    if src.t == "rep" then
        return { cat = "rep", key = "f:" .. src.faction, name = names.Text("faction", src.faction), faction = src.faction }
    end
    if src.zone and src.zone ~= 0 then
        local zone = names.Zone(src.zone)
        local cat = zone.type == "D" and "dng" or zone.type == "R" and "raid" or (src.t == "quest" and "quest" or "world")
        return { cat = cat, key = "z:" .. src.zone, name = zone.name, zone = src.zone, unknownZone = not zone.known }
    end
    if src.t == "quest" then return { cat = "quest", key = "q", name = "Quests" } end
    return { cat = "other", key = "o", name = "Other" }
end

local function Size(map)
    local n = 0
    for _ in pairs(map) do n = n + 1 end
    return n
end

-- shoppingList(): every piece still needed, grouped by stop. cats: { key, name, groups } per gear
-- category that has any; best: the five best stops; total / totalE: items / enchants needed;
-- stops: how many stops. A group is { stop, entries = { c, p }, items, ench, chars = { [char
-- ID] = pieces }, reag = { [item ID] = count }, cost = { [gold | c<currency>] = amount }, score }.
function Gear.ShoppingList(chars, names)
    local groups, list = {}, {}
    for _, char in ipairs(chars) do
        for _, piece in ipairs(char.gear and char.gear.pieces or {}) do
            if not piece.have then
                local stop = Gear.StopOf(piece, names)
                local key = stop.cat .. "|" .. stop.key
                local group = groups[key]
                if not group then
                    group = { stop = stop, entries = {}, items = 0, ench = 0, chars = {}, reag = {}, cost = {} }
                    groups[key] = group
                    list[#list + 1] = group
                end
                group.entries[#group.entries + 1] = { c = char, p = piece }
                if piece.k == "e" then group.ench = group.ench + 1 else group.items = group.items + 1 end
                group.chars[char.id] = (group.chars[char.id] or 0) + 1
                for _, reagent in ipairs(piece.src.reag or {}) do
                    group.reag[reagent[1]] = (group.reag[reagent[1]] or 0) + reagent[2]
                end
                local cost = piece.src.cost
                if cost then
                    local currency = cost.cur and cost.cur ~= 0
                    local costKey = currency and ("c" .. cost.cur) or "gold"
                    group.cost[costKey] = (group.cost[costKey] or 0) + (currency and cost.amt or cost.copper)
                end
            end
        end
    end
    for _, group in ipairs(list) do group.score = group.items + group.ench * 0.5 end

    local cats = {}
    for _, gearCat in ipairs(Master.GEAR_CATS) do
        local inCat = {}
        for _, group in ipairs(list) do
            if group.stop.cat == gearCat[1] then inCat[#inCat + 1] = group end
        end
        if #inCat > 0 then
            Util.StableSort(inCat, function(a, b)
                if a.score ~= b.score then return a.score > b.score end
                local ca, cb = Size(a.chars), Size(b.chars)
                if ca ~= cb then return ca > cb end
                return Util.CompareText(a.stop.name, b.stop.name) < 0
            end)
            cats[#cats + 1] = { key = gearCat[1], name = gearCat[2], groups = inCat }
        end
    end

    local best = {}
    for _, group in ipairs(list) do
        if group.stop.cat ~= "other" then best[#best + 1] = group end
    end
    Util.StableSort(best, function(a, b)
        if a.score ~= b.score then return a.score > b.score end
        return Util.CompareText(a.stop.name, b.stop.name) < 0
    end)
    for i = #best, 6, -1 do best[i] = nil end

    local total, totalE = 0, 0
    for _, group in ipairs(list) do total, totalE = total + group.items, totalE + group.ench end
    return { cats = cats, best = best, total = total, totalE = totalE, stops = #list }
end

-- sumCosts(): the cost of a list of groups, added up per currency.
function Gear.SumCosts(groups)
    local total = {}
    for _, group in ipairs(groups) do
        for key, amount in pairs(group.cost) do total[key] = (total[key] or 0) + amount end
    end
    return total
end

-- profOf(): a character's best kept entry for the profession with skill line `skillId`.
function Gear.ProfOf(char, skillId)
    local name = Master.SKILLS[skillId]
    if not name then return nil end
    local best
    for _, prof in ipairs(AllProfs(char)) do
        if prof.p == name and not prof.drop and (not best or prof.skill > best.skill) then best = prof end
    end
    return best
end

-- craftStatus(): who can make a recipe. A character counts only if they keep the profession and
-- their skill reaches the recipe's required skill (any skill above 0 until one is set). state:
-- "known" (confirmed they know it), "could" (has the profession, not confirmed) or "none"; who:
-- those characters; low: { c, x } for those whose skill is too low.
function Gear.CraftStatus(state, spell, skillId)
    local required = tonumber((state.account.recipeSkill or {})[tostring(spell)]) or 0
    local known, could, low = {}, {}, {}
    for _, char in ipairs(state.chars) do
        local prof = not char.noProfs and Gear.ProfOf(char, skillId)
        if prof then
            if prof.skill < math.max(required, 1) then
                low[#low + 1] = { c = char, x = prof }
            else
                local learned = char.recipes[tostring(spell)]
                if learned == true then known[#known + 1] = char
                elseif learned ~= false then could[#could + 1] = char end
            end
        end
    end
    if #known > 0 then return { state = "known", who = known, low = low } end
    if #could > 0 then return { state = "could", who = could, low = low } end
    return { state = "none", who = {}, low = low }
end

-- wantedRecipes(): every recipe a still-needed piece is crafted with, in spell ID order (as the
-- website's object keys come out): { spell, skill, makes = { type, id }, wanted = { c, p } }.
-- A crafted piece with no recipe given (spell 0) wants none.
function Gear.WantedRecipes(state)
    local map, list = {}, {}
    for _, char in ipairs(state.chars) do
        for _, piece in ipairs(char.gear.pieces or {}) do
            if not piece.have and piece.src.t == "craft" and (piece.src.spell or 0) ~= 0 then
                local spell = piece.src.spell
                local recipe = map[spell]
                if not recipe then
                    recipe = { spell = spell, skill = piece.src.skill, makes = { type = piece.idType, id = piece.id }, wanted = {} }
                    map[spell] = recipe
                    list[#list + 1] = recipe
                end
                recipe.wanted[#recipe.wanted + 1] = { c = char, p = piece }
            end
        end
    end
    table.sort(list, function(a, b) return a.spell < b.spell end)
    return list
end

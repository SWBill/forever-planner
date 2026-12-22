-- Game Plan -- Model/FromGame.lua
-- What the game confirms overrides the plan (ADDON_DESIGN.md 4.3). Each function takes facts a
-- scan has read and updates the plan to match, returning true if anything changed. Only facts the
-- game is sure of are written; plans, goals and notes are never touched.

local _, ns = ...
local Master, Legacy, Characters = ns.Master, ns.Legacy, ns.Characters

local FromGame = {}
ns.FromGame = FromGame

local PRIMARY, SECONDARY_KEY = {}, {}
for _, craft in ipairs(Master.CRAFT) do PRIMARY[craft[1]] = true end
for _, gather in ipairs(Master.GATHER) do PRIMARY[gather] = true end
for _, secondary in ipairs(Master.SECONDARY) do SECONDARY_KEY[secondary[2]] = secondary[1] end
local MAX_SKILL = 300

local function Set(target, key, value)
    if target[key] == value then return false end
    target[key] = value
    return true
end

-- skills = { [profession name] = skill } for every profession the character has.
-- A profession already in a slot (or as a slot's replacement) gets its skill; a new one takes an
-- empty slot, or a slot holding a profession the character no longer has.
function FromGame.Skills(char, skills)
    local changed, held, fresh = false, {}, {}
    for name, skill in pairs(skills) do
        if PRIMARY[name] then
            held[name] = true
            fresh[#fresh + 1] = name
        elseif SECONDARY_KEY[name] then
            changed = Set(char, SECONDARY_KEY[name], skill >= MAX_SKILL and "Max" or "Levelling") or changed
        end
    end
    table.sort(fresh)
    local used, unplaced = {}, {}
    for _, name in ipairs(fresh) do
        local placed = false
        for i, prof in ipairs(char.profs) do
            if prof.p == name then
                changed = Set(prof, "skill", skills[name]) or changed
                used[i], placed = true, true
                break
            elseif prof.drop and prof.after.p == name then
                changed = Set(prof.after, "skill", skills[name]) or changed
                used[i], placed = true, true
                break
            end
        end
        if not placed then unplaced[#unplaced + 1] = name end
    end
    for _, name in ipairs(unplaced) do
        for i, prof in ipairs(char.profs) do
            if not used[i] and (prof.p == "" or not held[prof.p]) then
                prof.p, prof.skill = name, skills[name]
                used[i], changed = true, true
                break
            end
        end
    end
    return changed
end

-- known = { [recipe ID] = true } for one profession, read from its window. The website keys a
-- character's recipes by the same ID, as a string.
-- known = { [recipe ID] = true } for the profession window just read. Those are known; any
-- recipe a gear plan wants from that profession that isn't in it is not known (the game's word).
function FromGame.Recipes(char, known, profession)
    local changed = false
    for id in pairs(known) do
        changed = Set(char.recipes, tostring(id), true) or changed
    end
    if profession then
        for _, recipe in ipairs(ns.Gear.WantedRecipes(ns.State.Get())) do
            if ns.Master.SKILLS[recipe.skill] == profession and not known[recipe.spell] then
                changed = Set(char.recipes, tostring(recipe.spell), false) or changed
            end
        end
    end
    return changed
end

-- items = { [item ID] = counts } for everything the character carries, banks or wears. A gear
-- piece the character has anywhere is ticked, in every one of their gear lists; a tick the player
-- made by hand is never removed.
function FromGame.Items(char, items)
    local changed = false
    local function Tick(list)
        for _, piece in ipairs(list.pieces) do
            if piece.k == "g" and piece.idType == "item" and items[piece.id] and not piece.have then
                piece.have, changed = true, true
            end
        end
    end
    Tick(char.gear)
    for _, list in ipairs(char.gearLists or {}) do Tick(list) end
    return changed
end

-- Enchants against what's worn (ADDON_DESIGN.md 12, step 8e). A worn item's link carries its
-- enchant's ID; the shipped tables say which ID each enchanting spell or enchant item puts on.
local INV_SLOT = { Head = 1, Neck = 2, Shoulders = 3, Chest = 5, Waist = 6, Legs = 7, Feet = 8, Wrist = 9, Hands = 10,
    ["Ring 1"] = 11, ["Ring 2"] = 12, ["Trinket 1"] = 13, ["Trinket 2"] = 14, Back = 15, ["Main Hand"] = 16,
    ["Off Hand"] = 17, Ranged = 18 }

-- The enchant ID a planned enchant puts on gear, or nil if we don't know it.
local function EnchantID(piece)
    local locations = ns.Locations
    if piece.idType == "spell" then return locations.ENCHANT_SPELLS[piece.id] end
    return locations.ENCHANT_ITEMS[piece.id]
end

-- How a planned enchant of gear list `list` stands against `worn` (facts.worn): "done" when it's
-- on the planned item, or on whatever is worn in a slot with no item planned; "other" when it's on
-- a different item than the one planned (a stand-in until the planned piece is got); nil when it
-- isn't worn at all.
function FromGame.EnchantState(list, piece, worn)
    if piece.k ~= "e" or not worn then return nil end
    local slot = worn[INV_SLOT[piece.slot]]
    local enchant = EnchantID(piece)
    if not (slot and enchant and slot.enchant == enchant) then return nil end
    for _, p in ipairs(list.pieces) do
        if p.k == "g" and p.slot == piece.slot then return p.id == slot.item and "done" or "other" end
    end
    return "done"
end

-- Ticks each planned enchant that's on the planned item (or in a slot with none planned), in every
-- gear list. Like items, a tick is never removed.
function FromGame.Enchants(char, worn)
    local changed = false
    local function Tick(list)
        for _, piece in ipairs(list.pieces) do
            if not piece.have and FromGame.EnchantState(list, piece, worn) == "done" then piece.have, changed = true, true end
        end
    end
    Tick(char.gear)
    for _, list in ipairs(char.gearLists or {}) do Tick(list) end
    return changed
end

-- Who a challenge can be credited to: not a character left out of Legacy, and only one who
-- could have earned it (that class, that craft, not hardcore for PvP).
local function Eligible(char, challenge)
    if char.noLegacy then return false end
    if challenge.cat == "pvp" then return not char.hc end
    if challenge.cat == "cls" then return challenge.id:match("^cls:(%a+):") == char.cls end
    if challenge.cat == "prof" then
        local craft = challenge.id:match("^prof:(%a+):")
        for _, prof in ipairs(Legacy.AllProfs(char)) do
            if prof.p == craft then return true end
        end
        return false
    end
    return true
end

-- done = { [challenge ID] = true }: the account's completed challenges, from the game. A done
-- challenge the plan doesn't already count is ticked on one character: the one who has it
-- planned, else the highest-level character who could have earned it, else the first in the
-- roster who could (ADDON_DESIGN.md 6.2).
function FromGame.Legacy(state, done)
    local account = Legacy.Account(state.chars)
    local existing = Characters.Existing()
    local changed = false
    for _, challenge in ipairs(Master.ALL) do
        local id = challenge.id
        local result = account.res[id]
        if done[id] and result.status ~= "done" then
            local credit = result.status == "plan" and result.credit
            if credit and not (Characters.Exists(credit) and Eligible(credit, challenge)) then credit = nil end
            if not credit then
                for _, char in ipairs(existing) do
                    if Eligible(char, challenge) and (not credit or char.level > credit.level) then credit = char end
                end
            end
            if credit then
                credit.t[id] = "done"
                changed = true
            end
        end
    end
    return changed
end

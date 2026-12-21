-- Game Plan -- Model/Characters.lua
-- Which characters exist (ADDON_DESIGN.md 4.2). A character exists once it has been logged into
-- with the addon installed; from then on it's linked to the plan by the game's character ID.
-- Plan characters that only the website knows are kept untouched but not shown in game.

local _, ns = ...
local State, Facts = ns.State, ns.Facts

local Characters = {}
ns.Characters = Characters

function Characters.Exists(char)
    return char.gp ~= nil and char.gp.guid ~= nil
end

-- Plan characters that exist in game, in roster order.
function Characters.Existing()
    local out = {}
    for _, char in ipairs(State.Get().chars) do
        if Characters.Exists(char) then out[#out + 1] = char end
    end
    return out
end

local function ByGuid(guid)
    for _, char in ipairs(State.Get().chars) do
        if char.gp and char.gp.guid == guid then return char end
    end
end

-- A plan character not yet linked to the game with this name (any capitalisation): first one
-- with the same surname, then one with no surname yet, then one whose name field holds both.
local function UnlinkedByName(name, surname)
    local first, last = strlower(name), strlower(surname or "")
    local full = last ~= "" and (first .. " " .. last) or first
    local matches = { {}, {}, {} }
    for _, char in ipairs(State.Get().chars) do
        if not Characters.Exists(char) then
            local n, s = strlower(char.name), strlower(char.surname or "")
            if n == first and s == last then table.insert(matches[1], char)
            elseif n == first and s == "" then table.insert(matches[2], char)
            elseif n == full and s == "" then table.insert(matches[3], char) end
        end
    end
    return matches[1][1] or matches[2][1] or matches[3][1]
end

-- Called with what the game says about the logged-in character:
-- info = { guid, name, surname, cls, race, faction, level }, with class and race as the website
-- names them. An empty surname (a client that doesn't give one) leaves the plan's alone.
-- Links or adds the plan character, and lets the game's facts override the plan (4.3). Returns
-- the character, and whether the plan changed (the caller announces it).
function Characters.Arrive(info)
    local state = State.Get()
    local char = ByGuid(info.guid) or UnlinkedByName(info.name, info.surname)
    local changed = false
    if not char then
        char = State.BlankChar()      -- as the website adds a character: goals at their defaults
        state.chars[#state.chars + 1] = char
        state.sel = state.sel or char.id
        changed = true
    end
    char.gp = char.gp or {}
    char.gp.lastSeen = time()
    for _, field in ipairs({ "name", "cls", "race", "faction" }) do
        if char[field] ~= info[field] then char[field], changed = info[field], true end
    end
    if info.surname and info.surname ~= "" then
        if char.surname ~= info.surname then char.surname, changed = info.surname, true end
        Facts.Set(info.guid, "surname", info.surname)
    end
    if char.gp.guid ~= info.guid then char.gp.guid, changed = info.guid, true end
    if info.level > char.level then char.level, changed = info.level, true end   -- raised only

    for _, field in ipairs({ "name", "cls", "race", "faction", "level" }) do
        Facts.Set(info.guid, field, info[field])
    end
    return char, changed
end

-- Whether any profile other than the one in use has a character linked to `guid`.
local function OtherProfileHas(guid)
    for name, plan in pairs(ns.db.profiles) do
        if name ~= ns.db.profile then
            for _, char in ipairs(plan.chars) do
                if char.gp and char.gp.guid == guid then return true end
            end
        end
    end
    return false
end

-- Removes a character from the plan, and its snapshot with it unless another profile uses it.
function Characters.Remove(id)
    local state = State.Get()
    for i, char in ipairs(state.chars) do
        if char.id == id then
            table.remove(state.chars, i)
            if Characters.Exists(char) and not OtherProfileHas(char.gp.guid) then Facts.Forget(char.gp.guid) end
            if state.sel == id then state.sel = state.chars[1] and state.chars[1].id end
            State.Changed("characters")
            return
        end
    end
end

-- Brings the plan in use up to date with everything the game has reported, for every character
-- ever logged in: after switching profile or starting fresh, every profile sees the same
-- characters with what the game knows about them.
function Characters.Replay()
    local guids = {}
    for guid, facts in pairs(ns.db.facts) do
        if facts.name and facts.cls then guids[#guids + 1] = guid end
    end
    table.sort(guids)
    for _, guid in ipairs(guids) do
        local facts = ns.db.facts[guid]
        local char = Characters.Arrive({ guid = guid, name = facts.name, surname = facts.surname or "", cls = facts.cls,
            race = facts.race or "", faction = facts.faction or "", level = facts.level or 0 })
        if facts.skills then ns.FromGame.Skills(char, facts.skills) end
        if facts.items then ns.FromGame.Items(char, facts.items) end
        for profession, known in pairs(facts.recipes or {}) do ns.FromGame.Recipes(char, known, profession) end
    end
    ns.FromGame.Legacy(State.Get(), ns.db.legacy.done or {})
end

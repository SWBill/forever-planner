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

-- A plan character not yet linked to the game, with this name (any capitalisation).
local function UnlinkedByName(name)
    name = strlower(name)
    for _, char in ipairs(State.Get().chars) do
        if not Characters.Exists(char) and strlower(char.name) == name then return char end
    end
end

-- Called with what the game says about the logged-in character:
-- info = { guid, name, cls, race, faction, level }, with class and race as the website names them.
-- Links or adds the plan character, and lets the game's facts override the plan (4.3). Returns
-- the character, and whether the plan changed (the caller announces it).
function Characters.Arrive(info)
    local state = State.Get()
    local char = ByGuid(info.guid) or UnlinkedByName(info.name)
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
    if char.gp.guid ~= info.guid then char.gp.guid, changed = info.guid, true end
    if info.level > char.level then char.level, changed = info.level, true end   -- raised only

    for _, field in ipairs({ "name", "cls", "race", "faction", "level" }) do
        Facts.Set(info.guid, field, info[field])
    end
    return char, changed
end

-- Removes a character from the plan, and its snapshot with it.
function Characters.Remove(id)
    local state = State.Get()
    for i, char in ipairs(state.chars) do
        if char.id == id then
            table.remove(state.chars, i)
            if Characters.Exists(char) then Facts.Forget(char.gp.guid) end
            if state.sel == id then state.sel = state.chars[1] and state.chars[1].id end
            State.Changed("characters")
            return
        end
    end
end

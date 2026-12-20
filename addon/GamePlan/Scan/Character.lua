-- Game Plan -- Scan/Character.lua
-- Who the logged-in character is, and their professions. Reads only; Scan/Schedule.lua stores it.

local _, ns = ...
local Master, Plain = ns.Master, ns.Util.Plain

ns.Scan = ns.Scan or {}
local CharacterScan = {}
ns.Scan.Character = CharacterScan

-- The game's class and race tokens, to the names the website uses.
local CLASS_BY_TOKEN = {}
for _, class in ipairs(Master.CLASSES) do CLASS_BY_TOKEN[strupper(class[1])] = class[1] end
local RACE_BY_TOKEN = { Human = "Human", Dwarf = "Dwarf", NightElf = "Night Elf", Gnome = "Gnome",
    Orc = "Orc", Scourge = "Undead", Tauren = "Tauren", Troll = "Troll" }

-- Forever gives every character a surname. Through client 1.60.1.69977 UnitName returned
-- "First Surname" as one string; from 1.60.1.70009 the surname is its second return, the slot
-- that was the realm (measured by AltStable on both builds). Both shapes give first, surname.
local function Names()
    local name, second = UnitName("player")
    name, second = Plain(name), Plain(second)
    if type(name) ~= "string" or name == "" then return nil end
    local first, rest = name:match("^(%S+)%s+(.+)$")
    if first then return first, rest end
    return name, type(second) == "string" and second or ""
end

-- { guid, name, surname, cls, race, faction, level }, or nil if the game can't say yet.
-- A race not listed above (Forever's own) is taken by the name the game shows.
function CharacterScan.Identity()
    local guid, level = Plain(UnitGUID("player")), Plain(UnitLevel("player"))
    local name, surname = Names()
    local _, classToken = UnitClass("player")
    local raceName, raceToken = UnitRace("player")
    local faction = Plain(UnitFactionGroup("player"))
    local cls = CLASS_BY_TOKEN[Plain(classToken)]
    if not (guid and name and level and cls) then return nil end
    return {
        guid = guid, name = name, surname = surname or "", cls = cls, level = level,
        race = RACE_BY_TOKEN[Plain(raceToken)] or Plain(raceName) or "",
        faction = (faction == "Horde" or faction == "Alliance") and faction or "",
    }
end

-- { [profession name] = skill } for every profession the character has, named as the website
-- names them (by skill line, so it doesn't depend on the game's language where the line is known).
-- GetProfessions() returns a gap (nil) for a profession the character doesn't have.
-- Also returns false if any of them couldn't be read (a secret value), so a partial read is
-- never stored over a good one.
local function ReadSkills(...)
    local skills, complete = {}, true
    local indices = { n = select("#", ...), ... }
    for i = 1, indices.n do
        local index = indices[i]
        if index then
            local name, _, skill, _, _, _, line = GetProfessionInfo(index)
            name = Master.SKILLS[Plain(line)] or Plain(name)
            skill = Plain(skill)
            if name and skill then skills[name] = skill else complete = false end
        end
    end
    return skills, complete
end

function CharacterScan.Skills()
    return ReadSkills(GetProfessions())
end

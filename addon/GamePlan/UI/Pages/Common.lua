-- Game Plan -- UI/Pages/Common.lua
-- What several pages need: the account's Legacy totals, how a character is named and shown, the
-- website's small checks, and which values the game has confirmed (and so are locked).

local _, ns = ...
local L, Master, Kit, State, Legacy = ns.L, ns.Master, ns.Kit, ns.State, ns.Legacy

local Pages = {}
ns.Pages = Pages

local RACE = {}
for _, race in ipairs(Master.RACES) do RACE[race[1]] = { faction = race[2], classes = race[3] } end
Pages.RACE = RACE

-- The account's Legacy totals: the website's account(), plus challenges the game says are done
-- that no character carries.
function Pages.Account()
    local state = State.Get()
    return Legacy.WithGame(Legacy.Account(state.chars), ns.db.legacy.done or {})
end

function Pages.Changed(what)
    State.Changed(what or "page")
end

-- num(): a whole number from typed text, kept between lo and hi; `default` if there isn't one.
function Pages.Num(text, lo, hi, default)
    local n = tonumber(tostring(text):match("^%s*(-?%d+)"))
    if not n then return default end
    return math.max(lo, math.min(hi, n))
end

function Pages.FullName(char)
    return char.surname ~= "" and (char.name .. " " .. char.surname) or char.name
end

-- The name in its class colour, with the class icon.
function Pages.Name(char, full)
    return Kit.ClassIcon(char.cls) .. Kit.ClassName(char.cls, full and Pages.FullName(char) or char.name)
end

function Pages.Level(char)
    return char.level > 0 and tostring(char.level) or "—"
end

-- factionOf(): the race's faction, or the character's own, or the account's.
function Pages.FactionOf(char)
    local race = RACE[char.race]
    if race and race.faction ~= "Both" then return race.faction end
    if char.faction ~= "" then return char.faction end
    return State.Get().account.faction
end

-- raceProblem(): why this race and class, or race and account faction, don't go together.
function Pages.RaceProblem(char)
    local race = RACE[char.race]
    if char.race == "" or not race then return "" end
    local playable = false
    for _, cls in ipairs(race.classes) do if cls == char.cls then playable = true end end
    if not playable then return L.RACE_CANT_BE:format(char.race, char.cls) end
    local faction = State.Get().account.faction
    if faction ~= "" and race.faction ~= "Both" and race.faction ~= faction then
        return L.RACE_WRONG_FACTION:format(char.race, race.faction, faction)
    end
    return ""
end

-- profText(): a profession slot as one line: "Mining > 300 · drop then Herbalism > 300", with
-- the game's arrow.
function Pages.ProfText(prof)
    if prof.p == "" then return Kit.Color("muted", "—") end
    local text = prof.p .. (prof.goal > 0 and Kit.Color("muted", " " .. Kit.ARROW .. prof.goal) or "")
    if not prof.drop then return text end
    local after = prof.after and prof.after.p ~= "" and prof.after
    return text .. Kit.Color("short", L.DROP_SUFFIX)
        .. (after and (L.THEN_PROF:format(after.p) .. (after.goal > 0 and Kit.Color("muted", " " .. Kit.ARROW .. after.goal) or ""))
            or Kit.Color("warn", L.NO_REPLACEMENT))
end

-- The points a character brings: "3 +2", or a dash for one ignored for Legacy.
function Pages.PointsText(account, char)
    if char.noLegacy then return Kit.Color("muted", "—") end
    local mine = Legacy.Contributions(account, char)
    return tostring(#mine.done) .. (#mine.plan > 0 and Kit.Color("plan", " +" .. #mine.plan) or "")
end

-- addChar(): a new character of the first class the account doesn't have yet.
function Pages.AddChar()
    local state, used = State.Get(), {}
    for _, char in ipairs(state.chars) do used[char.cls] = true end
    local cls = "Warrior"
    for _, class in ipairs(Master.CLASSES) do
        if not used[class[1]] then cls = class[1]; break end
    end
    local char = State.BlankChar()
    char.name, char.cls = L.NEW_CHARACTER:format(cls), cls
    state.chars[#state.chars + 1] = char
    state.sel = char.id
    Pages.Changed("characters")
    return char
end

function Pages.Selected()
    local state = State.Get()
    return state.sel and State.CharById(state.sel) or nil
end

-- Game-confirmed values -----------------------------------------------------------------------------

-- The game's snapshot for a character, if it has logged in with the addon.
function Pages.Facts(char)
    return char.gp and char.gp.guid and ns.Facts.Peek(char.gp.guid) or nil
end

-- True if the game has confirmed this field, so the plan can't change it. `field` is a plan field
-- (name, surname, cls, race, faction, level) or a profession name for its skill.
function Pages.Locked(char, field)
    local facts = Pages.Facts(char)
    if not facts then return false end
    if field == "name" or field == "surname" or field == "cls" or field == "race" or field == "level" then return facts[field] ~= nil end
    if field == "faction" then return facts.faction ~= nil end
    return facts.skills ~= nil and facts.skills[field] ~= nil
end

local function Ago(seconds)
    if seconds < 90 then return L.AGO_NOW end
    if seconds < 5400 then return L.AGO_MINUTES:format(math.floor(seconds / 60 + .5)) end
    if seconds < 129600 then return L.AGO_HOURS:format(math.floor(seconds / 3600 + .5)) end
    return L.AGO_DAYS:format(math.floor(seconds / 86400 + .5))
end

-- "From the game, 3 hours ago", for a locked field's label; empty if the game hasn't seen it.
function Pages.FromGame(char, field)
    local facts = Pages.Facts(char)
    local seen = facts and facts.seen[field == "faction" and "faction" or field]
    if not seen then
        seen = facts and facts.seen.skills
    end
    if not seen then return "" end
    return Kit.Color("muted", " · " .. L.FROM_GAME:format(Ago(time() - seen)))
end

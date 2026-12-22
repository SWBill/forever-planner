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

-- A page's own tabs (the card tabs, 8.0): the one picked last, remembered per page. subs is a
-- list of { key, ... }; returns the picked entry.
function Pages.Sub(page, subs)
    local key = ns.db.ui.sub[page]
    for _, sub in ipairs(subs) do if sub.key == key then return sub end end
    return subs[1]
end

function Pages.SetSub(page, key)
    ns.db.ui.sub[page] = key
    Pages.Changed("tab")
end

-- Which of a character's gear lists the Gear planner shows (ns.GearLists numbering: 0 is the
-- active one). Remembered for the session only; the planner opens on the active list.
local viewing = {}
function Pages.ViewedList(char)
    local n = viewing[char.id] or 0
    local list = ns.GearLists.Get(char, n)
    if not list then n, list = 0, char.gear end
    return list, n
end

function Pages.ViewList(char, n)
    viewing[char.id] = n
end

-- A gear list's name: its own, or "Main list" / "List 2" while it has none.
function Pages.ListName(list, n)
    if list.name ~= "" then return list.name end
    return n == 0 and L.LIST_MAIN or L.LIST_N:format(n + 1)
end

-- The account's other characters holding a copy of a gear item that isn't soulbound, so could be
-- sent: { { char, where = L.HELD_BAGS or L.HELD_BANK } }. Empty for a piece already had.
function Pages.HeldElsewhere(char, piece)
    local out = {}
    if piece.have or piece.k ~= "g" or piece.idType ~= "item" then return out end
    for _, other in ipairs(State.Get().chars) do
        local facts = other ~= char and Pages.Facts(other)
        local seen = facts and facts.items and facts.items[piece.id]
        if seen then
            if (seen.bagsFree or 0) > 0 then out[#out + 1] = { char = other, where = L.HELD_BAGS } end
            if (seen.bankFree or 0) > 0 then out[#out + 1] = { char = other, where = L.HELD_BANK } end
        end
    end
    return out
end

-- A planned enchant against what the character wears: "done", "other" (on a stand-in item) or nil.
function Pages.EnchantState(char, list, piece)
    local facts = Pages.Facts(char)
    return ns.FromGame.EnchantState(list, piece, facts and facts.worn)
end

-- Tooltip lines for a piece another character could send.
function Pages.AddHeldLines(tooltip, held)
    for _, h in ipairs(held) do
        tooltip:AddLine(L.HELD_BY:format(Kit.ClassName(h.char.cls, h.char.name), h.where), .9, .8, .5)
    end
end

-- Reputation standings -------------------------------------------------------------------------------

-- Classic standings: the lowest value of each (Hated .. Exalted), then the top of Exalted.
Pages.STANDING_FLOOR = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000, 42999 }
local STANDING_NAME = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
Pages.STANDING_COLOR = { { .8, .13, .13 }, { 1, 0, 0 }, { .93, .4, .13 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 1, .53 },
    { 0, 1, .8 }, { 0, 1, 1 } }

-- A standing's level (1-8) and how far into it: done of `need`.
function Pages.Standing(value)
    local floor = Pages.STANDING_FLOOR
    for level = 8, 1, -1 do
        if value >= floor[level] then return level, value - floor[level], floor[level + 1] - floor[level] end
    end
    return 1, 0, floor[2] - floor[1]
end

-- The game's word for a level, or the English one.
function Pages.StandingName(level)
    return rawget(_G, "FACTION_STANDING_LABEL" .. level) or STANDING_NAME[level]
end

-- Whether a character's reputation with `faction` reaches `standing` (a source's "Honored" and
-- the like): true or false, or nil when the game hasn't told us their reputations.
function Pages.HasStanding(char, faction, standing)
    local facts = Pages.Facts(char)
    if not (facts and facts.reps) then return nil end
    local value = facts.reps[faction] or 0          -- a faction not met yet is Neutral
    for level, name in ipairs(STANDING_NAME) do
        if name == standing or Pages.StandingName(level) == standing then return value >= Pages.STANDING_FLOOR[level] end
    end
    return nil
end

-- How many pieces a character still has to get.
function Pages.ToGet(char)
    local n = 0
    for _, piece in ipairs(char.gear.pieces or {}) do if not piece.have then n = n + 1 end end
    return n
end

-- The logged-in character's plan entry, if it's in the plan.
function Pages.Me()
    local guid = UnitGUID("player")
    for _, char in ipairs(State.Get().chars) do
        if char.gp and char.gp.guid == guid then return char end
    end
end

-- The class icon as a texture and its coordinates, for a header's ring.
function Pages.ClassTexture(cls)
    local coords = rawget(_G, "CLASS_ICON_TCOORDS")
    local t = coords and coords[(cls or ""):upper()]
    if not t then return ns.ICON, nil end
    return "Interface\\TargetingFrame\\UI-Classes-Circles", { t[1], t[2], t[3], t[4] }
end

-- A character's header (ADDON_DESIGN.md 8.0, 2): class icon, name in class colour, and the
-- line under it. chips and button are the page's own.
function Pages.CharHeader(char, line, chips, button)
    local icon, coords = Pages.ClassTexture(char.cls)
    local r, g, b = Kit.ClassRGB(char.cls)
    return { icon = icon, coords = coords, color = { r, g, b }, name = Pages.FullName(char),
        line = Kit.ClassName(char.cls, line), chips = chips, button = button }
end

-- The side list's entries for the characters (8.0, 1): value(char) gives the number on the right
-- and sub(char) the second line. `all` = { title, sub, value } adds the whole-account entry.
function Pages.CharEntries(value, sub, all)
    local entries = {}
    if all then
        entries[1] = { key = "all", title = all.title, color = "ffd100", sub = all.sub, value = all.value, edge = "ffd100", all = true }
    end
    for _, char in ipairs(State.Get().chars) do
        local r, g, b = Kit.ClassRGB(char.cls)
        entries[#entries + 1] = { key = char.id, title = Pages.FullName(char), color = { r, g, b }, edge = { r, g, b },
            sub = sub and sub(char) or (char.cls .. " · " .. L.LVL_N:format(Pages.Level(char))), value = value and value(char) or nil }
    end
    return entries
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

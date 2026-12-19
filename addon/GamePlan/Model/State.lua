-- Game Plan -- Model/State.lua
-- The plan, in exactly the website's shape (ADDON_DESIGN.md 4.1), and the website's rules for
-- cleaning it up. Each function is a port of the website function named in its comment, and the
-- parity tests run both on the same inputs. Keys inside the plan are strings, as in the website's
-- JSON, so a plan passes between the two unchanged.

local _, ns = ...
local Master = ns.Master

local State = {}
ns.State = State

local CLASS_NAMES, PRIMARY, SEC_STATES = {}, {}, {}
for _, class in ipairs(Master.CLASSES) do CLASS_NAMES[class[1]] = true end
for _, craft in ipairs(Master.CRAFT) do PRIMARY[craft[1]] = true end
for _, gather in ipairs(Master.GATHER) do PRIMARY[gather] = true end
for _, secondary in ipairs(Master.SEC_STATES) do SEC_STATES[secondary] = true end

-- JavaScript's idea of true, which the website's `!!x` and `x || y` rely on.
local function Truthy(value)
    return value ~= nil and value ~= false and value ~= 0 and value ~= ""
end

-- num(): parseInt, then clamped to low..high; anything that isn't a number gives the default.
local function Num(value, low, high, default)
    local n
    if type(value) == "number" then
        n = value >= 0 and math.floor(value) or math.ceil(value)
    elseif type(value) == "string" then
        n = tonumber(value:match("^%s*([+-]?%d+)") or "")
    end
    if not n then return default end
    return math.max(low, math.min(high, n))
end

-- String(x || "")
local function Text(value)
    if not Truthy(value) then return "" end
    return type(value) == "table" and "" or tostring(value)
end

-- JSON.parse(JSON.stringify(x)) for the plain tables a plan holds.
local function Copy(value)
    if type(value) ~= "table" then return value end
    local out = {}
    for key, inner in pairs(value) do out[key] = Copy(inner) end
    return out
end

-- uid(): "c" and seven letters or digits.
local ID_CHARS = "abcdefghijklmnopqrstuvwxyz0123456789"
function State.NewId()
    local id = { "c" }
    for i = 2, 8 do
        local n = math.random(1, #ID_CHARS)
        id[i] = ID_CHARS:sub(n, n)
    end
    return table.concat(id)
end

local function BlankAfter() return { p = "", skill = 0, goal = 300 } end
State.BlankAfter = BlankAfter
local function BlankProf() return { p = "", skill = 0, goal = 300, drop = false, after = BlankAfter() } end
local function BlankGear() return { link = "", src = "", pieces = {} } end

-- blankChar()
function State.BlankChar()
    return { id = State.NewId(), name = "New character", surname = "", cls = "Warrior", race = "",
        spec1 = "", spec2 = "", hc = false, faction = "", level = 0, levelGoal = 60,
        profs = { BlankProf(), BlankProf() }, firstAid = "", fishing = "", cooking = "",
        rank = 0, rankGoal = 0, t = {}, notes = "", gear = BlankGear(), recipes = {}, effort = {},
        noLegacy = false }
end

-- blankAccount()
function State.BlankAccount()
    return { name = "", faction = "", ruleset = "Normal", notes = "", zones = {}, recipeSkill = {},
        currencies = {}, effort = {} }
end

-- freshState()
function State.Fresh()
    return { v = 2, example = false, account = State.BlankAccount(), chars = {} }
end

-- normGear()
local function NormGear(gear)
    gear = type(gear) == "table" and gear or {}
    local out = { link = Text(gear.link), src = Text(gear.src), pieces = {} }
    if type(gear.pieces) == "table" then
        for _, piece in ipairs(gear.pieces) do
            if type(piece) == "table" and Truthy(piece.slot) and Truthy(piece.id) then
                out.pieces[#out.pieces + 1] = {
                    k = piece.k == "e" and "e" or "g",
                    slot = tostring(piece.slot),
                    idType = piece.idType == "spell" and "spell" or "item",
                    id = tonumber(piece.id) or 0,
                    src = Truthy(piece.src) and piece.src or { t = "other", raw = "" },
                    have = Truthy(piece.have),
                }
            end
        end
    end
    return out
end

local function NormProf(prof)
    prof = type(prof) == "table" and prof or {}
    local after = type(prof.after) == "table" and prof.after or {}
    return {
        p = PRIMARY[prof.p] and prof.p or "",
        skill = Num(prof.skill, 0, 300, 0),
        goal = Num(prof.goal, 0, 300, 0),
        drop = Truthy(prof.drop),
        after = {
            p = PRIMARY[after.p] and after.p or "",
            skill = Num(after.skill, 0, 300, 0),
            goal = Num(after.goal, 0, 300, 300),
        },
    }
end

-- normChar()
function State.NormChar(char)
    char = type(char) == "table" and char or {}
    local out = State.BlankChar()
    for key in pairs(out) do
        if char[key] ~= nil then out[key] = char[key] end
    end
    out.id = Truthy(char.id) and char.id or State.NewId()     -- a second ID, as the website does
    local profs = type(char.profs) == "table" and char.profs or {}
    out.profs = { NormProf(profs[1]), NormProf(profs[2]) }
    if not CLASS_NAMES[out.cls] then out.cls = "Warrior" end
    out.level = Num(out.level, 0, 60, 0)
    out.levelGoal = Num(out.levelGoal, 0, 60, 60)
    out.rank = Num(out.rank, 0, 14, 0)
    out.rankGoal = Num(out.rankGoal, 0, 14, 0)
    out.t = type(char.t) == "table" and Copy(char.t) or {}
    for _, secondary in ipairs(Master.SECONDARY) do
        if not SEC_STATES[out[secondary[1]]] then out[secondary[1]] = "" end
    end
    for _, key in ipairs({ "name", "surname", "race", "spec1", "spec2", "notes" }) do out[key] = Text(out[key]) end
    if out.faction ~= "Horde" and out.faction ~= "Alliance" then out.faction = "" end
    if out.name == "" then out.name = "Unnamed" end
    out.gear = NormGear(char.gear)
    out.noLegacy = Truthy(char.noLegacy)
    out.effort = {}
    if type(char.effort) == "table" then
        for key, tag in pairs(char.effort) do
            if tag == "q" or tag == "m" or tag == "b" or tag == "h" then out.effort[key] = tag end
        end
    end
    out.recipes = {}
    if type(char.recipes) == "table" then
        for key, known in pairs(char.recipes) do
            if known == true or known == false then out.recipes[key] = known end
        end
    end
    if type(char.gp) == "table" then out.gp = Copy(char.gp) end
    return out
end

-- normState(). Returns nil for something that isn't a plan at all.
function State.Normalize(data)
    if type(data) ~= "table" or type(data.chars) ~= "table" then return nil end
    local account = State.BlankAccount()
    if type(data.account) == "table" then
        for key, value in pairs(data.account) do account[key] = value end
    end
    for _, key in ipairs({ "zones", "recipeSkill", "currencies", "effort" }) do
        if type(account[key]) ~= "table" then account[key] = {} end
    end
    local chars, selected = {}, nil
    for i, char in ipairs(data.chars) do
        chars[i] = State.NormChar(char)
        if chars[i].id == data.sel then selected = data.sel end
    end
    return { v = 2, example = Truthy(data.example), account = account, chars = chars,
        sel = selected or (chars[1] and chars[1].id) }
end

-- The plan kept in saved data -----------------------------------------------------------------------

function State.Get()
    return ns.db.state
end

function State.CharById(id)
    for _, char in ipairs(ns.db.state.chars) do
        if char.id == id then return char end
    end
end

-- Announces a change to the plan. `what` says roughly what changed, for listeners that care.
function State.Changed(what)
    ns.Bus.Fire(ns.MSG.STATE_CHANGED, what)
end

ns.Bus.On("State", ns.MSG.READY, function()
    ns.db.state = State.Normalize(ns.db.state) or State.Fresh()
end)

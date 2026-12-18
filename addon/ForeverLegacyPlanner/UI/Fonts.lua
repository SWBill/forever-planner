-- Forever Legacy Planner -- UI/Fonts.lua
-- Font choice and text size.
--
-- Core rule (ADDON_DESIGN.md 8.4): text size is independent of the window's size. The window's
-- scale applies to its frames; every font is set at (chosen size / window scale), so on screen the
-- text is always the size the player chose. Row and button heights come from Fonts.Line(), never
-- from fixed numbers, so bigger text in a smaller window grows the rows instead of overflowing.

local _, ns = ...
local L = ns.L
local Fonts = {}
ns.Fonts = Fonts

local GAME_FALLBACK = "Fonts\\FRIZQT__.TTF"

-- Fonts that are always there: the web app's own two (bundled) and the game's four.
local BUILTIN = {
    { key = "flp:sourcesans", name = "Source Sans 3", file = "Fonts\\SourceSans3-Regular.ttf", group = "addon" },
    { key = "flp:sourcesans-semibold", name = "Source Sans 3 SemiBold", file = "Fonts\\SourceSans3-SemiBold.ttf", group = "addon" },
    { key = "flp:cinzel", name = "Cinzel", file = "Fonts\\Cinzel-Bold.ttf", group = "addon" },
    { key = "game:friz", name = "Friz Quadrata", path = "Fonts\\FRIZQT__.TTF", group = "game" },
    { key = "game:arialn", name = "Arial Narrow", path = "Fonts\\ARIALN.TTF", group = "game" },
    { key = "game:skurri", name = "Skurri", path = "Fonts\\skurri.ttf", group = "game" },
    { key = "game:morpheus", name = "Morpheus", path = "Fonts\\MORPHEUS.TTF", group = "game" },
}
for _, f in ipairs(BUILTIN) do
    if f.file then f.path = ns.MEDIA .. f.file end
end

-- Sizes relative to the web app's body text (15px), taken from its CSS (rem = 16px).
Fonts.ROLES = {
    body = { font = "body", mult = 1 },
    bold = { font = "bold", mult = 1 },
    small = { font = "body", mult = .85 },     -- .8rem
    note = { font = "body", mult = .91 },      -- .note .85rem
    label = { font = "bold", mult = .77 },     -- .label .72rem, upper case
    tab = { font = "bold", mult = 1 },
    button = { font = "bold", mult = 1 },
    h1 = { font = "heading", mult = 1.87 },    -- 1.75rem
    h2 = { font = "heading", mult = 1.17 },    -- 1.1rem
    h3 = { font = "heading", mult = 1.01 },    -- .95rem
    stat = { font = "heading", mult = 1.6 },   -- .stat .v 1.5rem
    big = { font = "heading", mult = 2.56 },   -- .big 2.4rem
    number = { font = "number", mult = 1 },
}

local function LSM()
    local stub = rawget(_G, "LibStub")
    if not stub then return nil end
    local ok, lib = pcall(stub, "LibSharedMedia-3.0", true)
    return ok and lib or nil
end

-- Share our two fonts with other addons that use LibSharedMedia.
function Fonts.Register()
    local lsm = LSM()
    if not lsm then return end
    for _, f in ipairs(BUILTIN) do
        if f.group == "addon" then pcall(lsm.Register, lsm, "font", f.name, f.path) end
    end
end

-- Every font the player can pick: { key, name, path, group }, addon and game fonts first.
function Fonts.List()
    local out, seen = {}, {}
    for _, f in ipairs(BUILTIN) do
        table.insert(out, f); seen[f.name] = true
    end
    local lsm = LSM()
    if lsm then
        local ok, names = pcall(lsm.List, lsm, "font")
        if ok and type(names) == "table" then
            local extra = {}
            for _, name in ipairs(names) do
                if not seen[name] then
                    local okp, path = pcall(lsm.Fetch, lsm, "font", name, true)
                    if okp and type(path) == "string" then
                        table.insert(extra, { key = "lsm:" .. name, name = name, path = path, group = "shared" })
                    end
                end
            end
            table.sort(extra, function(a, b) return a.name < b.name end)
            for _, f in ipairs(extra) do table.insert(out, f) end
        end
    end
    return out
end

function Fonts.Find(key)
    for _, f in ipairs(Fonts.List()) do
        if f.key == key then return f end
    end
end

function Fonts.GroupName(group)
    return group == "addon" and L.FONT_ADDON or group == "game" and L.FONT_GAME or L.FONT_SHARED
end

-- Path for a font slot ("body", "bold", "heading", "number")
local cache = {}
function Fonts.Path(slot)
    local fonts = ns.db.ui.fonts
    local key
    if slot == "bold" then
        key = fonts.body == "flp:sourcesans" and "flp:sourcesans-semibold" or fonts.body
    else
        key = fonts[slot] or fonts.body
    end
    if cache[key] then return cache[key] end
    local f = Fonts.Find(key)
    local path = f and f.path or GAME_FALLBACK
    cache[key] = path
    return path
end
function Fonts.ClearCache() wipe(cache) end

-- The window's scale, as a factor (1 = 100%)
function Fonts.Scale()
    return math.max(.5, math.min(1.5, (ns.db.ui.scale or 100) / 100))
end

-- Size of a role in the window's own units: shown on screen at the chosen size, whatever the scale.
function Fonts.Size(role)
    local r = Fonts.ROLES[role] or Fonts.ROLES.body
    return (ns.db.ui.textSize or 14) * r.mult / Fonts.Scale()
end

-- Height of one line of a role, in the window's units. Use this for every row, button and input.
function Fonts.Line(role)
    return math.ceil(Fonts.Size(role) * 1.35)
end

-- Sets a font string's font. Falls back to the game's font if a file can't be used (e.g. a font
-- added while the game was running, which the game only sees after a restart).
function Fonts.Apply(fs, role)
    local r = Fonts.ROLES[role] or Fonts.ROLES.body
    local size = Fonts.Size(role)
    local ok = fs:SetFont(Fonts.Path(r.font), size, "")
    if ok == false or not fs:GetFont() then
        fs:SetFont(GAME_FALLBACK, size, "")
    end
    fs.flpRole = role
end

-- One of the size presets, by name, for the Settings page.
Fonts.PRESETS = { { 12, "SIZE_SMALL" }, { 14, "SIZE_NORMAL" }, { 16, "SIZE_LARGE" }, { 18, "SIZE_XLARGE" } }
Fonts.MIN, Fonts.MAX = 10, 20

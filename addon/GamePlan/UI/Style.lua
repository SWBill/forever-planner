-- Game Plan -- UI/Style.lua
-- Our font objects, one per role. Every piece of text in the addon uses one, so changing a
-- font or the text size is a single update here (ADDON_DESIGN.md 8.3).

local _, ns = ...

local Style = {}
ns.Style = Style

-- Each role starts from a Blizzard font object, taking its font, size, colour and shadow.
-- `slot` says which of the player's three font choices applies to it.
local ROLES = {
    body = { base = "GameFontHighlight", slot = "body" },
    small = { base = "GameFontHighlightSmall", slot = "body" },
    note = { base = "GameFontDisable", slot = "body" },
    label = { base = "GameFontNormalSmall", slot = "body" },
    button = { base = "GameFontNormal", slot = "body" },
    -- Bottom tabs keep Blizzard's fixed-height tab art, so their text has a ceiling.
    tab = { base = "GameFontNormalSmall", slot = "body", max = 18 },
    heading = { base = "GameFontNormalLarge", slot = "heading" },
    title = { base = "GameFontNormalHuge", slot = "heading" },       -- a card header's big name
    number = { base = "GameFontHighlight", slot = "number" },
}

-- Text size and window size presets, in percent.
Style.TEXT_PRESETS = { { 90, "SIZE_SMALL" }, { 100, "SIZE_NORMAL" }, { 115, "SIZE_LARGE" }, { 130, "SIZE_XLARGE" } }
Style.TEXT_MIN, Style.TEXT_MAX = 80, 150
Style.WINDOW_MIN, Style.WINDOW_MAX = 60, 140

local fonts = {}        -- role -> our font object
local bases = {}        -- role -> { path, size, flags } of its Blizzard font, read once

local function SharedMedia()
    local libStub = rawget(_G, "LibStub")
    return libStub and libStub("LibSharedMedia-3.0", true)
end

-- The window's scale as a factor. Fonts are divided by it so text keeps its chosen size.
function Style.WindowScale()
    return ns.db.ui.scale / 100
end

local function FontPath(role)
    local choice = ns.db.ui.fonts[ROLES[role].slot]
    local media = choice and SharedMedia()
    return media and media:Fetch("font", choice, true) or bases[role][1]
end

-- Sets every font object to the current choices. Callers fire STYLE_CHANGED afterwards.
function Style.Apply()
    local factor = ns.db.ui.text / 100 / Style.WindowScale()
    for role, spec in pairs(ROLES) do
        local base = bases[role]
        local size = base[2] * factor
        if spec.max then size = math.min(size, spec.max) end
        fonts[role]:SetFont(FontPath(role), size, base[3])
    end
end

function Style.Font(role)
    return fonts[role]
end

-- Height of one line of text in a role, in the window's units. Anything holding text sizes
-- itself from this rather than a fixed number.
function Style.Line(role)
    local _, size = fonts[role]:GetFont()
    return math.ceil(size * 1.3)
end

-- Fonts the player can pick: the game's default first, then any from LibSharedMedia.
function Style.FontChoices()
    local choices = { { value = false, text = ns.L.FONT_DEFAULT } }
    local media = SharedMedia()
    if media then
        for _, name in ipairs(media:List("font")) do
            choices[#choices + 1] = { value = name, text = name }
        end
    end
    return choices
end

ns.Bus.On("Style", ns.MSG.READY, function()
    for role, spec in pairs(ROLES) do
        local base = _G[spec.base]
        bases[role] = { base:GetFont() }
        local font = CreateFont("GamePlanFont_" .. role)
        font:CopyFontObject(base)
        fonts[role] = font
    end
    Style.Apply()
end)

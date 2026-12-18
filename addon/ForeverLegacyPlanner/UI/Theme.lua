-- Forever Legacy Planner -- UI/Theme.lua
-- The web app's colours, under the same names as its CSS variables (index.html :root), so a colour
-- change is made in both places by name. Sizes in here are in the web app's pixels; Fonts.lua turns
-- text sizes into game units, and frame spacing uses these pixels directly (they scale with the window).

local _, ns = ...
local Theme = {}
ns.Theme = Theme

local function hex(h)
    return { tonumber(h:sub(2, 3), 16) / 255, tonumber(h:sub(4, 5), 16) / 255, tonumber(h:sub(6, 7), 16) / 255 }
end
Theme.hex = hex

-- :root in index.html
Theme.c = {
    bg = hex("#0e141b"), surface = hex("#16202a"), sunk = hex("#1d2834"), ink = hex("#e5ecf2"),
    muted = hex("#93a1b0"), line = hex("#2a3745"),
    accent = hex("#4ec2d3"), accentInk = hex("#06232a"), accentSoft = hex("#143840"),
    gold = hex("#ddb052"), goldSoft = hex("#3a2e15"),
    warn = hex("#ee8b6c"), warnSoft = hex("#3d2219"),
    ok = hex("#7fcf8c"), okSoft = hex("#183322"),
    badge = hex("#0a0f14"),
}

-- CLASSES in index.html
Theme.class = {
    Druid = hex("#ff7c0a"), Hunter = hex("#aad372"), Mage = hex("#3fc7eb"), Paladin = hex("#f48cba"),
    Priest = hex("#f2f2f2"), Rogue = hex("#fff468"), Shaman = hex("#0070dd"), Warlock = hex("#8788ee"),
    Warrior = hex("#c69b6d"),
}

-- color-mix(in srgb, a p%, b)
function Theme.Mix(a, b, p)
    return { a[1] * p + b[1] * (1 - p), a[2] * p + b[2] * (1 - p), a[3] * p + b[3] * (1 - p) }
end

-- Mixes the web app uses more than once
Theme.c.tabOn = Theme.Mix(Theme.c.ink, Theme.c.surface, .09)       -- .tab[aria-selected]
Theme.c.tabOnLine = Theme.Mix(Theme.c.ink, Theme.c.line, .16)

function Theme.Hex(c)
    return string.format("%02x%02x%02x", math.floor(c[1] * 255 + .5), math.floor(c[2] * 255 + .5), math.floor(c[3] * 255 + .5))
end
function Theme.Wrap(c, text)
    return "|cff" .. Theme.Hex(c) .. text .. "|r"
end

-- Web app sizes, in its pixels
Theme.radius = { panel = 12, tabs = 16, tab = 11, btn = 8, field = 8, small = 6, window = 16 }
Theme.pad = { panel = 18, gap = 18, small = 8 }

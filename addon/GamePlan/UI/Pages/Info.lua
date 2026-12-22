-- Game Plan -- UI/Pages/Info.lua
-- The Info tab (ADDON_DESIGN.md 12, step 8f): one page of three cards. Game Plan (version,
-- author, the CurseForge page), Report missing data (what to report, what to include, where),
-- and Regrowth, the guild the addon comes from, with its banner. Web addresses are copy boxes:
-- the game can't open a page.

local _, ns = ...
local L, Style, W, Kit, Parts = ns.L, ns.Style, ns.Widgets, ns.Kit, ns.Parts

local CURSEFORGE = "https://www.curseforge.com/wow/addons/game-plan-legacy-and-alt-planner"
local DISCORD = "https://discord.gg/regrowth"
local WEBSITE = "https://regrowth.gg/"
local BANNER = "Interface\\AddOns\\GamePlan\\Media\\Regrowth"
local GUILD_GREEN = { .2, 1, .6 }

local parts = {}


-- A label and a copy box on one line.
local function Link(frame, label, url)
    local link = { label = W.Text(frame, "label"), box = W.CopyBox(frame, url) }
    link.label:SetText(label)
    function link:Place(x, y, width)
        local labelWidth = 80
        self.label:ClearAllPoints()
        self.label:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(y + 5))
        self.label:Show()
        self.box:ClearAllPoints()
        self.box:SetPoint("TOPLEFT", frame, "TOPLEFT", x + labelWidth + self.box.inset, -y)
        self.box:SetSize(width - labelWidth - self.box.inset * 2, Style.Line("button") + 8)
        self.box:Show()
        return Style.Line("button") + 8
    end
    return link
end

local function Build(frame)
    parts.frame = frame
    -- Game Plan
    parts.aboutHead = Parts.Header(frame)
    parts.curse = Link(frame, L.CURSEFORGE, CURSEFORGE)
    parts.copyHint = W.Text(frame, "note")
    parts.copyHint:SetText(L.COPY_HINT)

    -- Report missing data
    parts.reportHead = Parts.Header(frame)
    parts.reportList = W.Text(frame, "body")
    parts.reportList:SetText(table.concat({ L.REPORT_ENCHANT, L.REPORT_LISTS, L.REPORT_WING,
        L.REPORT_LEGACY:format(Kit.Color("plan", "/gameplan legacy")) }, "\n"))
    parts.includeHead = Parts.SectionHead(frame)
    parts.includeHead:Set(L.REPORT_INCLUDE)
    parts.include = W.Text(frame, "body")
    parts.whereHead = Parts.SectionHead(frame)
    parts.whereHead:Set(L.REPORT_WHERE)
    parts.where = W.Text(frame, "body")
    parts.where:SetText(L.REPORT_WHERE_TEXT)

    -- Regrowth
    parts.guild = Parts.Box(frame, "box")
    parts.guild:SetAccent(unpack(GUILD_GREEN))
    parts.banner = frame:CreateTexture(nil, "ARTWORK")
    parts.banner:SetTexture(BANNER)
    parts.guildName = W.Text(frame, "title")
    parts.guildName:SetText(L.GUILD_NAME)
    parts.guildName:SetTextColor(unpack(GUILD_GREEN))
    parts.guildLine = W.Text(frame, "body")
    parts.guildLine:SetText(Kit.Color("ff5a4a", L.HORDE) .. Kit.Color("muted", " · ") .. Kit.Color("66ccff", L.EU)
        .. Kit.Color("muted", " · WoW Forever"))
    parts.discord = Link(frame, L.DISCORD, DISCORD)
    parts.website = Link(frame, L.WEBSITE, WEBSITE)
    parts.sections = {}
    for i, spec in ipairs({ { L.GUILD_ABOUT, L.GUILD_ABOUT_TEXT }, { L.GUILD_HISTORY, L.GUILD_HISTORY_TEXT },
            { L.GUILD_JOIN, L.GUILD_JOIN_TEXT } }) do
        local head = Parts.SectionHead(frame)
        head:Set(spec[1])
        local text = W.Text(frame, "body")
        text:SetText(spec[2])
        parts.sections[i] = { head = head, text = text }
    end
end

local function Refresh()
    local _, build = GetBuildInfo()
    local version = ns.VERSION or "?"
    parts.aboutHead:Set({ icon = ns.ICON, name = L.TITLE, line = Kit.Color("muted", L.SUBTITLE),
        chips = { L.VERSION_N:format(version), L.BY_AUTHOR } })
    parts.reportHead:Set({ icon = "Interface\\Icons\\INV_Letter_15", name = L.REPORT_TITLE,
        line = Kit.Color("muted", L.REPORT_LINE) })
    parts.include:SetText(L.REPORT_INCLUDE_TEXT:format(version, build or "?"))
end

-- Places `region` at x, y and returns its height at `width`.
local function Put(frame, region, x, y, width)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -y)
    region:Show()
    return W.Wrap(region, width)
end

local function LayoutAbout(frame, x, y, width)
    local inner = width - 24
    local cy = y + parts.aboutHead:Layout(x, y, width)
    cy = cy + parts.curse:Place(x + 12, cy + 4, inner) + 6
    cy = cy + Put(frame, parts.copyHint, x + 12 + 80, cy, inner - 80) + 12
    return cy - y
end

local function LayoutReport(frame, x, y, width)
    local inner, left = width - 24, x + 12
    local cy = y + parts.reportHead:Layout(x, y, width)
    cy = cy + Put(frame, parts.reportList, left, cy, inner) + 10
    cy = cy + parts.includeHead:Layout(left, cy, inner) + 4
    cy = cy + Put(frame, parts.include, left, cy, inner) + 10
    cy = cy + parts.whereHead:Layout(left, cy, inner) + 4
    cy = cy + Put(frame, parts.where, left, cy, inner) + 12
    return cy - y
end

local function LayoutGuild(frame, x, y, width)
    local inner, left = width - 24, x + 12
    local size = 72
    parts.banner:ClearAllPoints()
    parts.banner:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -(y + 10))
    parts.banner:SetSize(size, size)
    parts.banner:Show()
    -- Name and line beside the banner; the links beside them when there's room, else under.
    local tx = left + size + 14
    local textWidth = x + width - 12 - tx
    local wide = textWidth >= 520
    local nameWidth = wide and math.floor(textWidth * .45) or textWidth
    local cy = y + 12
    cy = cy + Put(frame, parts.guildName, tx, cy, nameWidth) + 2
    cy = cy + Put(frame, parts.guildLine, tx, cy, nameWidth) + 8
    local lx, ly, lw = tx, cy, textWidth
    if wide then lx, ly, lw = tx + nameWidth + 16, y + 12, textWidth - nameWidth - 16 end
    ly = ly + parts.discord:Place(lx, ly, lw) + 6
    ly = ly + parts.website:Place(lx, ly, lw) + 6
    cy = math.max(cy, ly, y + 10 + size + 10)
    -- About, history and joining: three columns, or one under another when narrow.
    local columns = inner >= 600 and 3 or 1
    local gap = 16
    local colWidth = math.floor((inner - (columns - 1) * gap) / columns)
    local rowTop, bottom = cy + 4, cy + 4
    for i, section in ipairs(parts.sections) do
        local col = (i - 1) % columns
        if col == 0 and i > 1 then rowTop = bottom + 10 end
        local sx = left + col * (colWidth + gap)
        local sy = rowTop + section.head:Layout(sx, rowTop, colWidth) + 4
        sy = sy + Put(frame, section.text, sx, sy, colWidth)
        bottom = math.max(bottom, sy)
    end
    return bottom + 12 - y
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local gap = 10
    local y = 8
    if inner >= 640 then
        local half = math.floor((inner - gap) / 2)
        local h = math.max(LayoutAbout(frame, 8, y, half), LayoutReport(frame, 8 + half + gap, y, half))
        parts.aboutHead:Frame(8, y, half, h)
        parts.reportHead:Frame(8 + half + gap, y, half, h)
        y = y + h + gap
    else
        local h = LayoutAbout(frame, 8, y, inner)
        parts.aboutHead:Frame(8, y, inner, h)
        y = y + h + gap
        h = LayoutReport(frame, 8, y, inner)
        parts.reportHead:Frame(8, y, inner, h)
        y = y + h + gap
    end
    local h = LayoutGuild(frame, 8, y, inner)
    parts.guild:Place(8, y, inner, h)
    return y + h + 8
end

ns.Window.AddPage("info", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

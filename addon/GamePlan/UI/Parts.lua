-- Game Plan -- UI/Parts.lua
-- The building blocks of the redesigned pages (ADDON_DESIGN.md 8.0): the raised side list, the
-- divider, the character-style header card, tabs nested in that card, underlined section tabs,
-- icon tiles, small boxes, section headings, count badges and the popup. Like the cards in
-- Kit, the drawn parts are textures on the page frame itself, placed by the page's Layout step.

local _, ns = ...
local Style, W, Kit = ns.Style, ns.Widgets, ns.Kit

local Parts = {}
ns.Parts = Parts

local WHITE = "Interface\\Buttons\\WHITE8X8"
local GOLD = { 1, .82, 0 }

local function Solid(texture, r, g, b, a)
    texture:SetTexture(WHITE)
    texture:SetVertexColor(r, g, b, a or 1)
    return texture
end

local function Put(region, parent, x, y, w, h)
    region:ClearAllPoints()
    region:SetPoint("TOPLEFT", parent, "TOPLEFT", x, -y)
    if w then region:SetSize(w, h) end
    region:Show()
end

-- A colour given as "rrggbb" or { r, g, b }, as r, g, b.
local function RGB(color)
    if type(color) == "table" then return color[1], color[2], color[3] end
    if type(color) == "string" then
        return tonumber(color:sub(1, 2), 16) / 255, tonumber(color:sub(3, 4), 16) / 255, tonumber(color:sub(5, 6), 16) / 255
    end
    return 1, 1, 1
end
Parts.RGB = RGB

-- A box: a flat fill and a thin edge, for the small cards inside a page ------------------------

-- style: "box" (a card in a grid), "deep" (the darker area under card tabs), "raised" (the side
-- list's panel: lighter, brighter top and left edges, a soft shadow below right).
function Parts.Box(parent, style)
    local box = { parent = parent, edges = {} }
    local raised = style == "raised"
    if raised then
        box.shadow = Solid(parent:CreateTexture(nil, "BACKGROUND", nil, -8), 0, 0, 0, .55)
    end
    box.fill = parent:CreateTexture(nil, "BACKGROUND", nil, raised and -6 or -7)
    box.fill:SetTexture(WHITE)
    if raised then
        box.fill:SetGradient("VERTICAL", CreateColor(.13, .11, .08, .97), CreateColor(.19, .16, .11, .97))
    elseif style == "deep" then
        box.fill:SetVertexColor(.06, .05, .04, .7)
    else
        box.fill:SetVertexColor(.13, .11, .08, .85)
    end
    local edge = raised and { .55, .45, .27, .9 } or { .45, .38, .24, .55 }
    for i = 1, 4 do box.edges[i] = Solid(parent:CreateTexture(nil, "BORDER", nil, raised and 4 or 3), unpack(edge)) end
    if raised then
        box.edges[1]:SetVertexColor(.79, .65, .35, .95)     -- top and left catch the light
        box.edges[3]:SetVertexColor(.66, .54, .31, .95)
    end
    -- An accent along the top edge (a class colour, gold), 2 pixels.
    box.accent = parent:CreateTexture(nil, "BORDER", nil, 5)
    box.accent:Hide()
    function box:SetAccent(r, g, b)
        if r then Solid(self.accent, r, g, b, 1) end
        self.hasAccent = r ~= nil
    end
    function box:Place(x, y, w, h)
        local p, e = self.parent, self.edges
        if self.shadow then Put(self.shadow, p, x + 4, y + 5, w + 1, h + 1) end
        Put(self.fill, p, x, y, w, h)
        Put(e[1], p, x, y, w, 1)
        Put(e[2], p, x, y + h - 1, w, 1)
        Put(e[3], p, x, y, 1, h)
        Put(e[4], p, x + w - 1, y, 1, h)
        if self.hasAccent then Put(self.accent, p, x, y, w, 2) else self.accent:Hide() end
    end
    function box:Hide()
        if self.shadow then self.shadow:Hide() end
        self.fill:Hide()
        self.accent:Hide()
        for _, t in ipairs(self.edges) do t:Hide() end
    end
    return box
end

-- A count badge: a small gold pill with a number -------------------------------------------------

-- solid: the gold pill for section headings; otherwise an outlined one for cards.
function Parts.Badge(parent, solid)
    local badge = { parent = parent, solid = solid }
    badge.bg = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    badge.text = W.Text(parent, "small")
    badge.text:SetJustifyH("CENTER")
    if solid then
        Solid(badge.bg, GOLD[1], GOLD[2], GOLD[3], 1)
        badge.text:SetTextColor(.1, .07, .03)
    else
        Solid(badge.bg, .45, .38, .24, .45)
        badge.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    end
    function badge:Set(text) self.text:SetText(text or "") end
    -- Places the badge with its left edge at x, centred on a line starting at y; returns its width.
    function badge:Place(x, y, lineHeight)
        local h = Style.Line("small")
        self.text:SetWidth(0)
        local w = math.ceil(self.text:GetStringWidth()) + 12
        local top = y + math.floor(((lineHeight or h) - h) / 2)
        Put(self.bg, self.parent, x, top, w, h)
        Put(self.text, self.parent, x, top + 1, w, h)
        return w
    end
    function badge:Hide() self.bg:Hide(); self.text:Hide() end
    return badge
end

-- The divider between a side list and the page beside it: gold, fading at both ends -----------

function Parts.Divider(parent)
    local d = { parent = parent }
    d.top = parent:CreateTexture(nil, "BORDER")
    d.top:SetTexture(WHITE)
    d.top:SetGradient("VERTICAL", CreateColor(.72, .58, .24, .7), CreateColor(.72, .58, .24, 0))
    d.bottom = parent:CreateTexture(nil, "BORDER")
    d.bottom:SetTexture(WHITE)
    d.bottom:SetGradient("VERTICAL", CreateColor(.72, .58, .24, 0), CreateColor(.72, .58, .24, .7))
    function d:Place(x, y, h)
        local half = math.floor(h / 2)
        Put(self.top, self.parent, x, y, 2, half)
        Put(self.bottom, self.parent, x, y + half, 2, h - half)
    end
    function d:Hide() self.top:Hide(); self.bottom:Hide() end
    return d
end

-- The raised side list ---------------------------------------------------------------------------

-- entries = { { key, title, color (title colour), sub, value, edge (left edge colour),
-- bar = { total, earned, planned }, all = true (a whole-account entry: a line under it) }, ... }
-- onPick(key) when an entry is clicked. Entries are buttons whose text is their title.
function Parts.SideList(parent, onPick)
    local list = { parent = parent, box = Parts.Box(parent, "raised") }
    list.heading = W.Text(parent, "label")
    list.count = W.Text(parent, "small")
    list.count:SetJustifyH("RIGHT")
    list.rule = Solid(parent:CreateTexture(nil, "BORDER", nil, 5), .45, .38, .24, .7)
    list.entries = Kit.Pool(function()
        local e = CreateFrame("Button", nil, parent)
        e.title = W.Text(e, "body")
        e:SetFontString(e.title)
        e.sub = W.Text(e, "small")
        e.value = W.Text(e, "small")
        e.value:SetJustifyH("RIGHT")
        e.bg = Solid(e:CreateTexture(nil, "BACKGROUND", nil, -5), .08, .07, .05, .9)
        e.bg:SetAllPoints()
        e.edge = e:CreateTexture(nil, "BORDER")
        e.edge:SetPoint("TOPLEFT")
        e.edge:SetPoint("BOTTOMLEFT")
        e.edge:SetWidth(3)
        e.lit = Solid(e:CreateTexture(nil, "BACKGROUND", nil, -4), .55, .43, .16, .55)
        e.lit:SetAllPoints()
        e.hover = Solid(e:CreateTexture(nil, "BACKGROUND", nil, -3), 1, 1, 1, .05)
        e.hover:SetAllPoints()
        e.hover:Hide()
        e.line = Solid(e:CreateTexture(nil, "BORDER"), .45, .38, .24, .8)
        e.bar = Kit.Track(e)
        e:SetScript("OnEnter", function(self) self.hover:Show() end)
        e:SetScript("OnLeave", function(self) self.hover:Hide() end)
        e:SetScript("OnClick", function(self) onPick(self.key) end)
        return e
    end)

    function list:Set(heading, count, entries, selected)
        self.heading:SetText(heading)
        self.count:SetText(count or "")
        self.specs = entries
        for i, spec in ipairs(entries) do
            local e = self.entries:Get(i)
            e.key = spec.key
            e:SetText(spec.title)
            e.title:SetTextColor(RGB(spec.color or "ffffff"))
            e.sub:SetText(spec.sub or "")
            e.value:SetText(spec.value or "")
            Solid(e.edge, RGB(spec.edge or "6b5630"))
            e.lit:SetShown(spec.key == selected)
            if spec.bar then e.bar:Set(spec.bar[1], spec.bar[2], spec.bar[3]) end
            e:Show()
        end
        self.entries:HideFrom(#entries + 1)
    end

    -- Places the list at x, y, `width` wide; returns its height.
    function list:Layout(x, y, width)
        local pad, inner = 8, width - 16
        local p = self.parent
        local line = Style.Line("label")
        Put(self.heading, p, x + pad, y + pad, inner - 30, line)
        Put(self.count, p, x + pad, y + pad, inner, line)
        Put(self.rule, p, x + pad, y + pad + line + 3, inner, 1)
        local cy = y + pad + line + 10
        for i, spec in ipairs(self.specs) do
            local e = self.entries.items[i]
            e.value:SetWidth(0)
            local valueWidth = (spec.value or "") ~= "" and math.ceil(e.value:GetStringWidth()) + 6 or 0
            e.title:ClearAllPoints()
            e.title:SetPoint("TOPLEFT", e, "TOPLEFT", 9, -5)
            local h = W.Wrap(e.title, inner - 15 - valueWidth)
            e.value:ClearAllPoints()
            e.value:SetPoint("TOPRIGHT", e, "TOPRIGHT", -6, -6)
            if (spec.sub or "") ~= "" then
                e.sub:ClearAllPoints()
                e.sub:SetPoint("TOPLEFT", e.title, "BOTTOMLEFT", 0, -1)
                e.sub:Show()
                h = h + 1 + W.Wrap(e.sub, inner - 15)
            else
                e.sub:Hide()
            end
            if spec.bar then
                e.bar.frame:ClearAllPoints()
                e.bar.frame:SetPoint("TOPLEFT", e, "TOPLEFT", 9, -(h + 9))
                e.bar:Layout(inner - 18, 4)
                e.bar.frame:Show()
                h = h + 8
            else
                e.bar.frame:Hide()
            end
            Put(e, p, x + pad, cy, inner, h + 10)
            cy = cy + h + 10 + 4
            if spec.all then
                e.line:ClearAllPoints()
                e.line:SetPoint("TOPLEFT", e, "BOTTOMLEFT", -3, -3)
                e.line:SetSize(inner + 3, 1)
                e.line:Show()
                cy = cy + 5
            else
                e.line:Hide()
            end
        end
        local height = cy - y + pad - 4
        self.box:Place(x, y, width, height)
        return height
    end

    function list:Hide()
        self.box:Hide()
        for _, r in ipairs({ self.heading, self.count, self.rule }) do r:Hide() end
        self.entries:HideFrom(1)
    end
    return list
end

-- Places a side list at the left of a page from `top`; returns the right side's left edge and
-- width, the list's bottom, and where the divider goes (Divider:Place(dividerX, top, height)).
function Parts.SideLayout(list, width, top)
    local listWidth = math.max(160, math.min(220, math.floor((width - 16) * .26)))
    local listBottom = top + list:Layout(8, top, listWidth)
    local left = 8 + listWidth + 26
    return left, width - left - 8, listBottom, 8 + listWidth + 12, listWidth
end

-- The header card, shaped like the character card ----------------------------------------------

-- spec = { icon = texture, coords = { l, r, t, b }, color = { r, g, b } (accent, name),
-- name, line (with its own colour codes), chips = { text, ... }, button = { text, onClick } or
-- control (a frame of the page's, sized by it, put in the top right corner instead),
-- bar = { total, earned, planned, caption } }
local MIN_TEXT = 200      -- the narrowest the header's name and line may get beside its button

function Parts.Header(parent)
    local h = { parent = parent, box = Parts.Box(parent, "box") }
    h.ring = parent:CreateTexture(nil, "ARTWORK", nil, 1)
    h.ring:SetTexture(WHITE)
    h.ring:SetVertexColor(.72, .58, .24, 1)
    h.icon = parent:CreateTexture(nil, "ARTWORK", nil, 2)
    if parent.CreateMaskTexture then
        h.ringMask = parent:CreateMaskTexture()
        h.ringMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        h.ring:AddMaskTexture(h.ringMask)
        h.iconMask = parent:CreateMaskTexture()
        h.iconMask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        h.icon:AddMaskTexture(h.iconMask)
    end
    h.name = W.Text(parent, "title")
    h.line = W.Text(parent, "body")
    h.chips = Kit.Pool(function()
        local chip = { bg = Solid(parent:CreateTexture(nil, "ARTWORK"), .04, .03, .02, .85),
            edge = Solid(parent:CreateTexture(nil, "ARTWORK", nil, -1), .45, .38, .24, .9), text = W.Text(parent, "small") }
        function chip:Hide() self.bg:Hide(); self.edge:Hide(); self.text:Hide() end
        return chip
    end)
    h.button = W.Button(parent, "", function() if h.spec.button then h.spec.button.onClick() end end)
    h.bar = Kit.Track(parent)
    h.caption = W.Text(parent, "small")

    function h:Set(spec)
        self.spec = spec
        self.icon:SetTexture(spec.icon)
        if spec.coords then self.icon:SetTexCoord(unpack(spec.coords)) else self.icon:SetTexCoord(.08, .92, .08, .92) end
        local r, g, b = RGB(spec.color or GOLD)
        self.box:SetAccent(r, g, b)
        self.name:SetText(spec.name or "")
        self.name:SetTextColor(r, g, b)
        self.line:SetText(spec.line or "")
        for i, text in ipairs(spec.chips or {}) do
            local chip = self.chips:Get(i)
            chip.text:SetText(text)
        end
        self.chips:HideFrom(#(spec.chips or {}) + 1)
        if spec.button then self.button:SetText(spec.button.text) end
        if spec.bar then
            self.bar:Set(spec.bar[1], spec.bar[2], spec.bar[3])
            self.caption:SetText(spec.bar[4] or "")
        end
    end

    -- Lays the header out at x, y, `width` wide; returns its height. The box around it is drawn
    -- by Frame once the card's full height (header, tabs, content) is known.
    function h:Layout(x, y, width)
        local p, spec = self.parent, self.spec
        local size = Style.Line("title") * 2
        Put(self.ring, p, x + 10, y + 10, size + 4, size + 4)
        Put(self.icon, p, x + 12, y + 12, size, size)
        if self.ringMask then
            Put(self.ringMask, p, x + 10, y + 10, size + 4, size + 4)
            Put(self.iconMask, p, x + 12, y + 12, size, size)
        end
        local tx = x + size + 26
        local right = x + width - 10
        local buttonWidth = 0
        if spec.button then W.FitButton(self.button, 80) end
        local corner = spec.button and self.button or spec.control
        -- The corner button goes under the text when beside it would squeeze the name.
        local under = corner and (right - tx - corner:GetWidth() - 10) < MIN_TEXT
        if corner and not under then
            buttonWidth = corner:GetWidth() + 10
            corner:ClearAllPoints()
            corner:SetPoint("TOPRIGHT", p, "TOPLEFT", right, -(y + 10))
            corner:Show()
        end
        if not spec.button then self.button:Hide() end
        local textWidth = right - tx - buttonWidth
        local cy = y + 10
        Put(self.name, p, tx, cy)
        cy = cy + W.Wrap(self.name, textWidth) + 2
        if (spec.line or "") ~= "" then
            Put(self.line, p, tx, cy)
            cy = cy + W.Wrap(self.line, textWidth) + 6
        else
            self.line:Hide()
        end
        local chipH, cx = Style.Line("small") + 6, tx
        for i in ipairs(spec.chips or {}) do
            local chip = self.chips.items[i]
            chip.text:SetWidth(0)
            local w = math.ceil(chip.text:GetStringWidth()) + 14
            if cx > tx and cx + w > right then cx, cy = tx, cy + chipH + 4 end
            Put(chip.edge, p, cx, cy, w, chipH)
            Put(chip.bg, p, cx + 1, cy + 1, w - 2, chipH - 2)
            Put(chip.text, p, cx + 7, cy + 3)
            cx = cx + w + 6
        end
        if spec.chips and #spec.chips > 0 then cy = cy + chipH + 4 end
        if spec.bar then
            self.caption:SetWidth(0)
            local captionWidth = math.ceil(self.caption:GetStringWidth()) + 10
            local barWidth = math.max(60, right - tx - captionWidth)
            self.bar.frame:ClearAllPoints()
            self.bar.frame:SetPoint("TOPLEFT", p, "TOPLEFT", tx, -(cy + 3))
            self.bar:Layout(barWidth, 10)
            self.bar.frame:Show()
            Put(self.caption, p, tx + barWidth + 10, cy + 1)
            cy = cy + 18
        else
            self.bar.frame:Hide()
            self.caption:Hide()
        end
        if under then
            corner:ClearAllPoints()
            corner:SetPoint("TOPLEFT", p, "TOPLEFT", tx, -(cy + 2))
            corner:Show()
            cy = cy + corner:GetHeight() + 6
        end
        return math.max(cy, y + size + 14) - y + 6
    end

    -- Draws the card's box: x, y, `width` wide, `height` tall (header and everything under it).
    function h:Frame(x, y, width, height) self.box:Place(x, y, width, height) end

    function h:Hide()
        self.box:Hide()
        for _, r in ipairs({ self.ring, self.icon, self.name, self.line, self.button, self.caption }) do r:Hide() end
        self.bar.frame:Hide()
        self.chips:HideFrom(1)
    end
    return h
end

-- Tabs nested in a card, under its header (Blizzard's top-tab look) ---------------------------

-- items = { { key, label, count }, ... }; onSelect(key). A button can sit at the right end.
function Parts.CardTabs(parent, onSelect)
    local tabs = { parent = parent }
    tabs.base = Solid(parent:CreateTexture(nil, "BORDER", nil, 4), .42, .34, .19, 1)
    tabs.pool = Kit.Pool(function()
        local t = CreateFrame("Button", nil, parent)
        t.text = W.Text(t, "button")
        t:SetFontString(t.text)
        t.count = W.Text(t, "small")
        t.fill = Solid(t:CreateTexture(nil, "BACKGROUND"), .12, .1, .07, 1)
        t.fill:SetAllPoints()
        t.edges = {}
        for i = 1, 3 do t.edges[i] = Solid(t:CreateTexture(nil, "BORDER"), .3, .25, .15, 1) end
        t.edges[1]:SetPoint("TOPLEFT"); t.edges[1]:SetPoint("TOPRIGHT"); t.edges[1]:SetHeight(1)
        t.edges[2]:SetPoint("TOPLEFT"); t.edges[2]:SetPoint("BOTTOMLEFT"); t.edges[2]:SetWidth(1)
        t.edges[3]:SetPoint("TOPRIGHT"); t.edges[3]:SetPoint("BOTTOMRIGHT"); t.edges[3]:SetWidth(1)
        t:SetScript("OnClick", function(self) onSelect(self.key) end)
        return t
    end)
    function tabs:Set(items, selected)
        self.items = items
        for i, item in ipairs(items) do
            local t = self.pool:Get(i)
            t.key = item.key
            t:SetText(item.label)
            t.count:SetText(item.count and tostring(item.count) or "")
            local on = item.key == selected
            t.text:SetTextColor(on and 1 or GOLD[1], on and 1 or GOLD[2], on and 1 or GOLD[3])
            t.fill:SetVertexColor(on and .17 or .1, on and .13 or .08, on and .08 or .06, 1)
            for _, edge in ipairs(t.edges) do edge:SetVertexColor(on and .42 or .3, on and .34 or .25, on and .19 or .15, 1) end
            t:SetAlpha(on and 1 or .75)
            t.on = on
            t:Show()
        end
        self.pool:HideFrom(#items + 1)
    end
    -- Places the tabs from x along y, the base line `width` long; returns the height used.
    function tabs:Layout(x, y, width)
        local h, cx = Style.Line("button") + 10, x + 10
        for i, item in ipairs(self.items) do
            local t = self.pool.items[i]
            t.text:SetWidth(0)
            t.count:SetWidth(0)
            local countWidth = (item.count and math.ceil(t.count:GetStringWidth()) + 6) or 0
            local w = math.ceil(t.text:GetStringWidth()) + 24 + countWidth
            t.text:ClearAllPoints()
            t.text:SetPoint("LEFT", t, "LEFT", 12, 0)
            t.count:ClearAllPoints()
            t.count:SetPoint("LEFT", t.text, "RIGHT", 6, 0)
            Put(t, self.parent, cx, y + (t.on and 0 or 2), w, h - (t.on and 0 or 2))
            cx = cx + w + 3
        end
        Put(self.base, self.parent, x, y + h - 1, width, 1)
        return h
    end
    function tabs:Hide() self.base:Hide(); self.pool:HideFrom(1) end
    return tabs
end

-- Underlined section tabs, with count badges ------------------------------------------------------

-- items = { { key, label, count, color = { r, g, b } or "rrggbb" }, ... }; onSelect(key).
function Parts.SectionTabs(parent, onSelect)
    local st = { parent = parent }
    st.base = Solid(parent:CreateTexture(nil, "BORDER"), .3, .25, .15, 1)
    st.pool = Kit.Pool(function()
        local t = CreateFrame("Button", nil, parent)
        t.text = W.Text(t, "body")
        t:SetFontString(t.text)
        t.badge = Parts.Badge(t)
        t.under = Solid(t:CreateTexture(nil, "ARTWORK"), GOLD[1], GOLD[2], GOLD[3], 1)
        t:SetScript("OnClick", function(self) onSelect(self.key) end)
        return t
    end)
    function st:Set(items, selected)
        self.items = items
        for i, item in ipairs(items) do
            local t = self.pool:Get(i)
            t.key = item.key
            t:SetText(item.label)
            t.text:SetTextColor(RGB(item.color or "c8b890"))
            t.badge:Set(item.count ~= nil and tostring(item.count) or nil)
            t.on = item.key == selected
            t:Show()
        end
        self.pool:HideFrom(#items + 1)
    end
    -- Places the tabs from x along y, wrapping within `width`; returns the height used.
    function st:Layout(x, y, width)
        local line = Style.Line("body") + 8
        local cx, cy = x, y
        for i, item in ipairs(self.items) do
            local t = self.pool.items[i]
            t.text:SetWidth(0)
            local textWidth = math.ceil(t.text:GetStringWidth())
            local w = textWidth + 20
            if item.count ~= nil then w = w + 8 + (math.ceil(t.badge.text:GetStringWidth()) + 12) end
            if cx > x and cx + w > x + width then cx, cy = x, cy + line + 2 end
            Put(t, self.parent, cx, cy, w, line)
            Put(t.text, t, 10, 4)
            if item.count ~= nil then t.badge:Place(10 + textWidth + 6, 4, Style.Line("body")) else t.badge:Hide() end
            t.under:SetShown(t.on)
            if t.on then Put(t.under, t, 0, line - 2, w, 2) end
            cx = cx + w
        end
        Put(self.base, self.parent, x, cy + line, width, 1)
        return cy + line + 1 - y
    end
    function st:Hide() self.base:Hide(); self.pool:HideFrom(1) end
    return st
end

-- Section headings: gold capitals, a count badge, totals on the right, a rule -------------------

function Parts.SectionHead(parent)
    local s = { parent = parent }
    s.title = W.Text(parent, "label")
    s.badge = Parts.Badge(parent, true)
    s.note = W.Text(parent, "small")
    s.note:SetJustifyH("RIGHT")
    s.rule = Solid(parent:CreateTexture(nil, "BORDER"), .42, .34, .19, 1)
    function s:Set(title, count, note)
        self.title:SetText(title:upper())
        self.badge:Set(count ~= nil and tostring(count) or nil)
        self.hasBadge = count ~= nil
        self.note:SetText(note or "")
    end
    function s:Layout(x, y, width)
        local line = Style.Line("label")
        Put(self.title, self.parent, x, y)
        self.title:SetWidth(0)
        local tw = math.ceil(self.title:GetStringWidth())
        local bw = self.hasBadge and self.badge:Place(x + tw + 8, y, line) or 0
        if not self.hasBadge then self.badge:Hide() end
        Put(self.note, self.parent, x + tw + bw + 16, y + 1, width - tw - bw - 16, line)
        Put(self.rule, self.parent, x, y + line + 4, width, 1)
        return line + 5
    end
    function s:Hide() for _, r in ipairs({ self.title, self.note, self.rule }) do r:Hide() end; self.badge:Hide() end
    return s
end

-- Icon tiles -------------------------------------------------------------------------------------

local QUALITY = { [0] = { .62, .62, .62 }, [1] = { 1, 1, 1 }, [2] = { .12, 1, 0 }, [3] = { 0, .44, .87 },
    [4] = { .64, .21, .93 }, [5] = { 1, .5, 0 }, [6] = { .9, .8, .5 } }
local TICK = "Interface\\RAIDFRAME\\ReadyCheck-Ready"
local HELD = "Interface\\Icons\\INV_Misc_Bag_08"
local CLEAR = "Interface\\Buttons\\UI-GroupLoot-Pass-Up"

-- Equipment slot names the game's empty-slot art goes by.
local SLOT_ART = { Head = "HeadSlot", Neck = "NeckSlot", Shoulders = "ShoulderSlot", Back = "BackSlot", Chest = "ChestSlot",
    Wrist = "WristSlot", Hands = "HandsSlot", Waist = "WaistSlot", Legs = "LegsSlot", Feet = "FeetSlot",
    ["Ring 1"] = "Finger0Slot", ["Ring 2"] = "Finger1Slot", ["Trinket 1"] = "Trinket0Slot", ["Trinket 2"] = "Trinket1Slot",
    ["Main Hand"] = "MainHandSlot", ["Off Hand"] = "SecondaryHandSlot", Ranged = "RangedSlot", Ammo = "AmmoSlot" }

local function EmptyArt(slot)
    local info = rawget(_G, "GetInventorySlotInfo")
    local name = SLOT_ART[slot]
    if info and name then
        local ok, _, texture = pcall(info, name)
        if ok and texture then return texture end
    end
    return "Interface\\PaperDoll\\UI-Backpack-EmptySlot"
end

-- A tile's icon for an item or spell, from the game.
function Parts.IconFor(idType, id)
    if idType == "spell" then
        local spell = rawget(_G, "C_Spell")
        return spell and spell.GetSpellTexture and spell.GetSpellTexture(id) or 134400
    end
    local item = rawget(_G, "C_Item")
    return item and item.GetItemIconByID and item.GetItemIconByID(id) or 134400
end

function Parts.QualityOf(id)
    local item = rawget(_G, "C_Item")
    return item and item.GetItemQualityByID and item.GetItemQualityByID(id) or 1
end

-- A pool of tiles. onClick(data, mouseButton) for a filled tile; onEmpty(data) for an empty
-- socket; onClear(data) for a filled tile's ✕ (only shown where spec.canClear).
-- spec = { slot (label above), icon, quality, round (a spell), empty (the slot, for its art),
-- ticked, partial (an enchant on a stand-in item), held (another character has one to send), detail (text below), tooltip =
-- function(GameTooltip), data, canClear }
function Parts.Tiles(parent, handlers)
    handlers = handlers or {}
    local SIZE = 36
    local pool = Kit.Pool(function()
        local t = CreateFrame("Button", nil, parent)
        t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        t.slot = W.Text(t, "small")
        t.slot:SetJustifyH("CENTER")
        t.slot:SetWordWrap(false)
        t.detail = W.Text(t, "small")
        t.detail:SetJustifyH("CENTER")
        t.detail:SetJustifyV("TOP")
        t.detail:SetWordWrap(false)
        t.icon = t:CreateTexture(nil, "ARTWORK")
        t.edges = {}
        for i = 1, 4 do t.edges[i] = t:CreateTexture(nil, "OVERLAY") ; t.edges[i]:SetTexture(WHITE) end
        if t.CreateMaskTexture then
            t.mask = t:CreateMaskTexture()
            t.mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask")
        end
        t.glow = Solid(t:CreateTexture(nil, "OVERLAY", nil, 2), 1, .82, 0, .25)
        t.glow:Hide()
        t.tick = t:CreateTexture(nil, "OVERLAY", nil, 3)
        t.tick:SetTexture(TICK)
        -- Held by another of the account's characters: a small bag in the top left corner.
        t.held = t:CreateTexture(nil, "OVERLAY", nil, 3)
        t.held:SetTexture(HELD)
        t.held:SetTexCoord(.08, .92, .08, .92)
        t.clear = CreateFrame("Button", nil, t)
        t.clear:SetNormalTexture(CLEAR)
        t.clear:SetSize(16, 16)
        t.clear:Hide()
        t.clear:SetScript("OnClick", function() if handlers.onClear then handlers.onClear(t.data) end end)
        t.clear:SetScript("OnLeave", function(self) if not t:IsMouseOver() then self:Hide() end end)
        t:SetScript("OnEnter", function(self)
            self.glow:Show()
            if self.canClear then self.clear:Show() end
            if self.tooltip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                self.tooltip(GameTooltip)
                GameTooltip:Show()
            end
        end)
        t:SetScript("OnLeave", function(self)
            self.glow:Hide()
            if not self.clear:IsMouseOver() then self.clear:Hide() end
            if self.tooltip then GameTooltip:Hide() end
        end)
        t:SetScript("OnClick", function(self, button)
            if self.empty then
                if handlers.onEmpty and button ~= "RightButton" then handlers.onEmpty(self.data) end
            elseif handlers.onClick then
                handlers.onClick(self.data, button)
            end
        end)
        return t
    end)

    function pool:Fill(i, spec)
        local t = self:Get(i)
        t.data, t.tooltip, t.canClear, t.empty = spec.data, spec.tooltip, spec.canClear, spec.empty ~= nil
        t.slot:SetText(spec.slot or "")
        t.detail:SetText(spec.detail or "")
        if spec.empty then
            t.icon:SetTexture(EmptyArt(spec.empty))
            t.icon:SetTexCoord(0, 1, 0, 1)
            t.icon:SetDesaturated(true)
            t.icon:SetAlpha(.55)
        else
            t.icon:SetTexture(spec.icon)
            t.icon:SetTexCoord(.08, .92, .08, .92)
            t.icon:SetDesaturated(false)
            t.icon:SetAlpha(1)
        end
        if t.mask then
            if spec.round and not t.masked then t.icon:AddMaskTexture(t.mask); t.masked = true end
        end
        local r, g, b
        if spec.empty then r, g, b = .3, .25, .15
        elseif spec.round then r, g, b = .62, .54, .36
        else r, g, b = unpack(QUALITY[spec.quality or 1] or QUALITY[1]) end
        for _, edge in ipairs(t.edges) do edge:SetVertexColor(r, g, b, spec.round and 0 or 1) end
        t.round = spec.round
        -- An amber tick: the enchant is there, on a stand-in item.
        t.tick:SetShown(spec.ticked == true or spec.partial == true)
        t.tick:SetDesaturated(spec.partial == true and not spec.ticked)
        if spec.partial and not spec.ticked then t.tick:SetVertexColor(1, .72, .2) else t.tick:SetVertexColor(1, 1, 1) end
        t.held:SetShown(spec.held == true and spec.ticked ~= true)
        t:Show()
        return t
    end

    -- Each tile is this wide, with this many lines of detail under the icon.
    pool.width, pool.lines = 58, 1
    function pool:Height()
        return Style.Line("small") + 3 + SIZE + 4 + Style.Line("small") * self.lines
    end

    -- Places tile i with its top-left at x, y.
    function pool:Place(i, x, y)
        local t = self.items[i]
        local w = self.width
        Put(t, parent, x, y, w, self:Height())
        Put(t.slot, t, 0, 0, w, Style.Line("small"))
        local iy = Style.Line("small") + 3
        local ix = math.floor((w - SIZE) / 2)
        Put(t.icon, t, ix, iy, SIZE, SIZE)
        if t.mask then Put(t.mask, t, ix, iy, SIZE, SIZE) end
        local e = t.edges
        Put(e[1], t, ix - 1, iy - 1, SIZE + 2, 1)
        Put(e[2], t, ix - 1, iy + SIZE, SIZE + 2, 1)
        Put(e[3], t, ix - 1, iy - 1, 1, SIZE + 2)
        Put(e[4], t, ix + SIZE, iy - 1, 1, SIZE + 2)
        Put(t.glow, t, ix, iy, SIZE, SIZE)
        t.glow:Hide()
        if t.tick:IsShown() then Put(t.tick, t, ix + SIZE - 11, iy + SIZE - 11, 16, 16) end
        if t.held:IsShown() then Put(t.held, t, ix - 4, iy - 4, 15, 15) end
        t.clear:ClearAllPoints()
        t.clear:SetPoint("TOPLEFT", t, "TOPLEFT", ix + SIZE - 9, -(iy - 7))
        Put(t.detail, t, -4, iy + SIZE + 4, w + 8, Style.Line("small") * self.lines)
    end

    -- Places tiles first..last left to right from x, y within `width`; returns the height used.
    function pool:Flow(first, last, x, y, width)
        if last < first then return 0 end
        local gap, h = 6, self:Height()
        local perLine = math.max(1, math.floor((width + gap) / (self.width + gap)))
        local cx, cy = x, y
        for i = first, last do
            local n = i - first
            if n > 0 and n % perLine == 0 then cx, cy = x, cy + h + 8 end
            self:Place(i, cx, cy)
            cx = cx + self.width + gap
        end
        return cy + h - y
    end
    return pool
end

-- The popup: a dialog over the window, for adding and importing ------------------------------------

local popups = {}

-- One popup per use (the Add piece form, the import). popup.content is the frame its controls
-- live on; open with popup:Open(title), lay out with popup:Layout(height) after placing them.
function Parts.Popup(window, key, width)
    if popups[key] then return popups[key] end
    local popup = { width = width or 380 }
    local holder = CreateFrame("Frame", nil, window)
    holder:SetAllPoints()
    holder:SetFrameLevel(window:GetFrameLevel() + 40)
    holder:EnableMouse(true)       -- clicks on the dim don't reach the page under it
    local dim = Solid(holder:CreateTexture(nil, "BACKGROUND"), 0, 0, 0, .55)
    dim:SetAllPoints()
    local dialog = CreateFrame("Frame", nil, holder)
    dialog:SetPoint("TOP", holder, "TOP", 0, -90)
    dialog:EnableMouse(true)
    popup.box = Parts.Box(dialog, "box")
    popup.box.fill:SetVertexColor(.12, .1, .07, .98)
    popup.box:SetAccent(GOLD[1], GOLD[2], GOLD[3])
    popup.band = Solid(dialog:CreateTexture(nil, "BACKGROUND", nil, -5), .17, .13, .08, 1)
    popup.title = W.Text(dialog, "heading")
    popup.close = CreateFrame("Button", nil, dialog, "UIPanelCloseButton")
    popup.close:SetPoint("TOPRIGHT", dialog, "TOPRIGHT", 2, 2)
    popup.close:SetScript("OnClick", function() popup:Close() end)
    popup.content = CreateFrame("Frame", nil, dialog)
    popup.holder, popup.dialog = holder, dialog
    holder:Hide()

    function popup:Open(title)
        self.title:SetText(title)
        holder:Show()
        if self.onOpen then self.onOpen() end
    end
    function popup:Close()
        holder:Hide()
        if self.onClose then self.onClose() end
    end
    function popup:IsOpen() return holder:IsShown() end
    -- The width inside the dialog, for laying out its content.
    function popup:Inside() return self.width - 24 end
    -- Sizes the dialog around content `height` tall.
    function popup:Layout(height)
        local head = Style.Line("heading") + 14
        dialog:SetSize(self.width, head + height + 24)
        Put(self.title, dialog, 12, 8)
        Put(self.band, dialog, 1, 1, self.width - 2, head - 2)
        self.content:ClearAllPoints()
        self.content:SetPoint("TOPLEFT", dialog, "TOPLEFT", 12, -(head + 12))
        self.content:SetSize(self:Inside(), height)
        self.box:Place(0, 0, self.width, head + height + 24)
    end
    popups[key] = popup
    return popup
end

-- An Undo bar: what was just done, and a button to take it back, for a few seconds -------------------

function Parts.Undo(parent)
    local u = { parent = parent, box = Parts.Box(parent, "box") }
    u.box.fill:SetVertexColor(.11, .17, .09, .9)
    u.text = W.Text(parent, "body")
    u.button = W.Button(parent, ns.L.UNDO, function()
        if u.undo then u.undo() end
        u:Clear()
    end)
    -- Shows `text` with an Undo button for a few seconds; undo() takes the change back.
    function u:Set(text, undo)
        self.message, self.undo, self.till = text, undo, GetTime() + 6
        self.text:SetText(Kit.Color("done", text))
        C_Timer.After(6, function() ns.Pages.Changed("undo") end)
    end
    function u:Clear()
        self.message, self.undo = nil, nil
        ns.Pages.Changed("undo")
    end
    function u:Active() return self.message ~= nil and GetTime() < self.till end
    function u:Layout(x, y, width)
        W.FitButton(self.button, 60)
        local h = self.button:GetHeight() + 8
        self.box:Place(x, y, width, h)
        Put(self.text, self.parent, x + 10, y + math.floor((h - Style.Line("body")) / 2))
        self.button:ClearAllPoints()
        self.button:SetPoint("TOPRIGHT", self.parent, "TOPLEFT", x + width - 6, -(y + 4))
        self.button:Show()
        return h
    end
    function u:Hide() self.box:Hide(); self.text:Hide(); self.button:Hide() end
    return u
end

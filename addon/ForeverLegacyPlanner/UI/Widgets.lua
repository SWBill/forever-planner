-- Forever Legacy Planner -- UI/Widgets.lua
-- The web app's building blocks, drawn from flat textures: rounded boxes, text, buttons, segmented
-- controls, check boxes, dropdowns, sliders, panels, fields and a scroll area.
--
-- Sizes: spacing, radii and borders are the web app's pixels and scale with the window. Anything
-- that holds text takes its height from Fonts.Line(), so it follows the text size, not the window.

local _, ns = ...
local L = ns.L
local Theme, Fonts = ns.Theme, ns.Fonts
local C = Theme.c
local W = {}
ns.W = W

-- Rounded box -------------------------------------------------------------------------------------
-- Nine textures cut from Media/Round<r>.tga (filled) or Media/Edge<r>.tga (one-pixel outline).
local RADII = { 6, 8, 12, 16 }
local function NearestRadius(r)
    local best = RADII[1]
    for _, v in ipairs(RADII) do
        if math.abs(v - r) < math.abs(best - r) then best = v end
    end
    return best
end

local function Nine(f, r, edge, layer, sublevel)
    local file = NearestRadius(r)
    local path = ns.MEDIA .. (edge and "Edge" or "Round") .. file .. ".tga"
    local t = file / 64
    local set = { parts = {} }
    local function T(l, rr, tp, b)
        local x = f:CreateTexture(nil, layer, nil, sublevel)
        x:SetTexture(path)
        x:SetTexCoord(l, rr, tp, b)
        table.insert(set.parts, x)
        return x
    end
    local tl, tr = T(0, t, 0, t), T(1 - t, 1, 0, t)
    local bl, br = T(0, t, 1 - t, 1), T(1 - t, 1, 1 - t, 1)
    for _, c in ipairs({ tl, tr, bl, br }) do c:SetSize(r, r) end
    tl:SetPoint("TOPLEFT"); tr:SetPoint("TOPRIGHT"); bl:SetPoint("BOTTOMLEFT"); br:SetPoint("BOTTOMRIGHT")
    local top = T(t, 1 - t, 0, t)
    top:SetPoint("TOPLEFT", tl, "TOPRIGHT"); top:SetPoint("BOTTOMRIGHT", tr, "BOTTOMLEFT")
    local bottom = T(t, 1 - t, 1 - t, 1)
    bottom:SetPoint("TOPLEFT", bl, "TOPRIGHT"); bottom:SetPoint("BOTTOMRIGHT", br, "BOTTOMLEFT")
    local left = T(0, t, t, 1 - t)
    left:SetPoint("TOPLEFT", tl, "BOTTOMLEFT"); left:SetPoint("BOTTOMRIGHT", bl, "TOPRIGHT")
    local right = T(1 - t, 1, t, 1 - t)
    right:SetPoint("TOPLEFT", tr, "BOTTOMLEFT"); right:SetPoint("BOTTOMRIGHT", br, "TOPRIGHT")
    local mid = T(t, 1 - t, t, 1 - t)
    mid:SetPoint("TOPLEFT", tl, "BOTTOMRIGHT"); mid:SetPoint("BOTTOMRIGHT", br, "TOPLEFT")
    function set:SetColor(c, a)
        for _, x in ipairs(self.parts) do
            if c then x:SetVertexColor(c[1], c[2], c[3], a or 1); x:Show() else x:Hide() end
        end
    end
    return set
end
W.Nine = Nine

-- A frame with a rounded fill and an optional one-pixel border.
-- opts: radius, fill (colour or nil), fillAlpha, edge (colour or nil), edgeAlpha, frameType, template
function W.Box(parent, opts)
    opts = opts or {}
    local f = CreateFrame(opts.frameType or "Frame", nil, parent, opts.template)
    local r = opts.radius or Theme.radius.panel
    f.fill = Nine(f, r, false, "BACKGROUND", 0)
    f.edge = Nine(f, r, true, "BORDER", 0)
    function f:SetFill(c, a) self.fill:SetColor(c, a) end
    function f:SetEdge(c, a) self.edge:SetColor(c, a) end
    f:SetFill(opts.fill, opts.fillAlpha)
    f:SetEdge(opts.edge, opts.edgeAlpha)
    return f
end

-- Text --------------------------------------------------------------------------------------------
-- opts: color, width (wraps to it), justify ("LEFT"), upper (true for .label), shadow
function W.Text(parent, role, text, opts)
    opts = opts or {}
    local fs = parent:CreateFontString(nil, "OVERLAY")
    Fonts.Apply(fs, role or "body")
    local col = opts.color or (role == "label" and C.muted) or ((role == "note" or role == "small") and C.muted) or C.ink
    fs:SetTextColor(col[1], col[2], col[3], opts.alpha or 1)
    fs:SetJustifyH(opts.justify or "LEFT")
    fs:SetJustifyV("TOP")
    if opts.shadow then
        fs:SetShadowColor(0, 0, 0, .8); fs:SetShadowOffset(0, -1)
    end
    text = text or ""
    if role == "label" or opts.upper then text = string.upper(text) end
    if opts.width then
        fs:SetWidth(opts.width)
        fs:SetWordWrap(true)
        fs:SetNonSpaceWrap(true)
    else
        fs:SetWordWrap(false)
    end
    fs:SetText(text)
    return fs
end

-- Height a font string needs (wrapped if it has a width)
function W.TextHeight(fs)
    local h = fs:GetStringHeight() or 0
    local line = Fonts.Line(fs.flpRole or "body")
    if h < line then h = line end
    return math.ceil(h)
end

function W.TextWidth(fs)
    return math.ceil(fs:GetStringWidth() or 0)
end

-- Tooltip on hover
function W.Tooltip(f, title, ...)
    local lines = { ... }
    f:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(title, 1, 1, 1)
        for _, l in ipairs(lines) do GameTooltip:AddLine(l, C.muted[1], C.muted[2], C.muted[3], true) end
        GameTooltip:Show()
    end)
    f:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-- Buttons -----------------------------------------------------------------------------------------
-- .btn, .btn.primary, .btn.ghost, .btn.danger, .btn.warnbtn, .btn.small
local VARIANTS = {
    default = { fill = C.surface, edge = C.line, text = C.ink },
    primary = { fill = C.accent, edge = C.accent, text = C.accentInk },
    ghost = { fill = nil, edge = C.line, text = C.ink },
    danger = { fill = C.surface, edge = C.warn, text = C.warn },
    gold = { fill = C.surface, edge = C.gold, text = C.gold },
}

-- opts: variant, small, width, onClick, disabled, confirm (needs a second click within 4 seconds)
function W.Button(parent, text, opts)
    opts = opts or {}
    local v = VARIANTS[opts.variant or "default"] or VARIANTS.default
    local b = W.Box(parent, { frameType = "Button", radius = Theme.radius.btn, fill = v.fill, edge = v.edge })
    local padX, padY = opts.small and 10 or 14, opts.small and 5 or 8
    local role = opts.small and "small" or "button"
    b.label = W.Text(b, role, text, { color = v.text, justify = "CENTER" })
    b.label:SetPoint("CENTER")
    local w = opts.width or (W.TextWidth(b.label) + padX * 2)
    b:SetSize(w, Fonts.Line(role) + padY * 2)
    b.hover = b:CreateTexture(nil, "ARTWORK")
    b.hover:SetPoint("TOPLEFT", 1, -1); b.hover:SetPoint("BOTTOMRIGHT", -1, 1)
    b.hover:SetColorTexture(C.ink[1], C.ink[2], C.ink[3], .06)
    b.hover:Hide()
    b:SetScript("OnEnter", function(self) if self:IsEnabled() then self.hover:Show() end end)
    b:SetScript("OnLeave", function(self) self.hover:Hide() end)
    local armed = 0
    b:SetScript("OnClick", function(self)
        if opts.confirm then
            if GetTime() - armed > 4 then
                armed = GetTime()
                self.label:SetText(L.CLICK_AGAIN)
                C_Timer.After(4, function() if self.label then self.label:SetText(text) end end)
                return
            end
            armed = 0
            self.label:SetText(text)
        end
        if opts.onClick then opts.onClick(self) end
    end)
    if opts.disabled then
        b:Disable(); b:SetAlpha(.45)
    end
    return b
end

-- Small square icon button (.icon): close, settings
function W.IconButton(parent, file, opts)
    opts = opts or {}
    local size = opts.size or 28
    local b = W.Box(parent, { frameType = "Button", radius = Theme.radius.small, fill = opts.plain and nil or C.surface, edge = opts.plain and nil or C.line })
    b:SetSize(size, size)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetTexture(ns.MEDIA .. file)
    b.icon:SetSize(size * .6, size * .6)
    b.icon:SetPoint("CENTER")
    b.icon:SetVertexColor(C.muted[1], C.muted[2], C.muted[3])
    b:SetScript("OnEnter", function(self) self.icon:SetVertexColor(C.ink[1], C.ink[2], C.ink[3]); self:SetFill(C.sunk) end)
    b:SetScript("OnLeave", function(self) self.icon:SetVertexColor(C.muted[1], C.muted[2], C.muted[3]); self:SetFill(not opts.plain and C.surface or nil) end)
    b:SetScript("OnClick", function(self) if opts.onClick then opts.onClick(self) end end)
    if opts.tooltip then W.Tooltip(b, opts.tooltip) end
    return b
end

-- Segmented control (.seg) --------------------------------------------------------------------------
-- items = { { value, text, kind } }, kind = "p" (plan), "d" (done), "n" (neutral), "i" (ignore); default "n"
function W.Seg(parent, items, value, onChange)
    local f = W.Box(parent, { radius = Theme.radius.btn, edge = C.line })
    local role = "small"
    local h = Fonts.Line(role) + 10
    local x = 0
    f.buttons = {}
    for i, it in ipairs(items) do
        local b = CreateFrame("Button", nil, f)
        local bg = b:CreateTexture(nil, "BACKGROUND", nil, 1)
        bg:SetAllPoints()
        b.bg = bg
        local fs = W.Text(b, role, it.text, { justify = "CENTER" })
        fs:SetPoint("CENTER")
        b.text = fs
        local w = W.TextWidth(fs) + 20
        b:SetSize(w, h)
        b:SetPoint("TOPLEFT", x, 0)
        if i > 1 then
            local sep = f:CreateTexture(nil, "BORDER")
            sep:SetColorTexture(C.line[1], C.line[2], C.line[3])
            sep:SetPoint("TOPLEFT", x, -1); sep:SetSize(1, h - 2)
        end
        x = x + w
        b:SetScript("OnClick", function()
            if onChange then onChange(it.value) end
        end)
        f.buttons[i] = { button = b, item = it }
    end
    f:SetSize(x, h)
    function f:SetValue(val)
        for _, e in ipairs(self.buttons) do
            local on = e.item.value == val
            local kind = e.item.kind or "n"
            local fill, ink = nil, C.muted
            if on then
                if kind == "p" then fill, ink = C.accentSoft, C.accent
                elseif kind == "d" then fill, ink = C.ink, C.bg
                elseif kind == "i" then fill, ink = C.warnSoft, C.warn
                else fill, ink = C.sunk, C.ink end
            end
            if fill then e.button.bg:SetColorTexture(fill[1], fill[2], fill[3]); e.button.bg:Show() else e.button.bg:Hide() end
            e.button.text:SetTextColor(ink[1], ink[2], ink[3])
        end
    end
    f:SetValue(value)
    return f
end

-- Check box (.check) --------------------------------------------------------------------------------
function W.Check(parent, text, checked, onChange)
    local f = CreateFrame("Button", nil, parent)
    local line = Fonts.Line("body")
    local size = math.max(14, math.floor(line * .8))
    local box = W.Box(f, { radius = 6, fill = C.bg, edge = C.line })
    box:SetSize(size, size)
    box:SetPoint("LEFT", 0, 0)
    local tick = box:CreateTexture(nil, "ARTWORK")
    tick:SetTexture(ns.MEDIA .. "Check.tga")
    tick:SetPoint("CENTER"); tick:SetSize(size * .85, size * .85)
    tick:SetVertexColor(C.accentInk[1], C.accentInk[2], C.accentInk[3])
    local fs = W.Text(f, "body", text)
    fs:SetPoint("LEFT", box, "RIGHT", 8, 0)
    f:SetSize(size + 8 + W.TextWidth(fs), line)
    local state = checked and true or false
    local function Draw()
        if state then box:SetFill(C.accent); box:SetEdge(C.accent); tick:Show()
        else box:SetFill(C.bg); box:SetEdge(C.line); tick:Hide() end
    end
    Draw()
    f:SetScript("OnClick", function()
        state = not state
        Draw()
        if onChange then onChange(state) end
    end)
    function f:SetChecked(v) state = v and true or false; Draw() end
    return f
end

-- Dropdown ----------------------------------------------------------------------------------------
-- One shared pop-up list. items = { { value, text, path (font to draw it in), group (heading) } }
local menu, catcher
local MENU_ROWS = 12

local function CloseMenu()
    if menu then menu:Hide() end
    if catcher then catcher:Hide() end
end
W.CloseMenu = CloseMenu

local function BuildMenu()
    catcher = CreateFrame("Button", nil, UIParent)
    catcher:SetAllPoints(UIParent)
    catcher:SetFrameStrata("FULLSCREEN_DIALOG")
    catcher:SetScript("OnClick", CloseMenu)
    catcher:Hide()
    menu = W.Box(UIParent, { radius = Theme.radius.btn, fill = C.surface, edge = C.line })
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetFrameLevel(catcher:GetFrameLevel() + 10)
    menu:SetClampedToScreen(true)
    menu:EnableMouseWheel(true)
    menu:EnableMouse(true)
    menu.rows = {}
    menu:Hide()
end

local function DrawMenu()
    local list, offset = menu.list, menu.offset
    local rowH = menu.rowH
    for i = 1, MENU_ROWS do
        local row = menu.rows[i]
        local e = list[offset + i]
        if e then
            row:Show()
            if e.heading then
                Fonts.Apply(row.text, "label")
                row.text:SetText(string.upper(e.heading))
                row.text:SetTextColor(C.muted[1], C.muted[2], C.muted[3])
                row.value = nil
            else
                local size = Fonts.Size("body")
                local ok = e.path and row.text:SetFont(e.path, size, "")
                if not ok then Fonts.Apply(row.text, "body") end
                row.text:SetText(e.text)
                local on = e.value == menu.value
                local col = on and C.accent or C.ink
                row.text:SetTextColor(col[1], col[2], col[3])
                row.value = e.value
            end
        else
            row:Hide()
        end
    end
    local shown = math.min(MENU_ROWS, #list)
    menu:SetHeight(shown * rowH + 8)
end

local function OpenMenu(anchor, items, value, onPick)
    if not menu then BuildMenu() end
    local scale = anchor:GetEffectiveScale() / UIParent:GetEffectiveScale()
    menu:SetScale(scale)
    catcher:Show()
    -- flatten with group headings
    local list, group = {}, nil
    for _, it in ipairs(items) do
        if it.group and it.group ~= group then
            group = it.group
            table.insert(list, { heading = it.groupName or it.group })
        end
        table.insert(list, it)
    end
    menu.list, menu.value, menu.onPick = list, value, onPick
    menu.rowH = Fonts.Line("body") + 8
    local width = anchor:GetWidth()
    menu:SetWidth(width)
    for i = 1, MENU_ROWS do
        local row = menu.rows[i]
        if not row then
            row = CreateFrame("Button", nil, menu)
            row.hl = row:CreateTexture(nil, "BACKGROUND", nil, 2)
            row.hl:SetAllPoints(); row.hl:SetColorTexture(C.sunk[1], C.sunk[2], C.sunk[3]); row.hl:Hide()
            row.text = row:CreateFontString(nil, "OVERLAY")
            Fonts.Apply(row.text, "body")
            row.text:SetPoint("LEFT", 10, 0); row.text:SetPoint("RIGHT", -10, 0)
            row.text:SetJustifyH("LEFT"); row.text:SetWordWrap(false)
            row:SetScript("OnEnter", function(self) if self.value ~= nil then self.hl:Show() end end)
            row:SetScript("OnLeave", function(self) self.hl:Hide() end)
            row:SetScript("OnClick", function(self)
                if self.value == nil then return end
                local pick = menu.onPick
                CloseMenu()
                if pick then pick(self.value) end
            end)
            menu.rows[i] = row
        end
        row:SetHeight(menu.rowH)
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", 1, -4 - (i - 1) * menu.rowH)
        row:SetPoint("RIGHT", -1, 0)
    end
    -- start with the picked value in view
    menu.offset = 0
    for i, e in ipairs(list) do
        if e.value == value then menu.offset = math.max(0, math.min(i - 3, #list - MENU_ROWS)) end
    end
    menu:SetScript("OnMouseWheel", function(_, delta)
        menu.offset = math.max(0, math.min(menu.offset - delta * 3, #list - MENU_ROWS))
        DrawMenu()
    end)
    menu:ClearAllPoints()
    menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
    DrawMenu()
    menu:Show()
end

-- A field-style button (.field select) that opens the list.
-- opts: width, items, value, onChange, fontPreview (draw the closed button in the picked item's font)
function W.Dropdown(parent, opts)
    local b = W.Box(parent, { frameType = "Button", radius = Theme.radius.field, fill = C.bg, edge = C.line })
    local line = Fonts.Line("body")
    b:SetSize(opts.width or 220, line + 16)
    b.text = W.Text(b, "body", "")
    b.text:SetPoint("LEFT", 10, 0); b.text:SetPoint("RIGHT", -28, 0)
    local chev = b:CreateTexture(nil, "ARTWORK")
    chev:SetTexture(ns.MEDIA .. "Chevron.tga")
    local cs = math.floor(line * .6)
    chev:SetSize(cs, cs); chev:SetPoint("RIGHT", -10, 0)
    chev:SetVertexColor(C.muted[1], C.muted[2], C.muted[3])
    local value = opts.value
    function b:SetValue(v)
        value = v
        local label = ""
        for _, it in ipairs(opts.items) do
            if it.value == v then
                label = it.text
                if opts.fontPreview and it.path then
                    local ok = self.text:SetFont(it.path, Fonts.Size("body"), "")
                    if not ok then Fonts.Apply(self.text, "body") end
                end
            end
        end
        self.text:SetText(label)
    end
    b:SetValue(value)
    b:SetScript("OnEnter", function(self) self:SetEdge(C.tabOnLine) end)
    b:SetScript("OnLeave", function(self) self:SetEdge(C.line) end)
    b:SetScript("OnClick", function(self)
        if menu and menu:IsShown() then CloseMenu(); return end
        OpenMenu(self, opts.items, value, function(v)
            self:SetValue(v)
            if opts.onChange then opts.onChange(v) end
        end)
    end)
    return b
end

-- Slider ------------------------------------------------------------------------------------------
-- opts: min, max, step, value, width, format(value) -> text, onDrag(value), onChange(value) on release
function W.Slider(parent, opts)
    local f = CreateFrame("Frame", nil, parent)
    local line = Fonts.Line("body")
    local valueW = math.ceil(Fonts.Size("number") * 3)
    f:SetSize(opts.width or 260, line + 8)
    local track = W.Box(f, { radius = 6, fill = C.sunk })
    local trackW = (opts.width or 260) - valueW - 10
    track:SetPoint("LEFT", 8, 0)
    track:SetSize(trackW - 16, 8)
    local fill = W.Box(track, { radius = 6, fill = C.accent })
    fill:SetPoint("TOPLEFT"); fill:SetPoint("BOTTOMLEFT")
    local thumb = CreateFrame("Frame", nil, f)
    thumb:SetSize(16, 16)
    local dot = thumb:CreateTexture(nil, "OVERLAY")
    dot:SetAllPoints(); dot:SetTexture(ns.MEDIA .. "Circle.tga"); dot:SetVertexColor(C.ink[1], C.ink[2], C.ink[3])
    local out = W.Text(f, "number", "")
    out:SetPoint("LEFT", track, "RIGHT", 14, 0)
    local value = opts.value or opts.min
    local step = opts.step or 1
    local function Draw()
        local span = opts.max - opts.min
        local t = span > 0 and (value - opts.min) / span or 0
        local w = math.max(1, track:GetWidth() or 0)
        fill:SetWidth(math.max(6, w * t))
        thumb:ClearAllPoints()
        thumb:SetPoint("CENTER", track, "LEFT", w * t, 0)
        out:SetText(opts.format and opts.format(value) or tostring(value))
    end
    local function FromCursor()
        local x = GetCursorPosition() / f:GetEffectiveScale()
        local left, w = track:GetLeft() or 0, track:GetWidth() or 1
        local t = math.max(0, math.min(1, (x - left) / w))
        local v = opts.min + t * (opts.max - opts.min)
        v = math.floor(v / step + .5) * step
        return math.max(opts.min, math.min(opts.max, v))
    end
    f:EnableMouse(true)
    f:SetScript("OnMouseDown", function(self)
        self.dragging = true
        self:SetScript("OnUpdate", function()
            local v = FromCursor()
            if v ~= value then
                value = v; Draw()
                if opts.onDrag then opts.onDrag(value) end
            end
        end)
    end)
    f:SetScript("OnMouseUp", function(self)
        if not self.dragging then return end
        self.dragging = false
        self:SetScript("OnUpdate", nil)
        value = FromCursor(); Draw()
        if opts.onChange then opts.onChange(value) end
    end)
    f:SetScript("OnSizeChanged", Draw)
    function f:SetValue(v) value = v; Draw() end
    Draw()
    return f
end

-- Layout ------------------------------------------------------------------------------------------
-- A column: adds frames top to bottom at x, keeping a running y. col:Add(frame, height, gap)
function W.Column(parent, x, y, width)
    local col = { parent = parent, x = x or 0, y = y or 0, width = width, first = true }
    function col:Add(frame, height, gap, indent)
        if not self.first then self.y = self.y + (gap or 12) end
        self.first = false
        frame:ClearAllPoints()
        frame:SetPoint("TOPLEFT", self.parent, "TOPLEFT", self.x + (indent or 0), -self.y)
        self.y = self.y + (height or frame:GetHeight() or 0)
        return frame
    end
    function col:Space(h) self.y = self.y + h end
    return col
end

-- A labelled field (.field): label above, control, grey note below. Returns a frame sized to fit.
function W.Field(parent, label, control, note, width)
    local f = CreateFrame("Frame", nil, parent)
    local col = W.Column(f, 0, 0, width)
    local lab = W.Text(f, "label", label)
    col:Add(lab, W.TextHeight(lab), 0)
    control:SetParent(f)
    col:Add(control, control:GetHeight(), 6)
    if note then
        local n = W.Text(f, "note", note, { width = width })
        col:Add(n, W.TextHeight(n), 6)
    end
    f:SetSize(width, col.y)
    return f
end

-- A panel (.panel) with a heading, optional note and a body built by `fill(body, width) -> height`.
-- opts: title, note, id (makes it fold; remembered in db.ui.collapsed), onToggle, titleRole
function W.Panel(parent, width, opts, fill)
    local p = W.Box(parent, { radius = Theme.radius.panel, fill = C.surface, edge = C.line })
    local pad = Theme.pad.panel
    local inner = width - pad * 2
    p:SetWidth(width)
    local col = W.Column(p, pad, pad, inner)
    local folded = opts.id and ns.db.ui.collapsed[opts.id]
    if opts.title then
        local head = CreateFrame("Button", nil, p)
        local t = W.Text(head, opts.titleRole or "h2", opts.title)
        t:SetPoint("TOPLEFT", opts.id and math.floor(Fonts.Line("body") * .6) + 8 or 0, 0)
        local h = W.TextHeight(t)
        head:SetSize(inner, h)
        if opts.id then
            local chev = head:CreateTexture(nil, "ARTWORK")
            chev:SetTexture(ns.MEDIA .. "Chevron.tga")
            local cs = math.floor(Fonts.Line("body") * .6)
            chev:SetSize(cs, cs); chev:SetPoint("LEFT", 0, 0)
            chev:SetVertexColor(C.muted[1], C.muted[2], C.muted[3])
            if folded then chev:SetRotation(math.pi / 2) end
            head:SetScript("OnClick", function()
                ns.db.ui.collapsed[opts.id] = (not folded) or nil
                if opts.onToggle then opts.onToggle() end
            end)
        end
        col:Add(head, h, 0)
        p.title = t
    end
    if opts.note and not folded then
        local n = W.Text(p, "note", opts.note, { width = inner })
        col:Add(n, W.TextHeight(n), 4)
    end
    if fill and not folded then
        local body = CreateFrame("Frame", nil, p)
        local h = fill(body, inner) or 0
        body:SetSize(inner, h)
        col:Add(body, h, opts.title and 14 or 0)
    end
    p:SetHeight(col.y + pad)
    return p
end

-- Scroll area -------------------------------------------------------------------------------------
-- A clipped scroll frame with a slim bar. area.child is the content; call area:SetContentHeight(h).
function W.Scroll(parent)
    local area = CreateFrame("ScrollFrame", nil, parent)
    area:EnableMouseWheel(true)
    local child = CreateFrame("Frame", nil, area)
    child:SetSize(1, 1)
    area:SetScrollChild(child)
    area.child = child
    local bar = W.Box(area, { radius = 6, fill = C.line })
    bar:SetWidth(6)
    bar:Hide()
    area.bar = bar
    area.contentH = 0
    local function Range()
        return math.max(0, area.contentH - (area:GetHeight() or 0))
    end
    local function DrawBar()
        local range = Range()
        local h = area:GetHeight() or 0
        if range <= 0 or h <= 0 then bar:Hide(); return end
        local bh = math.max(30, h * h / area.contentH)
        local t = (area:GetVerticalScroll() or 0) / range
        bar:SetHeight(bh)
        bar:ClearAllPoints()
        bar:SetPoint("TOPRIGHT", area, "TOPRIGHT", -2, -(h - bh) * t)
        bar:Show()
    end
    function area:SetOffset(y)
        self:SetVerticalScroll(math.max(0, math.min(y or 0, Range())))
        DrawBar()
    end
    function area:GetOffset() return self:GetVerticalScroll() or 0 end
    function area:SetContentHeight(h)
        self.contentH = h
        child:SetHeight(math.max(1, h))
        self:SetOffset(self:GetOffset())
    end
    area:SetScript("OnMouseWheel", function(self, delta)
        self:SetOffset(self:GetOffset() - delta * Fonts.Line("body") * 3)
    end)
    area:SetScript("OnSizeChanged", function(self, w)
        child:SetWidth(math.max(1, w or 1))
        DrawBar()
    end)
    return area
end

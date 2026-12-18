-- Forever Legacy Planner -- UI/Window.lua
-- The main window, laid out like the web app: the banner fading behind the header, the rounded tab
-- bar with Add character at its right end, sub-tabs where the website has them, and the page below.
--
-- Pages register with UI.Register(key, spec). spec = { label, subs = { { key, label } },
-- build = function(parent, width, sub) return height end, shown = function() return true end }.
-- A page is built the first time it is opened and kept; it is built again only when the text style
-- or the window width changes. If building fails, the page shows a note and is retried next visit.

local _, ns = ...
local L = ns.L
local Theme, Fonts, W = ns.Theme, ns.Fonts, ns.W
local C = Theme.c

local UI = { pages = {}, order = {} }
ns.UI = UI

local NAME = "ForeverLegacyPlannerWindow"
local DEFAULT_W, DEFAULT_H = 1100, 720
local MIN_W, MIN_H = 760, 480
local PAD = 18          -- window padding (the web page's side padding)

local frame             -- the window
local body              -- everything inside it; rebuilt when the style changes
local scroll            -- the page area
local built = {}        -- [pageKey/sub] = { frame, gen, width, height }
local gen = 1           -- bumped on every style change
local current = {}      -- { key, sub }

function UI.Register(key, spec)
    spec.key = key
    UI.pages[key] = spec
    if not spec.hiddenFromTabs then table.insert(UI.order, key) end
end

local function Shown(spec)
    return not spec.shown or spec.shown()
end

-- Position and size --------------------------------------------------------------------------------
local function SavePosition()
    local point, _, relPoint, x, y = frame:GetPoint(1)
    ns.db.ui.pos = { point, relPoint, x, y }
end

local function Place()
    local ui = ns.db.ui
    frame:SetScale(Fonts.Scale())
    frame:SetSize(math.max(MIN_W, ui.w or DEFAULT_W), math.max(MIN_H, ui.h or DEFAULT_H))
    frame:ClearAllPoints()
    local p = ui.pos
    if p and p[1] then
        frame:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    else
        frame:SetPoint("CENTER")
    end
end

-- Pieces -------------------------------------------------------------------------------------------
-- The banner, cropped to cover its area like the website's object-fit: cover (centred at 52%).
local PIC_W, PIC_H, TEX_H = 1024, 373, 512
local function Banner(parent, width, height)
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetSize(width, height)
    holder:SetClipsChildren(true)
    local tex = holder:CreateTexture(nil, "BACKGROUND", nil, 1)
    tex:SetTexture(ns.MEDIA .. "Banner.tga")
    tex:SetAllPoints()
    tex:SetAlpha(.9)
    local picAspect, areaAspect = PIC_W / PIC_H, width / height
    local u0, u1, v0, v1 = 0, 1, 0, PIC_H / TEX_H
    if areaAspect > picAspect then
        local span = (PIC_H / TEX_H) * (picAspect / areaAspect)
        local mid = (PIC_H / TEX_H) * .52
        v0 = math.max(0, mid - span / 2); v1 = v0 + span
    else
        local span = areaAspect / picAspect
        u0 = (1 - span) / 2; u1 = u0 + span
    end
    tex:SetTexCoord(u0, u1, v0, v1)
    -- the website's mask: solid to half way, gone by 98%
    local fade = holder:CreateTexture(nil, "BACKGROUND", nil, 2)
    fade:SetTexture(ns.MEDIA .. "Fade.tga")
    fade:SetAllPoints()
    fade:SetVertexColor(C.bg[1], C.bg[2], C.bg[3])
    -- round the top corners to match the window
    for i, corner in ipairs({ "TOPLEFT", "TOPRIGHT" }) do
        local n = holder:CreateTexture(nil, "BACKGROUND", nil, 3)
        n:SetTexture(ns.MEDIA .. "Notch.tga")
        n:SetSize(Theme.radius.window, Theme.radius.window)
        n:SetPoint(corner)
        if i == 2 then n:SetTexCoord(1, 0, 0, 1) end
        n:SetVertexColor(C.bg[1], C.bg[2], C.bg[3])
    end
    return holder
end

-- The rounded tab bar (.tabs / .tab). Wraps onto a second row if the window is narrow.
local function TabBar(parent, width)
    local bar = W.Box(parent, { radius = Theme.radius.tabs, fill = C.surface, edge = C.line })
    local inner = 6
    local add = W.Button(bar, L.ADD_CHARACTER, { variant = "primary", small = true, disabled = true })
    local rowH = Fonts.Line("tab") + 18
    local x, y = inner, inner
    local limit = width - inner * 2 - add:GetWidth() - 8
    for _, key in ipairs(UI.order) do
        local spec = UI.pages[key]
        if Shown(spec) then
            local on = current.key == key
            local tab = W.Box(bar, { frameType = "Button", radius = Theme.radius.tab,
                fill = on and C.tabOn or nil, edge = on and C.tabOnLine or nil })
            local t = W.Text(tab, "tab", spec.label, { color = on and C.ink or C.muted, justify = "CENTER" })
            t:SetPoint("CENTER")
            local w = W.TextWidth(t) + 36
            if x + w > limit + inner and x > inner then
                x = inner; y = y + rowH + 4
            end
            tab:SetSize(w, rowH)
            tab:SetPoint("TOPLEFT", x, -y)
            x = x + w + 4
            tab:SetScript("OnEnter", function(self)
                if not on then self:SetFill(C.sunk); t:SetTextColor(C.ink[1], C.ink[2], C.ink[3]) end
            end)
            tab:SetScript("OnLeave", function(self)
                if not on then self:SetFill(nil); t:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end
            end)
            tab:SetScript("OnClick", function() UI.Open(key) end)
        end
    end
    local h = y + rowH + inner
    bar:SetSize(width, h)
    add:SetPoint("RIGHT", bar, "TOPRIGHT", -inner - 4, -inner - rowH / 2)
    return bar, h
end

-- The sub-tab pill (.subtabs)
local function SubTabs(parent, spec, sub)
    local bar = W.Box(parent, { radius = 12, fill = C.sunk })
    local x, h = 4, Fonts.Line("tab") + 16
    for _, s in ipairs(spec.subs) do
        local on = s.key == sub
        local b = W.Box(bar, { frameType = "Button", radius = 9, fill = on and C.surface or nil })
        local t = W.Text(b, "tab", s.label, { color = on and C.ink or C.muted, justify = "CENTER" })
        t:SetPoint("CENTER")
        local w = W.TextWidth(t) + 32
        b:SetSize(w, h)
        b:SetPoint("TOPLEFT", x, -4)
        x = x + w + 4
        b:SetScript("OnEnter", function() if not on then t:SetTextColor(C.ink[1], C.ink[2], C.ink[3]) end end)
        b:SetScript("OnLeave", function() if not on then t:SetTextColor(C.muted[1], C.muted[2], C.muted[3]) end end)
        b:SetScript("OnClick", function() UI.Open(spec.key, s.key) end)
    end
    bar:SetSize(x, h + 8)
    return bar
end

-- Pages --------------------------------------------------------------------------------------------
local function PageWidth()
    return math.max(200, scroll.pageWidth or 200)
end

local function ShowPage()
    local spec = UI.pages[current.key]
    if not spec then return end
    for _, b in pairs(built) do b.frame:Hide() end
    local id = current.key .. "/" .. (current.sub or "")
    local width = PageWidth()
    local b = built[id]
    if not (b and b.gen == gen and b.width == width) then
        if b then b.frame:Hide() end
        local holder = CreateFrame("Frame", nil, scroll.child)
        holder:SetPoint("TOPLEFT")
        holder:SetWidth(width)
        local ok, h = pcall(spec.build, holder, width, current.sub)
        if not ok then
            ns.Debug("page " .. id .. ": " .. tostring(h))
            holder:Hide()
            holder = CreateFrame("Frame", nil, scroll.child)
            holder:SetPoint("TOPLEFT")
            local note = W.Text(holder, "body", L.PAGE_ERROR, { color = C.warn, width = width })
            note:SetPoint("TOPLEFT")
            h = W.TextHeight(note)
            built[id] = nil      -- try again next visit
            b = { frame = holder, height = h }
        else
            b = { frame = holder, gen = gen, width = width, height = h or 0 }
            built[id] = b
        end
        b.frame:SetHeight(math.max(1, b.height))
    end
    b.frame:Show()
    scroll:SetContentHeight(b.height + 4)
end

-- Draws everything inside the window. Called on open, on a style change and after a resize.
local function Draw()
    if not frame then return end
    local offset = scroll and scroll:GetOffset() or 0
    if body then body:Hide() end
    built = {}
    body = CreateFrame("Frame", nil, frame)
    body:SetAllPoints()
    local width = frame:GetWidth()
    local inner = width - PAD * 2

    local heroH = math.floor(math.max(160, math.min(280, width * .2)))
    Banner(body, width - 2, heroH):SetPoint("TOP", 0, -1)

    -- header: title and line under it, over the banner, starting half way down it (as on the website).
    -- On their own frame so they draw above the banner's fade.
    local head = CreateFrame("Frame", nil, body)
    head:SetAllPoints()
    local title = W.Text(head, "h1", L.TITLE, { shadow = true })
    local sub = W.Text(head, "note", L.SUBTITLE, { shadow = true, color = C.ink })
    local titleH, subH = W.TextHeight(title), W.TextHeight(sub)
    local top = math.max(PAD, math.floor(heroH * .5) - titleH)
    title:SetPoint("TOPLEFT", PAD + 6, -top)
    sub:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -4)
    local y = top + titleH + 4 + subH + 14

    -- close and settings, top right
    local close = W.IconButton(body, "Close.tga", { onClick = function() frame:Hide() end })
    close:SetPoint("TOPRIGHT", -PAD + 6, -10)
    local gear = W.IconButton(body, "Gear.tga", { onClick = function() UI.Open("settings") end })
    gear:SetPoint("RIGHT", close, "LEFT", -6, 0)
    W.Tooltip(close, L.CLOSE)
    W.Tooltip(gear, L.SETTINGS)

    -- dragging the header moves the window
    local drag = CreateFrame("Frame", nil, body)
    drag:SetPoint("TOPLEFT"); drag:SetPoint("TOPRIGHT", -80, 0); drag:SetHeight(y)
    drag:EnableMouse(true)
    drag:SetScript("OnMouseDown", function(_, button) if button == "LeftButton" then frame:StartMoving() end end)
    drag:SetScript("OnMouseUp", function() frame:StopMovingOrSizing(); SavePosition() end)
    drag:SetFrameLevel(body:GetFrameLevel())
    close:SetFrameLevel(drag:GetFrameLevel() + 5); gear:SetFrameLevel(drag:GetFrameLevel() + 5)

    -- tabs
    local bar, barH = TabBar(body, inner)
    bar:SetPoint("TOPLEFT", PAD, -y)
    y = y + barH + 14

    -- sub-tabs
    local spec = UI.pages[current.key]
    if spec and spec.subs then
        local sb = SubTabs(body, spec, current.sub)
        sb:SetPoint("TOPLEFT", PAD, -y + 4)
        y = y + sb:GetHeight() + 10
    end

    -- page
    scroll = W.Scroll(body)
    scroll:SetPoint("TOPLEFT", PAD, -y)
    scroll:SetPoint("BOTTOMRIGHT", -PAD + 8, PAD)
    scroll.child:SetWidth(inner)
    scroll.pageWidth = inner - 6     -- leaves room for the scroll bar
    ShowPage()
    scroll:SetOffset(offset)
end
UI.Redraw = Draw

-- Window ---------------------------------------------------------------------------------------------
local function Create()
    frame = W.Box(UIParent, { radius = Theme.radius.window, fill = C.bg, edge = C.line })
    _G[NAME] = frame
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:EnableMouse(true)
    if frame.SetResizeBounds then
        frame:SetResizeBounds(MIN_W, MIN_H, 2400, 1600)
    elseif frame.SetMinResize then
        frame:SetMinResize(MIN_W, MIN_H)
    end
    if type(UISpecialFrames) == "table" then table.insert(UISpecialFrames, NAME) end
    frame:SetScript("OnHide", function() W.CloseMenu() end)
    frame:Hide()

    -- resize grip, bottom right. The page is redrawn when you let go.
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -4, 4)
    grip:SetFrameLevel(frame:GetFrameLevel() + 50)
    local gt = grip:CreateTexture(nil, "OVERLAY")
    gt:SetAllPoints(); gt:SetTexture(ns.MEDIA .. "Resize.tga")
    gt:SetVertexColor(C.muted[1], C.muted[2], C.muted[3], .7)
    grip:SetScript("OnMouseDown", function() frame:StartSizing("BOTTOMRIGHT") end)
    grip:SetScript("OnMouseUp", function()
        frame:StopMovingOrSizing()
        ns.db.ui.w, ns.db.ui.h = math.floor(frame:GetWidth()), math.floor(frame:GetHeight())
        SavePosition()
        Draw()
    end)
    Place()
end

function UI.IsShown() return frame and frame:IsShown() end

function UI.Open(key, sub)
    if not frame then Create() end
    key = key or current.key or ns.db.ui.tab or "roster"
    local spec = UI.pages[key]
    if not spec or not Shown(spec) then key = "roster"; spec = UI.pages[key] end
    if spec.subs then
        sub = sub or ns.db.ui.sub[key] or spec.subs[1].key
        local okSub = false
        for _, s in ipairs(spec.subs) do if s.key == sub then okSub = true end end
        if not okSub then sub = spec.subs[1].key end
        ns.db.ui.sub[key] = sub
    else
        sub = nil
    end
    local changedTop = current.key ~= key or current.sub ~= sub
    current.key, current.sub = key, sub
    if key ~= "settings" then ns.db.ui.tab = key end
    local wasShown = frame:IsShown()
    frame:Show()
    if changedTop or not wasShown or not body then
        Draw()
        if changedTop and scroll then scroll:SetOffset(0) end
    end
end

function UI.Toggle()
    if frame and frame:IsShown() then frame:Hide() else UI.Open() end
end

-- Rebuild the current page only (e.g. after a setting that changes what the page shows).
function UI.Refresh()
    if not (frame and frame:IsShown()) then return end
    local offset = scroll:GetOffset()
    local b = built[current.key .. "/" .. (current.sub or "")]
    if b then b.gen = -1 end      -- stale: ShowPage hides it and builds a new one
    ShowPage()
    scroll:SetOffset(offset)
end

function UI.ResetWindow()
    ns.db.ui.pos = nil
    ns.db.ui.w, ns.db.ui.h = DEFAULT_W, DEFAULT_H
    if frame then Place(); if frame:IsShown() then Draw() end end
end

-- Style changes (fonts, text size, window size) and sync redraw everything.
ns.On("STYLE", function()
    Fonts.ClearCache()
    gen = gen + 1
    if frame then
        Place()
        if frame:IsShown() then Draw() end
    end
end)
ns.On("SYNC", function()
    if frame and frame:IsShown() then
        if current.key == "sync" and not ns.db.sync.unlocked then current.key = "roster" end
        Draw()
    end
end)

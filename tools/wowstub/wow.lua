-- A stand-in for the bits of the WoW API the addon uses, for testing outside the game (Lua 5.1).
-- Frames remember sizes, points, scripts and text. Unknown methods are allowed but recorded in
-- STUB.unknown so a misspelt method name shows up in the test report.

STUB = { frames = {}, unknown = {}, timers = {}, printed = {} }

local function noop() end
local Object = {}

local function new(kind, parent)
    local o = { kind = kind, parent = parent, w = 0, h = 0, shown = true, scripts = {}, points = {},
        scale = 1, alpha = 1, children = {}, level = 1, enabled = true }
    STUB.uid = (STUB.uid or 0) + 1
    o.uid = STUB.uid
    setmetatable(o, Object)
    if parent and parent.children then table.insert(parent.children, o) end
    table.insert(STUB.frames, o)
    return o
end
STUB.new = new

Object.__index = function(self, k)
    local m = rawget(Object, k)
    if m then return m end
    if type(k) ~= "string" or not k:match("^%u") then return nil end   -- fields: plain nil
    STUB.unknown[k] = (STUB.unknown[k] or 0) + 1
    return noop
end

local M = Object
function M:SetSize(w, h) self.w, self.h = w, h end
function M:SetWidth(w) self.w = w end
function M:SetHeight(h) self.h = h end
function M:GetWidth()
    if self.w and self.w > 0 then return self.w end
    return 0
end
function M:GetHeight() return self.h or 0 end
function M:GetSize() return self.w, self.h end
function M:SetPoint(...) table.insert(self.points, { ... }) end
function M:ClearAllPoints() self.points = {} end
function M:GetPoint(i) local p = self.points[i or 1]; if not p then return nil end return p[1], UIParent, p[2] or p[1], 0, 0 end
function M:SetAllPoints(rel) self.all = rel or true end
function M:Show() self.shown = true end
function M:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function M:IsShown() return self.shown end
function M:IsVisible()
    local o = self
    while o do if not o.shown then return false end o = o.parent end
    return true
end
function M:SetShown(v) if v then self:Show() else self:Hide() end end
function M:SetScript(name, fn) self.scripts[name] = fn end
function M:GetScript(name) return self.scripts[name] end
function M:HookScript(name, fn)
    local old = self.scripts[name]
    self.scripts[name] = function(...) if old then old(...) end fn(...) end
end
function M:SetParent(p)
    self.parent = p
    if p and p.children then table.insert(p.children, self) end
end
function M:GetParent() return self.parent end
function M:GetChildren() return unpack(self.children) end
function M:SetScale(s) self.scale = s end
function M:GetScale() return self.scale end
function M:GetEffectiveScale()
    local s, o = 1, self
    while o do s = s * (o.scale or 1); o = o.parent end
    return s
end
function M:SetAlpha(a) self.alpha = a end
function M:GetAlpha() return self.alpha end
function M:GetLeft() return 100 end
function M:GetTop() return 600 end
function M:GetCenter() return 500, 400 end
function M:SetFrameLevel(l) self.level = l end
function M:GetFrameLevel() return self.level end
function M:SetFrameStrata() end
function M:Enable() self.enabled = true end
function M:Disable() self.enabled = false end
function M:IsEnabled() return self.enabled end
function M:EnableMouse() end
function M:EnableMouseWheel() end
function M:RegisterEvent(e) STUB.events = STUB.events or {}; STUB.events[e] = STUB.events[e] or {}; table.insert(STUB.events[e], self) end
function M:RegisterForClicks() end
function M:RegisterForDrag() end
function M:SetMovable() end
function M:SetResizable() end
function M:SetResizeBounds() end
function M:SetClampedToScreen() end
function M:SetToplevel() end
function M:SetClipsChildren(v) self.clips = v end
function M:StartMoving() end
function M:StartSizing() end
function M:StopMovingOrSizing() end
function M:SetHighlightTexture() end
function M:SetText(t) self.text = t end
function M:GetText() return self.text end
-- scroll frames
function M:SetScrollChild(c) self.scrollChild = c end
function M:SetVerticalScroll(y) self.vscroll = y end
function M:GetVerticalScroll() return self.vscroll or 0 end

-- textures
function M:CreateTexture(name, layer)
    local t = new("Texture", self); t.layer = layer; return t
end
function M:SetTexture(p) self.texture = p end
function M:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function M:SetTexCoord(...) self.texcoord = { ... } end
function M:SetVertexColor(r, g, b, a) self.vcolor = { r, g, b, a } end
function M:SetRotation(r) self.rotation = r end
function M:SetMask() end

-- font strings: width is estimated from the text length and font size
function M:CreateFontString(name, layer, template)
    local f = new("FontString", self); f.layer = layer; f.font = template and { "Fonts\\FRIZQT__.TTF", 12 } or nil; return f
end
function M:SetFont(path, size, flags)
    if type(size) ~= "number" or size <= 0 or size > 200 then error("bad font size " .. tostring(size), 2) end
    if type(path) ~= "string" then error("bad font path", 2) end
    self.font = { path, size, flags }
    return true
end
function M:GetFont() if self.font then return self.font[1], self.font[2], self.font[3] end end
local function checkFont(self) if not self.font then error("Font not set", 3) end end
function M:SetTextColor(r, g, b, a) self.tcolor = { r, g, b, a } end
function M:SetJustifyH(j) self.justifyH = j end
function M:SetJustifyV() end
function M:SetWordWrap(v) self.wrap = v end
function M:SetNonSpaceWrap() end
function M:SetShadowColor() end
function M:SetShadowOffset() end
-- STUB.measure(path, size, text) -> width and STUB.lines(path, size, text, width) -> line count can be
-- provided by the test runner (real font metrics); otherwise widths are estimated.
function M:GetStringWidth()
    checkFont(self)
    if STUB.measure then return STUB.measure(self.font[1], self.font[2], self.text or "") end
    return #(self.text or "") * self.font[2] * .5
end
function M:GetStringHeight()
    checkFont(self)
    local size = self.font[2]
    local n = 1
    if self.wrap and self.w and self.w > 0 then
        if STUB.lines then n = STUB.lines(self.font[1], self.font[2], self.text or "", self.w)
        else n = math.max(1, math.ceil(self:GetStringWidth() / self.w)) end
    end
    return n * size * 1.2
end
-- the real SetText fails without a font; so does this
local SetText = M.SetText
function M:SetText(t)
    if self.kind == "FontString" then checkFont(self) end
    SetText(self, t)
end

function CreateFrame(kind, name, parent, template)
    local f = new(kind, parent)
    f.name = name
    if name then _G[name] = f end
    return f
end

UIParent = new("Frame"); UIParent.w, UIParent.h = 1920, 1080
Minimap = new("Frame", UIParent); Minimap.w, Minimap.h = 140, 140
GameTooltip = new("Frame", UIParent)
function GameTooltip:SetOwner() end
function GameTooltip:AddLine() end
UISpecialFrames = {}
SlashCmdList = {}
C_Timer = { After = function(t, fn) table.insert(STUB.timers, fn) end, NewTimer = function() return { Cancel = noop } end }
C_AddOns = { GetAddOnMetadata = function(_, f) if f == "Version" then return "0.1.0-test" end end }
Settings = { RegisterCanvasLayoutCategory = function() return {} end, RegisterAddOnCategory = noop }
function GetTime() return STUB.time or 1000 end
function GetCursorPosition() return STUB.cursorX or 300, STUB.cursorY or 300 end
function GetMinimapShape() return "ROUND" end
function InCombatLockdown() return false end
function strlower(s) return string.lower(s) end
function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function wipe(t) for k in pairs(t) do t[k] = nil end return t end
tinsert = table.insert
local realPrint = print
function print(...) table.insert(STUB.printed, table.concat({ ... }, " ")) end
STUB.realPrint = realPrint

function STUB.fire(event, ...)
    for _, f in ipairs((STUB.events or {})[event] or {}) do
        if f.scripts.OnEvent then f.scripts.OnEvent(f, event, ...) end
    end
end
function STUB.runTimers()
    local t = STUB.timers; STUB.timers = {}
    for _, fn in ipairs(t) do fn() end
end
-- every shown, clickable frame under `root`
function STUB.clickables(root)
    local out = {}
    local function walk(o)
        if not o.shown then return end
        if o.scripts.OnClick then table.insert(out, o) end
        for _, c in ipairs(o.children) do walk(c) end
    end
    walk(root)
    return out
end

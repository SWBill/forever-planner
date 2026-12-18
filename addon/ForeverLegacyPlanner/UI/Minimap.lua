-- Forever Legacy Planner -- UI/Minimap.lua
-- Our own minimap button (no LibDBIcon): sits on the minimap's edge, drags around it, remembers its
-- angle, follows square minimaps, and stays put if a minimap-button collector takes it. Also a
-- LibDataBroker launcher when another addon has loaded that library, and the game's addon
-- compartment (the functions named in the TOC).

local ADDON, ns = ...
local L = ns.L
local C = ns.Theme.c
local MM = {}
ns.Minimap = MM

local ICON = "Interface\\Icons\\Achievement_General"
local button

local function Tooltip(tt)
    tt:AddLine(L.TITLE, 1, 1, 1)
    tt:AddLine(L.MM_LEFT, C.muted[1], C.muted[2], C.muted[3])
    tt:AddLine(L.MM_RIGHT, C.muted[1], C.muted[2], C.muted[3])
end

local function Click(mouse)
    if mouse == "RightButton" then ns.UI.Open("settings") else ns.UI.Toggle() end
end

local function Angle(x, y)
    if math.atan2 then return math.deg(math.atan2(y, x)) end
    return math.deg(atan2(y, x))
end

-- Taken by a collector addon? Then it decides where the button goes.
local function TakenAway()
    return button:GetParent() ~= Minimap
end

local function Position()
    if not button or TakenAway() then return end
    local angle = math.rad(ns.db.minimap.angle or 225)
    local x, y = math.cos(angle), math.sin(angle)
    local half = (Minimap:GetWidth() or 140) / 2
    local shape = GetMinimapShape and GetMinimapShape() or "ROUND"
    local r = half + 5
    if shape == "SQUARE" then
        local m = math.max(math.abs(x), math.abs(y))
        if m > 0 then x, y = x / m, y / m end
        r = half + 2
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * r, y * r)
end

local function Create()
    if button or not Minimap then return end
    button = CreateFrame("Button", "ForeverLegacyPlannerMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("AnyUp")
    button:RegisterForDrag("LeftButton")
    button:SetMovable(true)
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    bg:SetSize(20, 20); bg:SetPoint("TOPLEFT", 7, -5)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ICON)
    icon:SetSize(17, 17); icon:SetPoint("TOPLEFT", 7, -6)
    icon:SetTexCoord(.08, .92, .08, .92)
    if icon.SetMask then pcall(icon.SetMask, icon, "Interface\\CharacterFrame\\TempPortraitAlphaMask") end
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53); ring:SetPoint("TOPLEFT")
    button:SetScript("OnClick", function(_, mouse) Click(mouse) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        Tooltip(GameTooltip)
        GameTooltip:AddLine(L.MM_DRAG, C.muted[1], C.muted[2], C.muted[3])
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
    button:SetScript("OnDragStart", function(self)
        if TakenAway() then return end
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local s = Minimap:GetEffectiveScale()
            ns.db.minimap.angle = Angle(cx / s - mx, cy / s - my)
            Position()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    Position()
end

function MM.Update()
    if ns.db.minimap.show then
        Create()
        if button then button:Show(); Position() end
    elseif button then
        button:Hide()
    end
end

function MM.ResetPosition()
    ns.db.minimap.angle = 225
    Position()
end

-- LibDataBroker launcher, only if another addon has already loaded the library.
function MM.Broker()
    local stub = rawget(_G, "LibStub")
    if not stub then return end
    local ok, ldb = pcall(stub, "LibDataBroker-1.1", true)
    if not (ok and ldb) or ldb:GetDataObjectByName(ADDON) then return end
    ldb:NewDataObject(ADDON, {
        type = "launcher", icon = ICON, label = L.TITLE,
        OnClick = function(_, mouse) Click(mouse) end,
        OnTooltipShow = Tooltip,
    })
end

ns.On("MINIMAP", MM.Update)

-- The game's addon compartment (named in the TOC)
function ForeverLegacyPlanner_OnCompartmentClick(_, mouse) Click(mouse) end
function ForeverLegacyPlanner_OnCompartmentEnter(_, frame)
    GameTooltip:SetOwner(frame or UIParent, "ANCHOR_LEFT")
    Tooltip(GameTooltip)
    GameTooltip:Show()
end
function ForeverLegacyPlanner_OnCompartmentLeave() GameTooltip:Hide() end

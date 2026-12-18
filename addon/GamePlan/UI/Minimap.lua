-- Game Plan -- UI/Minimap.lua
-- Our own minimap button (no library), the game's addon compartment, and a LibDataBroker
-- launcher when another addon has already loaded that library (ADDON_DESIGN.md 8.4).

local _, ns = ...
local L = ns.L

local MinimapButton = {}
ns.MinimapButton = MinimapButton

local button

local function Click(_, mouseButton)
    if mouseButton == "RightButton" then ns.Window.Open("settings") else ns.Window.Toggle() end
end

local function FillTooltip(tooltip)
    tooltip:AddLine(L.TITLE, 1, 1, 1)
    tooltip:AddLine(L.MINIMAP_LEFT)
    tooltip:AddLine(L.MINIMAP_RIGHT)
end

-- A minimap-button collector takes a button by giving it a new parent. Then it decides where
-- the button goes, and we stop placing it on the ring.
local function TakenAway()
    return button:GetParent() ~= Minimap
end

local function Place()
    if TakenAway() then return end
    local angle = math.rad(ns.db.minimap.angle)
    local x, y = math.cos(angle), math.sin(angle)
    local radius = Minimap:GetWidth() / 2 + 5
    if GetMinimapShape and GetMinimapShape() == "SQUARE" then
        local edge = math.max(math.abs(x), math.abs(y))
        x, y = x / edge, y / edge
        radius = Minimap:GetWidth() / 2 + 2
    end
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", x * radius, y * radius)
end

-- Only runs while the button is being dragged.
local function FollowCursor()
    local centerX, centerY = Minimap:GetCenter()
    local cursorX, cursorY = GetCursorPosition()
    local scale = Minimap:GetEffectiveScale()
    ns.db.minimap.angle = math.deg(math.atan2(cursorY / scale - centerY, cursorX / scale - centerX))
    Place()
end

local function Create()
    button = CreateFrame("Button", "GamePlanMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")

    local background = button:CreateTexture(nil, "BACKGROUND")
    background:SetTexture("Interface\\Minimap\\UI-Minimap-Background")
    background:SetSize(20, 20)
    background:SetPoint("TOPLEFT", 7, -5)
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetTexture(ns.ICON)
    icon:SetSize(17, 17)
    icon:SetPoint("TOPLEFT", 7, -6)
    local ring = button:CreateTexture(nil, "OVERLAY")
    ring:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
    ring:SetSize(53, 53)
    ring:SetPoint("TOPLEFT")

    button:SetScript("OnClick", Click)
    button:SetScript("OnDragStart", function(self)
        if not TakenAway() then self:SetScript("OnUpdate", FollowCursor) end
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        FillTooltip(GameTooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
end

function MinimapButton.Update()
    if ns.db.minimap.hide then
        if button then button:Hide() end
        return
    end
    if not button then Create() end
    button:Show()
    Place()
end

function MinimapButton.ResetPosition()
    ns.db.minimap.angle = ns.DEFAULT_MINIMAP_ANGLE
    if button then Place() end
end

local function RegisterBroker()
    local libStub = rawget(_G, "LibStub")
    local broker = libStub and libStub("LibDataBroker-1.1", true)
    if not broker or broker:GetDataObjectByName(ns.NAME) then return end
    broker:NewDataObject(ns.NAME, {
        type = "launcher", label = L.TITLE, icon = ns.ICON_PATH,
        OnClick = Click, OnTooltipShow = FillTooltip,
    })
end

ns.Events.On("MinimapButton", "PLAYER_LOGIN", function()
    ns.Events.Off("MinimapButton", "PLAYER_LOGIN")
    MinimapButton.Update()
    RegisterBroker()
end)

ns.Bus.On("MinimapButton", ns.MSG.READY, function()
    ns.Slash.Add("minimap", function()
        ns.db.minimap.hide = not ns.db.minimap.hide
        MinimapButton.Update()
    end, L.HELP_MINIMAP)
end)

-- The game's addon compartment, named in the TOC.
function GamePlan_OnAddonCompartmentClick(_, mouseButton) Click(nil, mouseButton) end
function GamePlan_OnAddonCompartmentEnter(_, menuButton)
    GameTooltip:SetOwner(menuButton, "ANCHOR_LEFT")
    FillTooltip(GameTooltip)
    GameTooltip:Show()
end
function GamePlan_OnAddonCompartmentLeave() GameTooltip:Hide() end

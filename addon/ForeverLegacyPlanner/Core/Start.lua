-- Forever Legacy Planner -- Core/Start.lua
-- Loaded last: starts everything once the saved data is in.

local ADDON, ns = ...
local L = ns.L

-- A small page in the game's own Options > AddOns list that opens our settings.
local function RegisterOptions()
    if not (Settings and Settings.RegisterCanvasLayoutCategory and Settings.RegisterAddOnCategory) then return end
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(L.TITLE)
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetSize(200, 26)
    open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    open:SetText(L.SETTINGS)
    open:SetScript("OnClick", function()
        if HideUIPanel and SettingsPanel then HideUIPanel(SettingsPanel) end
        ns.UI.Open("settings")
    end)
    local ok, category = pcall(Settings.RegisterCanvasLayoutCategory, panel, L.TITLE)
    if ok and category then pcall(Settings.RegisterAddOnCategory, category) end
end

ns.Event("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    ns.LoadDB()
    ns.Fonts.Register()
    RegisterOptions()
end)

ns.Event("PLAYER_LOGIN", function()
    ns.Minimap.Update()
    ns.Minimap.Broker()
end)

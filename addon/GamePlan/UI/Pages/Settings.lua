-- Game Plan -- UI/Pages/Settings.lua
-- The Settings page (from the title bar's gear or a right-click on the minimap button), and a
-- small entry in the game's own Options > AddOns list that opens it.

local _, ns = ...
local L, Style, W, Layout = ns.L, ns.Style, ns.Widgets, ns.Layout

local MAX_CONTROL_WIDTH = 320
local controls = {}          -- everything with an Update(), refreshed when the page shows
local parts                  -- the page's frames, kept for Layout

local function StyleChanged()
    Style.Apply()
    ns.Bus.Fire(ns.MSG.STYLE_CHANGED)
end

local function Note(frame, text)
    local note = W.Text(frame, "note")
    note:SetText(text)
    return note
end

local function Label(frame, text)
    local label = W.Text(frame, "label")
    label:SetText(text)
    return label
end

local function FontRow(frame, slot, title, note)
    local fonts = ns.db.ui.fonts
    local dropdown = W.Dropdown(frame, Style.FontChoices,
        function() return fonts[slot] end,
        function(value) fonts[slot] = value; StyleChanged() end)
    controls[#controls + 1] = dropdown
    return { label = Label(frame, title), control = dropdown, note = Note(frame, note) }
end

local function Build(frame)
    local ui = ns.db.ui
    parts = { appearance = ns.Kit.Card(frame, L.APPEARANCE), appearanceNote = Note(frame, L.APPEARANCE_NOTE) }
    parts.fonts = {
        FontRow(frame, "body", L.FONT_BODY, L.FONT_BODY_NOTE),
        FontRow(frame, "heading", L.FONT_HEADING, L.FONT_HEADING_NOTE),
        FontRow(frame, "number", L.FONT_NUMBER, L.FONT_NUMBER_NOTE .. " " .. L.FONT_MORE_NOTE),
    }

    parts.textLabel = Label(frame, L.TEXT_SIZE)
    parts.presets = {}
    for i, preset in ipairs(Style.TEXT_PRESETS) do
        parts.presets[i] = W.Button(frame, L[preset[2]], function()
            if ui.text ~= preset[1] then ui.text = preset[1]; StyleChanged() end
        end)
    end
    parts.textSlider = W.Slider(frame, Style.TEXT_MIN, Style.TEXT_MAX, 5, "%d%%",
        function() return ui.text end,
        function(value) ui.text = value; StyleChanged() end)
    controls[#controls + 1] = parts.textSlider
    parts.textNote = Note(frame, L.TEXT_SIZE_NOTE)

    parts.windowLabel = Label(frame, L.WINDOW_SIZE)
    parts.windowSlider = W.Slider(frame, Style.WINDOW_MIN, Style.WINDOW_MAX, 5, "%d%%",
        function() return ui.scale end,
        function(value) ui.scale = value; StyleChanged() end)
    controls[#controls + 1] = parts.windowSlider
    parts.windowNote = Note(frame, L.WINDOW_SIZE_NOTE)

    parts.reset = W.ConfirmButton(frame, L.RESET_WINDOW, L.CLICK_AGAIN, ns.Window.Reset)
    parts.resetNote = Note(frame, L.RESET_WINDOW_NOTE)

    parts.minimap = ns.Kit.Card(frame, L.MINIMAP)
    parts.minimapShow = W.Check(frame, L.MINIMAP_SHOW, function(on)
        ns.db.minimap.hide = not on
        ns.MinimapButton.Update()
    end)
    parts.minimapNote = Note(frame, L.MINIMAP_SHOW_NOTE)
    parts.minimapReset = W.Button(frame, L.MINIMAP_RESET, ns.MinimapButton.ResetPosition)

    -- Sharing the locations the player added (ADDON_DESIGN.md 5.2): a code to copy and post.
    parts.share = ns.Kit.Card(frame, L.SHARE_LOCATIONS)
    parts.shareNote = Note(frame, "")
    parts.shareCode = W.Edit(frame, { maxLetters = 0 }, function() return parts.code or "" end, function() end)
    parts.shareCode:SetScript("OnEditFocusGained", function(self) self:SetText(parts.code or ""); self:HighlightText() end)
    parts.shareCode:SetScript("OnTextChanged", function(self, user) if user then self:SetText(parts.code or ""); self:HighlightText() end end)
end

local function PlaceNote(column, note, width, gap)
    column:Add(note, W.Wrap(note, width), gap or 4)
end

local function PlaceSlider(column, slider, width)
    W.FitSlider(slider, width)
    -- The value sits above the bar and the range below it, each one small line.
    local small = Style.Line("small")
    column:Skip(small)
    column:Add(slider, 16, 4)
    column:Skip(small)
end

local function LayoutPage(frame, width)
    local column = Layout.Column(frame, 8, 8)
    local inner = column:BeginCard(parts.appearance, width - 16)
    local controlWidth = math.min(inner, math.max(MAX_CONTROL_WIDTH, math.ceil(Style.Line("body") * 14)))

    PlaceNote(column, parts.appearanceNote, inner, 0)

    for _, row in ipairs(parts.fonts) do
        column:Add(row.label, Style.Line("label"), 16)
        W.FitButton(row.control, controlWidth)
        column:Add(row.control, row.control:GetHeight(), 4)
        PlaceNote(column, row.note, inner)
    end

    column:Add(parts.textLabel, Style.Line("label"), 16)
    local x, rowHeight = 0, 0
    for _, button in ipairs(parts.presets) do
        W.FitButton(button, 80)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", column.left + x, -(column.y + 4))
        x = x + button:GetWidth() + 4
        rowHeight = button:GetHeight()
    end
    column:Skip(4 + rowHeight)
    PlaceSlider(column, parts.textSlider, controlWidth)
    PlaceNote(column, parts.textNote, inner)

    column:Add(parts.windowLabel, Style.Line("label"), 16)
    PlaceSlider(column, parts.windowSlider, controlWidth)
    PlaceNote(column, parts.windowNote, inner)

    W.FitButton(parts.reset, 140)
    column:Add(parts.reset, parts.reset:GetHeight(), 16)
    PlaceNote(column, parts.resetNote, inner)

    column:EndCard(parts.appearance)
    inner = column:BeginCard(parts.minimap, width - 16)
    W.FitCheck(parts.minimapShow)
    column:Add(parts.minimapShow, parts.minimapShow:GetHeight(), 0)
    PlaceNote(column, parts.minimapNote, inner)
    W.FitButton(parts.minimapReset, 140)
    column:Add(parts.minimapReset, parts.minimapReset:GetHeight(), 10)
    column:EndCard(parts.minimap)

    inner = column:BeginCard(parts.share, width - 16)
    PlaceNote(column, parts.shareNote, inner, 0)
    if parts.code then
        column:Add(parts.shareCode, ns.Style.Line("button") + 8, 8, parts.shareCode.inset)
        parts.shareCode:SetWidth(inner - parts.shareCode.inset * 2)
    else
        parts.shareCode:Hide()
    end
    column:EndCard(parts.share)

    return column.y + 8
end

local function Refresh()
    for _, control in ipairs(controls) do control:Update() end
    for i, preset in ipairs(Style.TEXT_PRESETS) do
        W.SelectSubTab(parts.presets[i], ns.db.ui.text == preset[1])
    end
    parts.minimapShow:SetChecked(not ns.db.minimap.hide)
    local added = ns.db.locations
    local names, places = 0, #added.list
    for _ in pairs(added.npcs) do names = names + 1 end
    if places + names > 0 then
        parts.code = ns.LocationLogic.ShareCode(added)
        parts.shareNote:SetText(L.SHARE_NOTE:format(places, names))
    else
        parts.code = nil
        parts.shareNote:SetText(L.SHARE_NOTHING)
    end
    parts.shareCode:Update()
end

ns.Window.AddTab({ key = "settings", label = L.SETTINGS, hidden = true })
ns.Window.AddPage("settings", { Build = Build, Layout = LayoutPage, Refresh = Refresh })

-- An entry in the game's Options > AddOns list, with one button that opens this page.
ns.Bus.On("Settings", ns.MSG.READY, function()
    local panel = CreateFrame("Frame")
    local title = panel:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 16, -16)
    title:SetText(L.TITLE)
    local open = CreateFrame("Button", nil, panel, "UIPanelButtonTemplate")
    open:SetText(L.OPEN_SETTINGS)
    open:SetSize(220, 24)
    open:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -12)
    open:SetScript("OnClick", function()
        HideUIPanel(SettingsPanel)
        ns.Window.Open("settings")
    end)
    local category = Settings.RegisterCanvasLayoutCategory(panel, L.TITLE)
    Settings.RegisterAddOnCategory(category)
end)

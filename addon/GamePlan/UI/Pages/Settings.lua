-- Game Plan -- UI/Pages/Settings.lua
-- The Settings page (from the title bar's gear or a right-click on the minimap button): a raised
-- list of sections and the picked section's card (ADDON_DESIGN.md 12, step 8d). Also a small
-- entry in the game's own Options > AddOns list that opens it.

local _, ns = ...
local L, Style, W, Layout, Parts, Pages = ns.L, ns.Style, ns.Widgets, ns.Layout, ns.Parts, ns.Pages

local SECTIONS = {
    { key = "general", title = L.GENERAL, sub = L.GENERAL_NOTE, icon = "Interface\\Icons\\INV_Misc_Gear_01" },
    { key = "appearance", title = L.APPEARANCE, sub = L.APPEARANCE_NOTE, icon = "Interface\\Icons\\INV_Misc_Note_01" },
    { key = "minimap", title = L.MINIMAP, sub = L.MINIMAP_SHOW_NOTE, icon = "Interface\\Icons\\INV_Misc_Map_02" },
}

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

local function Build(page)
    local ui = ns.db.ui
    parts = { list = Parts.SideList(page, function(key) Pages.SetSub("settings", key) end), divider = Parts.Divider(page),
        header = Parts.Header(page), frames = {} }
    for _, section in ipairs(SECTIONS) do
        parts.frames[section.key] = CreateFrame("Frame", nil, page)
        parts.frames[section.key]:SetAllPoints(page)
    end
    local frame = parts.frames.appearance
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

    parts.preview = {}
    for i, spec in ipairs({ { "heading", L.PREVIEW_HEADING }, { "body", L.PREVIEW_BODY }, { "number", L.PREVIEW_NUMBER } }) do
        parts.preview[i] = W.Text(frame, spec[1])
        parts.preview[i]:SetText(spec[2])
    end
    parts.previewBox = Parts.Box(frame, "deep")

    frame = parts.frames.general
    parts.reset = W.ConfirmButton(frame, L.RESET_WINDOW, L.CLICK_AGAIN, ns.Window.Reset)
    parts.resetNote = Note(frame, L.RESET_WINDOW_NOTE)
    parts.nudge = W.Check(frame, L.NUDGE_SETTING, function(on) ns.db.notify.dungeons = on end)

    frame = parts.frames.minimap
    parts.minimapShow = W.Check(frame, L.MINIMAP_SHOW, function(on)
        ns.db.minimap.hide = not on
        ns.MinimapButton.Update()
    end)
    parts.minimapReset = W.Button(frame, L.MINIMAP_RESET, ns.MinimapButton.ResetPosition)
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

local function LayoutAppearance(column, inner, frame)
    local controlWidth = math.min(inner, math.max(MAX_CONTROL_WIDTH, math.ceil(Style.Line("body") * 14)))
    for i, row in ipairs(parts.fonts) do
        column:Add(row.label, Style.Line("label"), i == 1 and 0 or 14)
        W.FitButton(row.control, controlWidth)
        column:Add(row.control, row.control:GetHeight(), 4)
        PlaceNote(column, row.note, inner)
    end
    -- A live preview of the three fonts.
    local top = column.y + 12
    local cy = top + 10
    for _, text in ipairs(parts.preview) do
        text:ClearAllPoints()
        text:SetPoint("TOPLEFT", frame, "TOPLEFT", column.left + 12, -cy)
        text:Show()
        cy = cy + W.Wrap(text, inner - 24) + 6
    end
    parts.previewBox:Place(column.left, top, inner, cy + 4 - top)
    column.y = cy + 4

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
end

local function LayoutPage(page, width)
    local left, right, listBottom, dividerX = Parts.SideLayout(parts.list, width, 8)
    local y = 8 + parts.header:Layout(left, 8, right) + 8
    local key = parts.section.key
    local frame = parts.frames[key]
    local column = Layout.Column(frame, left + 12, y)
    local inner = right - 24
    if key == "general" then
        W.FitButton(parts.reset, 140)
        column:Add(parts.reset, parts.reset:GetHeight())
        PlaceNote(column, parts.resetNote, inner)
        W.FitCheck(parts.nudge)
        column:Add(parts.nudge, parts.nudge:GetHeight(), 16)
    elseif key == "appearance" then
        LayoutAppearance(column, inner, frame)
    else
        W.FitCheck(parts.minimapShow)
        column:Add(parts.minimapShow, parts.minimapShow:GetHeight())
        W.FitButton(parts.minimapReset, 140)
        column:Add(parts.minimapReset, parts.minimapReset:GetHeight(), 10)
    end
    local bottom = column.y + 12
    parts.header:Frame(left, 8, right, bottom - 8)
    bottom = math.max(bottom, listBottom)
    parts.divider:Place(dividerX, 8, bottom - 8)
    return bottom + 8
end

local function Refresh()
    parts.section = Pages.Sub("settings", SECTIONS)
    local entries = {}
    for _, section in ipairs(SECTIONS) do
        entries[#entries + 1] = { key = section.key, title = ns.Kit.Icon(section.icon) .. section.title, sub = section.sub }
    end
    parts.list:Set(L.SETTINGS, nil, entries, parts.section.key)
    parts.header:Set({ icon = parts.section.icon, name = parts.section.title, line = parts.section.sub })
    for key, frame in pairs(parts.frames) do frame:SetShown(key == parts.section.key) end
    for _, control in ipairs(controls) do control:Update() end
    for i, preset in ipairs(Style.TEXT_PRESETS) do
        W.SelectSubTab(parts.presets[i], ns.db.ui.text == preset[1])
    end
    parts.minimapShow:SetChecked(not ns.db.minimap.hide)
    parts.nudge:SetChecked(ns.db.notify.dungeons)
end

ns.Window.AddTab({ key = "settings", label = L.SETTINGS, hidden = true })
ns.Window.AddPage("settings", { Build = Build, Layout = LayoutPage, Refresh = Refresh,
    Open = function(sub) if sub then ns.db.ui.sub.settings = sub end end })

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

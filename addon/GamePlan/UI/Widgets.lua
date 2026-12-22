-- Game Plan -- UI/Widgets.lua
-- Thin wrappers over Blizzard's own templates, so every page builds controls the same way.
-- Each wrapper creates its frames once; Fit functions resize them to the current text size.

local _, ns = ...
local Style = ns.Style

local W = {}
ns.Widgets = W

-- Text --------------------------------------------------------------------------------------------

function W.Text(parent, role)
    local text = parent:CreateFontString(nil, "OVERLAY")
    text:SetFontObject(Style.Font(role or "body"))
    text:SetJustifyH("LEFT")
    return text
end

-- Gives a text a width and returns the height it needs once wrapped to it.
function W.Wrap(text, width)
    text:SetWidth(width)
    text:SetWordWrap(true)
    return math.ceil(text:GetStringHeight())
end

-- Buttons -----------------------------------------------------------------------------------------

local function UseFonts(button, role)
    local font = Style.Font(role)
    button:SetNormalFontObject(font)
    button:SetHighlightFontObject(font)
    button:SetDisabledFontObject(Style.Font("note"))
end

function W.Button(parent, label, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    UseFonts(button, "button")
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    return button
end

-- Sizes a button to its text: the text's width plus padding, and one line plus padding high.
function W.FitButton(button, minWidth)
    local width = math.ceil(button:GetFontString():GetStringWidth()) + 24
    button:SetSize(math.max(width, minWidth or 0), Style.Line("button") + 8)
end

-- A button that needs a second click within a few seconds, for anything that can't be undone.
local CONFIRM_SECONDS = 4
function W.ConfirmButton(parent, label, confirmLabel, onConfirm)
    local armedAt
    local button
    button = W.Button(parent, label, function()
        local now = GetTime()
        if armedAt and now - armedAt <= CONFIRM_SECONDS then
            armedAt = nil
            button:SetText(label)
            onConfirm()
            return
        end
        armedAt = now
        button:SetText(confirmLabel)
        C_Timer.After(CONFIRM_SECONDS, function()
            if armedAt == now then armedAt = nil; button:SetText(label) end
        end)
    end)
    return button
end

-- A small square button showing a game texture, such as the settings gear in the title bar.
function W.IconButton(parent, texture, tooltip, onClick)
    local button = CreateFrame("Button", nil, parent)
    button:SetNormalTexture(texture)
    button:SetHighlightTexture(texture, "ADD")
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(tooltip)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", GameTooltip_Hide)
    return button
end

-- Check boxes -------------------------------------------------------------------------------------

function W.Check(parent, label, onChange)
    local check = CreateFrame("CheckButton", nil, parent, "UICheckButtonTemplate")
    check.Text:SetFontObject(Style.Font("body"))
    check.Text:SetText(label)
    check:SetScript("OnClick", function(self) onChange(self:GetChecked()) end)
    return check
end

function W.FitCheck(check)
    local size = Style.Line("body") + 4
    check:SetSize(size, size)
end

-- Dropdowns: a button showing the current choice, opening Blizzard's menu ----------------------------

-- choices() returns { { value = , text = }, ... } (or { title = true, text = } for a group
-- heading); get() returns the current value; set(value).
function W.Dropdown(parent, choices, get, set)
    local button
    local function Label()
        for _, choice in ipairs(choices()) do
            if not choice.title and choice.value == get() then return choice.text end
        end
        return tostring(get())      -- a saved choice that's no longer offered still shows its name
    end
    button = W.Button(parent, "", function(self)
        MenuUtil.CreateContextMenu(self, function(_, root)
            local list = choices()
            if root.SetScrollMode and #list > 20 then root:SetScrollMode(400) end
            for _, choice in ipairs(list) do
                if choice.title then
                    -- A group heading, as the website's optgroups. CreateTitle is part of the same
                    -- menu system as MenuUtil; skipped if a client lacks it.
                    if root.CreateTitle then root:CreateTitle(choice.text) end
                else
                    root:CreateRadio(choice.text,
                        function(value) return value == get() end,
                        function(value) set(value); button:SetText(Label()) end,
                        choice.value)
                end
            end
        end)
    end)
    function button:Update() self:SetText(Label()) end
    button:Update()
    return button
end

-- Sliders -----------------------------------------------------------------------------------------

-- The value is applied when the slider is let go, so a change that re-lays out the window
-- doesn't happen on every step of a drag. The label shows the value as it moves.
function W.Slider(parent, min, max, step, format, get, set)
    local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    for _, key in ipairs({ "Low", "High", "Text" }) do slider[key]:SetFontObject(Style.Font("small")) end
    slider.Low:SetText(format:format(min))
    slider.High:SetText(format:format(max))
    slider:SetScript("OnValueChanged", function(self, value)
        self.Text:SetText(format:format(value))
    end)
    slider:SetScript("OnMouseUp", function(self)
        local value = self:GetValue()
        if value ~= get() then set(value) end
    end)
    function slider:Update() self:SetValue(get()); self.Text:SetText(format:format(get())) end
    slider:Update()
    return slider
end

function W.FitSlider(slider, width)
    slider:SetSize(width, 16)
end

-- Tabs --------------------------------------------------------------------------------------------

-- Blizzard's bottom tab. If the template is missing, the same tab is drawn from the game's
-- own tab artwork, as Altoholic Forever does.
local function TabFromArt(parent)
    local tab = CreateFrame("Button", nil, parent)
    for _, part in ipairs({ { "Left", "uiframe-tab-left", "TOPLEFT", -3 }, { "Right", "uiframe-tab-right", "TOPRIGHT", 7 } }) do
        local texture = tab:CreateTexture(nil, "BACKGROUND")
        texture:SetAtlas(part[2], true)
        texture:SetPoint(part[3], part[4], 0)
        tab[part[1]] = texture
    end
    local middle = tab:CreateTexture(nil, "BACKGROUND")
    middle:SetAtlas("_uiframe-tab-center", true)
    middle:SetPoint("TOPLEFT", tab.Left, "TOPRIGHT")
    middle:SetPoint("TOPRIGHT", tab.Right, "TOPLEFT")
    tab:SetFontString(tab:CreateFontString(nil, "OVERLAY"))
    tab.Text = tab:GetFontString()
    tab.Text:SetPoint("CENTER", 0, 2)
    tab:SetHeight(32)
    tab.fromArt = true
    return tab
end

function W.Tab(parent, label, onClick)
    local ok, tab = pcall(CreateFrame, "Button", nil, parent, "PanelTabButtonTemplate")
    if not ok then tab = TabFromArt(parent) end
    tab:SetNormalFontObject(Style.Font("tab"))
    tab:SetHighlightFontObject(Style.Font("tab"))
    tab:SetDisabledFontObject(Style.Font("body"))
    tab:SetText(label)
    tab:SetScript("OnClick", onClick)
    return tab
end

function W.SelectTab(tab, selected)
    if tab.fromArt then
        if selected then tab:Disable() else tab:Enable() end
    elseif selected then
        PanelTemplates_SelectTab(tab)
    else
        PanelTemplates_DeselectTab(tab)
    end
end

function W.FitTab(tab)
    local width = math.ceil(tab:GetFontString():GetStringWidth()) + 32
    tab:SetWidth(math.max(width, 70))
end

-- Sub-tabs: a row of standard buttons, the current one held lit.
function W.SelectSubTab(button, selected)
    if selected then button:LockHighlight() else button:UnlockHighlight() end
    button:SetAlpha(selected and 1 or .55)     -- so the chosen one stands out from the rest
end

-- Text boxes ----------------------------------------------------------------------------------------

-- A one-line box. The value is set when the player presses Enter or Tab or clicks away; Escape
-- puts back what was there. opts: { numeric, maxLetters }. get() and set(text) work on text.
function W.Edit(parent, opts, get, set)
    opts = opts or {}
    local box = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    box:SetAutoFocus(false)
    box:SetFontObject(Style.Font("body"))
    box:SetMaxLetters(opts.maxLetters or 40)
    if opts.numeric then box:SetNumeric(true) end
    box.inset = 6           -- the template's border sits outside the box
    local function Commit(self)
        local text = self:GetText()
        if text ~= tostring(get()) then set(text) end
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnTabPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self:SetText(tostring(get())); self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", Commit)
    -- Never overwrites what the player is typing.
    function box:Update()
        if not self:HasFocus() then self:SetText(tostring(get())) end
    end
    function box:SetLocked(locked)
        if locked then self:Disable() else self:Enable() end
        self:SetTextColor(locked and .6 or 1, locked and .6 or 1, locked and .6 or 1)
    end
    return box
end

-- A box holding text to copy (a web address: the game can't open one). Clicking selects it all,
-- ready for Ctrl+C; typing in it changes nothing.
function W.CopyBox(parent, text)
    local box = W.Edit(parent, { maxLetters = 200 }, function() return text end, function() end)
    box:SetText(text)
    box:SetScript("OnEditFocusGained", function(self) self:SetText(text); self:HighlightText() end)
    box:SetScript("OnTextChanged", function(self, user) if user then self:SetText(text); self:HighlightText() end end)
    box:SetScript("OnEditFocusLost", function(self) self:SetText(text) end)
    return box
end

-- A notes box: several lines, growing with its text. onResize() is called when its height
-- changes, so the page can lay out again.
function W.Notes(parent, get, set, onResize)
    local holder = CreateFrame("Button", nil, parent)
    local back = holder:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, .35)
    local edge = holder:CreateTexture(nil, "BORDER")
    edge:SetPoint("BOTTOMLEFT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetHeight(1)
    edge:SetColorTexture(1, 1, 1, .15)
    local box = CreateFrame("EditBox", nil, holder)
    box:SetMultiLine(true)
    box:SetAutoFocus(false)
    box:SetMaxLetters(2000)
    box:SetFontObject(Style.Font("body"))
    box:SetPoint("TOPLEFT", 6, -5)
    box:SetPoint("TOPRIGHT", -6, -5)
    holder:SetScript("OnClick", function() box:SetFocus() end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function(self)
        if self:GetText() ~= get() then set(self:GetText()) end
    end)
    local lastHeight = 0
    box:SetScript("OnSizeChanged", function(_, _, height)
        if math.abs(height - lastHeight) >= 1 then lastHeight = height; onResize() end
    end)
    holder.box = box
    function holder:Update()
        if not box:HasFocus() then box:SetText(get()) end
    end
    -- Gives the box its width and returns the height it needs: at least three lines.
    function holder:Fit(width)
        box:SetWidth(width - 12)
        local height = math.max(box:GetHeight(), Style.Line("body") * 3) + 10
        self:SetSize(width, height)
        return height
    end
    return holder
end

-- Segmented choice ------------------------------------------------------------------------------

-- A row of small buttons, one lit: options = { { value, label }, ... }; get(), set(value).
function W.Seg(parent, options, get, set)
    local seg = CreateFrame("Frame", nil, parent)
    seg.buttons = {}
    for i, option in ipairs(options) do
        local button = W.Button(seg, option[2], function() set(option[1]) end)
        button.value = option[1]
        seg.buttons[i] = button
    end
    function seg:Update()
        local current = get()
        for _, button in ipairs(self.buttons) do W.SelectSubTab(button, button.value == current) end
    end
    -- Lays the buttons out side by side and returns the width and height used.
    function seg:Fit()
        local x = 0
        for _, button in ipairs(self.buttons) do
            W.FitButton(button, 44)
            button:ClearAllPoints()
            button:SetPoint("TOPLEFT", self, "TOPLEFT", x, 0)
            x = x + button:GetWidth() + 2
        end
        local height = Style.Line("button") + 8
        self:SetSize(x - 2, height)
        return x - 2, height
    end
    return seg
end

-- Locks or unlocks any control: for values the game has confirmed.
function W.SetLocked(control, locked)
    local own = rawget(control, "SetLocked")     -- our edit boxes' own, not a frame method
    if own then own(control, locked)
    elseif locked then control:Disable() else control:Enable() end
end

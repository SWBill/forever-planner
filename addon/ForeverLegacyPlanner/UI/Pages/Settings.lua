-- Forever Legacy Planner -- UI/Pages/Settings.lua
-- Settings, opened from the gear in the header (or right-clicking the minimap button). Laid out as
-- panels like the website, two columns when the window is wide. Each option has a grey line under
-- it saying what it does.

local _, ns = ...
local L = ns.L
local UI, W, Fonts, Theme = ns.UI, ns.W, ns.Fonts, ns.Theme
local C = Theme.c

local function FontItems()
    local items = {}
    for _, f in ipairs(Fonts.List()) do
        table.insert(items, { value = f.key, text = f.name, path = f.path, group = f.group, groupName = Fonts.GroupName(f.group) })
    end
    return items
end

local function Changed()
    ns.Fire("STYLE")
end

local function Appearance(body, width)
    local col = W.Column(body, 0, 0, width)
    local ui = ns.db.ui
    local fieldW = math.min(width, math.max(320, math.ceil(Fonts.Size("body") * 18)))   -- grows with the text
    local items = FontItems()
    for _, slot in ipairs({ { "body", L.SET_FONT_BODY, L.SET_FONT_BODY_NOTE }, { "heading", L.SET_FONT_HEADING, L.SET_FONT_HEADING_NOTE },
        { "number", L.SET_FONT_NUMBER, L.SET_FONT_NUMBER_NOTE } }) do
        local dd = W.Dropdown(body, { width = fieldW, items = items, value = ui.fonts[slot[1]], fontPreview = true,
            onChange = function(v) ui.fonts[slot[1]] = v; Changed() end })
        local f = W.Field(body, slot[2], dd, slot[3], width)
        col:Add(f, f:GetHeight(), 16)
    end

    -- text size: the four presets, and a slider for anything in between
    local holder = CreateFrame("Frame", nil, body)
    local presets = {}
    for _, p in ipairs(Fonts.PRESETS) do table.insert(presets, { value = p[1], text = L[p[2]] }) end
    local seg = W.Seg(holder, presets, ui.textSize, function(v) ui.textSize = v; Changed() end)
    seg:SetPoint("TOPLEFT")
    local slider = W.Slider(holder, { min = Fonts.MIN, max = Fonts.MAX, step = 1, value = ui.textSize, width = fieldW,
        onChange = function(v) if v ~= ui.textSize then ui.textSize = v; Changed() end end })
    slider:SetPoint("TOPLEFT", seg, "BOTTOMLEFT", 0, -8)
    holder:SetSize(fieldW, seg:GetHeight() + 8 + slider:GetHeight())
    local f = W.Field(body, L.SET_TEXT_SIZE, holder, L.SET_TEXT_SIZE_NOTE, width)
    col:Add(f, f:GetHeight(), 16)

    local scale = W.Slider(body, { min = 50, max = 150, step = 5, value = ui.scale, width = fieldW,
        format = function(v) return v .. "%" end,
        onChange = function(v) if v ~= ui.scale then ui.scale = v; Changed() end end })
    f = W.Field(body, L.SET_SCALE, scale, L.SET_SCALE_NOTE, width)
    col:Add(f, f:GetHeight(), 16)

    local check = W.Check(body, L.SET_CLASSCOLOUR, ui.classColour, function(on) ui.classColour = on end)
    col:Add(check, check:GetHeight(), 16)
    local n = W.Text(body, "note", L.SET_CLASSCOLOUR_NOTE, { width = width })
    col:Add(n, W.TextHeight(n), 4)

    -- preview, in every role
    local lab = W.Text(body, "label", L.SET_PREVIEW)
    col:Add(lab, W.TextHeight(lab), 18)
    local box = W.Box(body, { radius = Theme.radius.field, fill = C.sunk })
    local h1 = W.Text(box, "h2", L.TITLE)
    h1:SetPoint("TOPLEFT", 12, -10)
    local line = W.Text(box, "body", L.SET_PREVIEW_TEXT, { width = width - 24 })
    line:SetPoint("TOPLEFT", h1, "BOTTOMLEFT", 0, -6)
    local num = W.Text(box, "stat", "42 / 65")
    num:SetPoint("TOPLEFT", line, "BOTTOMLEFT", 0, -6)
    box:SetSize(width, 10 + W.TextHeight(h1) + 6 + W.TextHeight(line) + 6 + W.TextHeight(num) + 12)
    col:Add(box, box:GetHeight(), 6)
    return col.y
end

local function Window(body, width)
    local col = W.Column(body, 0, 0, width)
    local b = W.Button(body, L.SET_RESET_WINDOW, { confirm = true, onClick = function() UI.ResetWindow() end })
    col:Add(b, b:GetHeight(), 0)
    local n = W.Text(body, "note", L.SET_RESET_WINDOW_NOTE, { width = width })
    col:Add(n, W.TextHeight(n), 6)
    return col.y
end

local function Minimap(body, width)
    local col = W.Column(body, 0, 0, width)
    local check = W.Check(body, L.SET_MINIMAP_SHOW, ns.db.minimap.show, function(on)
        ns.db.minimap.show = on; ns.Fire("MINIMAP")
    end)
    col:Add(check, check:GetHeight(), 0)
    local n = W.Text(body, "note", L.SET_MINIMAP_SHOW_NOTE, { width = width })
    col:Add(n, W.TextHeight(n), 4)
    local b = W.Button(body, L.SET_MINIMAP_RESET, { small = true, onClick = function() ns.Minimap.ResetPosition() end })
    col:Add(b, b:GetHeight(), 12)
    return col.y
end

local function About(body, width)
    local t = W.Text(body, "note", string.format(L.SET_ABOUT_TEXT, ns.VERSION), { width = width })
    t:SetPoint("TOPLEFT")
    return W.TextHeight(t)
end

local function Build(parent, width)
    local two = width >= 900
    local gap = Theme.pad.gap
    local colW = two and math.floor((width - gap) / 2) or width
    local left = W.Column(parent, 0, 0, colW)
    local right = two and W.Column(parent, colW + gap, 0, colW) or left
    local function Add(c, panel) c:Add(panel, panel:GetHeight(), gap) end
    Add(left, W.Panel(parent, colW, { title = L.SET_APPEARANCE, note = L.SET_APPEARANCE_NOTE, id = "set:appearance", onToggle = UI.Refresh }, Appearance))
    Add(right, W.Panel(parent, colW, { title = L.SET_WINDOW, id = "set:window", onToggle = UI.Refresh }, Window))
    Add(right, W.Panel(parent, colW, { title = L.SET_MINIMAP, id = "set:minimap", onToggle = UI.Refresh }, Minimap))
    Add(right, W.Panel(parent, colW, { title = L.SET_SOURCES, note = L.SET_SOURCES_NOTE, id = "set:sources", onToggle = UI.Refresh }))
    Add(right, W.Panel(parent, colW, { title = L.SET_ABOUT, id = "set:about", onToggle = UI.Refresh }, About))
    return math.max(left.y, right.y)
end

UI.Register("settings", { label = L.SETTINGS, build = Build, hiddenFromTabs = true })

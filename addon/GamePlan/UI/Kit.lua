-- Game Plan -- UI/Kit.lua
-- Pieces the pages share: colours, class and race icons, pools of repeated frames, tables, and the
-- points track. The website's pills and chips become coloured text, as in Blizzard's own panels.

local _, ns = ...
local Master, Style, W = ns.Master, ns.Style, ns.Widgets

local Kit = {}
ns.Kit = Kit

-- Colours ----------------------------------------------------------------------------------------

-- Status colours, matching the website's: done/ok green, planned blue, warnings amber, bad red.
Kit.COLORS = {
    done = "5fd068", ok = "5fd068", got = "5fd068",
    plan = "6fb6ff",
    short = "e8b04a", warn = "e8b04a",
    bad = "ff6b5e",
    muted = "8c8c8c",
    gold = "ffd100",
}

function Kit.Color(kind, text)
    return "|cff" .. (Kit.COLORS[kind] or kind) .. text .. "|r"
end

local CLASS_HEX = {}
for _, class in ipairs(Master.CLASSES) do CLASS_HEX[class[1]] = class[2]:sub(2) end

-- The class colour as r, g, b, from the website's class colours.
function Kit.ClassRGB(cls)
    local hex = CLASS_HEX[cls] or "ffffff"
    return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

function Kit.ClassName(cls, text)
    return "|cff" .. (CLASS_HEX[cls] or "ffffff") .. text .. "|r"
end

-- Icons, as inline text so they size and wrap with it --------------------------------------------

-- A space that never breaks a line, so an icon stays with its name. The game's fonts lack some
-- symbols (an arrow drew as a square), so the arrow is the game's own small arrow texture.
Kit.NBSP = "\194\160"
Kit.ARROW = "|TInterface\\ChatFrame\\ChatFrameExpandArrow:0|t"

local CLASS_TOKEN = {}
for _, class in ipairs(Master.CLASSES) do CLASS_TOKEN[class[1]] = class[1]:upper() end

function Kit.ClassIcon(cls, size)
    local coords = rawget(_G, "CLASS_ICON_TCOORDS")
    local t = coords and coords[CLASS_TOKEN[cls]]
    if not t then return "" end
    size = size or Style.Line("body") - 2
    return ("|TInterface\\TargetingFrame\\UI-Classes-Circles:%d:%d:0:0:256:256:%d:%d:%d:%d|t" .. Kit.NBSP):format(size, size,
        math.floor(t[1] * 256), math.floor(t[2] * 256), math.floor(t[3] * 256), math.floor(t[4] * 256))
end

-- Race icons are atlases named after the race, lower case and without spaces (as AltStable found
-- on Forever, Skyborne included); Undead's is "undead".
function Kit.RaceIcon(race, size)
    if not race or race == "" then return "" end
    size = size or Style.Line("body") - 2
    return ("|A:raceicon-%s-male:%d:%d|a" .. Kit.NBSP):format((race:lower():gsub("[^a-z]", "")), size, size)
end

-- Pools ------------------------------------------------------------------------------------------

-- Repeated frames made on first need and kept: Get(i) gives the i-th, made with create(i) if new;
-- HideFrom(n) hides the n-th and after. Nothing is ever thrown away, so a page that shows the same
-- data again creates nothing.
function Kit.Pool(create)
    local pool = { items = {} }
    function pool:Get(i)
        local item = self.items[i]
        if not item then
            item = create(i)
            self.items[i] = item
        end
        return item
    end
    function pool:HideFrom(n)
        for i = n, #self.items do self.items[i]:Hide() end
    end
    return pool
end

-- A texture showing a Blizzard atlas over the whole of `parent`, or a plain colour if this client
-- doesn't have that atlas.
function Kit.Atlas(parent, atlas, fallback, layer)
    local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetAllPoints()
    if not texture:SetAtlas(atlas) then texture:SetColorTexture(unpack(fallback)) end
    return texture
end

-- Tables -----------------------------------------------------------------------------------------

-- A table of text cells with a header. columns = { { header, wrap = true, min = px }, ... }; a
-- wrap column gives up width when the table is too wide and wraps its text instead.
-- table:SetRows(rows) with rows = { { cells = { text, ... }, onClick, data, group = text }, ... };
-- a group row is a full-width label (with `sub`, a lighter one: a stop under a category);
-- `tooltip(GameTooltip)` fills a tooltip when the row is pointed at. table:Layout(width) returns
-- the height used.
-- onDrag(from, to), if given, lets the player drag rows to reorder them.
function Kit.Table(parent, columns, onClick, onDrag)
    local tbl = { columns = columns, rows = {} }
    local frame = CreateFrame("Frame", nil, parent)
    tbl.frame = frame

    tbl.headers = {}
    for i, column in ipairs(columns) do
        local text = W.Text(frame, "label")
        text:SetText(column.header or "")
        tbl.headers[i] = text
    end
    tbl.band = frame:CreateTexture(nil, "BACKGROUND")
    tbl.band:SetColorTexture(0, 0, 0, .35)
    tbl.rule = frame:CreateTexture(nil, "ARTWORK")
    tbl.rule:SetColorTexture(1, .82, 0, .3)

    tbl.pool = Kit.Pool(function()
        local row = CreateFrame("Button", nil, frame)
        row.cells = {}
        for i = 1, #columns do row.cells[i] = W.Text(row, columns[i].role or "body") end
        row.group = W.Text(row, "label")
        row.groupBand = row:CreateTexture(nil, "BACKGROUND", nil, -1)
        row.groupBand:SetAllPoints()
        row.groupBand:SetTexture("Interface\\Buttons\\WHITE8X8")
        row.groupBand:SetGradient("HORIZONTAL", CreateColor(1, .82, 0, .12), CreateColor(1, .82, 0, 0))
        row.stripe = row:CreateTexture(nil, "BACKGROUND", nil, -2)
        row.stripe:SetAllPoints()
        row.stripe:SetColorTexture(1, 1, 1, .035)
        row.highlight = Kit.Atlas(row, "auctionhouse-ui-row-highlight", { 1, 1, 1, .08 })
        row.highlight:Hide()
        row.selected = Kit.Atlas(row, "auctionhouse-ui-row-select", { 1, .82, 0, .12 })
        row.selected:Hide()
        row:SetScript("OnEnter", function(self)
            if self.clickable then self.highlight:Show() end
            if self.tooltip then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                self.tooltip(GameTooltip)
                GameTooltip:Show()
            end
        end)
        row:SetScript("OnLeave", function(self)
            self.highlight:Hide()
            if self.tooltip then GameTooltip:Hide() end
        end)
        if onClick then row:RegisterForClicks("LeftButtonUp", "RightButtonUp") end
        row:SetScript("OnClick", function(self, button)
            if tbl.dragged then return end      -- the end of a drag isn't a click
            if self.data and onClick then onClick(self.data, button) end
        end)
        if onDrag then
            row:RegisterForDrag("LeftButton")
            row:SetScript("OnDragStart", function(self) tbl:StartDrag(self.index) end)
            row:SetScript("OnDragStop", function() tbl:StopDrag() end)
        end
        return row
    end)

    function tbl:SetRows(rows)
        self.rows = rows
        for i, spec in ipairs(rows) do
            local row = self.pool:Get(i)
            row.index = i
            row.data = spec.data
            row.tooltip = spec.tooltip
            row.group:SetFontObject(Style.Font(spec.sub and "body" or "label"))
            row.groupBand:SetAlpha(spec.sub and .5 or 1)
            row.clickable = spec.data ~= nil and onClick ~= nil
            row.selected:SetShown(spec.selected == true)
            row.stripe:SetShown(i % 2 == 0 and not spec.group)
            row.group:SetShown(spec.group ~= nil)
            row.groupBand:SetShown(spec.group ~= nil)
            row.group:SetText(spec.group or "")
            for c, cell in ipairs(row.cells) do
                cell:SetShown(spec.group == nil)
                cell:SetText(spec.cells and spec.cells[c] or "")
            end
            row:Show()
        end
        self.pool:HideFrom(#rows + 1)
    end

    -- Column widths from what's in them; wrap columns shrink (not below their min) to fit.
    function tbl:Layout(width)
        local gap = 12
        local widths, total = {}, 0
        for c, column in ipairs(columns) do
            local w = math.ceil(self.headers[c]:GetStringWidth())
            for i, spec in ipairs(self.rows) do
                if not spec.group then
                    local cell = self.pool.items[i].cells[c]
                    cell:SetWidth(0)
                    cell:SetWordWrap(false)
                    w = math.max(w, math.ceil(cell:GetStringWidth()))
                end
            end
            widths[c] = math.max(w, column.min or 0)
            total = total + widths[c] + (c > 1 and gap or 0)
        end
        if total > width then
            local flexible = 0
            for c, column in ipairs(columns) do
                if column.wrap then flexible = flexible + widths[c] - (column.min or 40) end
            end
            local over = total - width
            if flexible > 0 then
                for c, column in ipairs(columns) do
                    if column.wrap then
                        local room = widths[c] - (column.min or 40)
                        widths[c] = widths[c] - math.min(room, math.ceil(over * room / flexible))
                    end
                end
            end
        end

        local x, lineHeight = 0, Style.Line("label")
        for c, header in ipairs(self.headers) do
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 4, 0)
            header:SetWidth(widths[c])
            x = x + widths[c] + gap
        end
        local y = lineHeight + 4
        self.band:ClearAllPoints()
        self.band:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, 3)
        self.band:SetSize(width, y - 1)
        self.rule:ClearAllPoints()
        self.rule:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
        self.rule:SetSize(width, 1)
        y = y + 3
        for i, spec in ipairs(self.rows) do
            local row = self.pool.items[i]
            local height
            if spec.group then
                row.group:ClearAllPoints()
                row.group:SetPoint("TOPLEFT", row, "TOPLEFT", 4, -6)
                height = W.Wrap(row.group, width - 8) + 10
            else
                height = 0
                x = 0
                for c, cell in ipairs(row.cells) do
                    cell:ClearAllPoints()
                    cell:SetPoint("TOPLEFT", row, "TOPLEFT", x + 4, -3)
                    height = math.max(height, W.Wrap(cell, widths[c]))
                    x = x + widths[c] + gap
                end
                height = height + 6
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", frame, "TOPLEFT", 0, -y)
            row:SetSize(width, height)
            y = y + height
        end
        frame:SetSize(width, y)
        return y
    end

    -- Dragging: a line shows where the row will go; listening for the cursor only during a drag.
    local marker = frame:CreateTexture(nil, "OVERLAY")
    marker:SetColorTexture(1, .82, 0, .9)
    marker:Hide()

    -- Where a row dragged from `from` would land, given the row under the cursor.
    local function Target(from, over, upper)
        if not over or over == from then return from end
        if over < from then return upper and over or over + 1 end
        return upper and over - 1 or over
    end

    function tbl:StartDrag(index)
        self.dragFrom = index
        frame:SetScript("OnUpdate", function()
            local over, upper = self:RowAtCursor()
            local to = Target(index, over, upper)
            local row = self.pool.items[to]
            if to == index or not row then marker:Hide(); return end
            marker:ClearAllPoints()
            marker:SetPoint(to < index and "BOTTOMLEFT" or "TOPLEFT", row, to < index and "TOPLEFT" or "BOTTOMLEFT")
            marker:SetSize(row:GetWidth(), 2)
            marker:Show()
        end)
    end

    function tbl:StopDrag()
        frame:SetScript("OnUpdate", nil)
        marker:Hide()
        local from = self.dragFrom
        self.dragFrom = nil
        if not from then return end
        self.dragged = true
        C_Timer.After(0, function() self.dragged = false end)
        local over, upper = self:RowAtCursor()
        local to = Target(from, over, upper)
        if to ~= from then onDrag(from, to) end
    end

    -- The row under the cursor's height, for dragging: its index, and whether the cursor is in its
    -- upper half.
    function tbl:RowAtCursor()
        local _, cursorY = GetCursorPosition()
        for i = 1, #self.rows do
            local row = self.pool.items[i]
            local top, bottom = row:GetTop(), row:GetBottom()
            if top and bottom then
                local y = cursorY / row:GetEffectiveScale()
                if y <= top and y >= bottom then return i, y > (top + bottom) / 2 end
            end
        end
    end

    return tbl
end

-- The points track -------------------------------------------------------------------------------

-- A bar out of `total`, filled to earned (solid) and planned (lighter), with marks.
function Kit.Track(parent)
    local track = { frame = CreateFrame("Frame", nil, parent) }
    local frame = track.frame
    local back = frame:CreateTexture(nil, "BACKGROUND")
    back:SetAllPoints()
    back:SetColorTexture(0, 0, 0, .45)
    local BAR = "Interface\\TargetingFrame\\UI-StatusBar"
    local planned = frame:CreateTexture(nil, "BORDER")
    planned:SetTexture(BAR)
    planned:SetVertexColor(.43, .71, 1, .55)
    local earned = frame:CreateTexture(nil, "ARTWORK")
    earned:SetTexture(BAR)
    earned:SetVertexColor(.37, .82, .41, 1)
    -- A thin frame around the bar.
    local edges = {}
    for i = 1, 4 do
        edges[i] = frame:CreateTexture(nil, "OVERLAY", nil, -1)
        edges[i]:SetColorTexture(.58, .52, .38, .6)
    end
    edges[1]:SetPoint("TOPLEFT", -1, 1); edges[1]:SetPoint("TOPRIGHT", 1, 1); edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT", -1, -1); edges[2]:SetPoint("BOTTOMRIGHT", 1, -1); edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT", -1, 1); edges[3]:SetPoint("BOTTOMLEFT", -1, -1); edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT", 1, 1); edges[4]:SetPoint("BOTTOMRIGHT", 1, -1); edges[4]:SetWidth(1)
    track.marks = Kit.Pool(function()
        local mark = { line = frame:CreateTexture(nil, "OVERLAY"), text = W.Text(frame, "small") }
        mark.line:SetColorTexture(1, 1, 1, .5)
        function mark:Hide() self.line:Hide(); self.text:Hide() end
        function mark:Show() self.line:Show(); self.text:Show() end
        return mark
    end)

    -- marks = { { at, text, above }, ... }; a mark with `above` has its label over the bar, so two
    -- marks close together (the spending cap at 16, the first reward at 15) don't overlap.
    function track:Set(total, earnedValue, plannedValue, marks)
        self.total, self.earned, self.planned, self.markList = total, earnedValue, plannedValue, marks
        for i, spec in ipairs(marks) do
            local mark = self.marks:Get(i)
            mark.text:SetText(spec[2])
            mark:Show()
        end
        self.marks:HideFrom(#marks + 1)
    end

    function track:Layout(width)
        local barHeight = math.max(10, Style.Line("small") - 4)
        frame:SetSize(width, barHeight)
        local function At(value) return math.floor(width * math.min(value, self.total) / self.total) end
        earned:ClearAllPoints()
        earned:SetPoint("TOPLEFT")
        earned:SetSize(math.max(1, At(self.earned)), barHeight)
        earned:SetShown(self.earned > 0)
        planned:ClearAllPoints()
        planned:SetPoint("TOPLEFT")
        planned:SetSize(math.max(1, At(self.planned)), barHeight)
        planned:SetShown(self.planned > 0)
        for i, spec in ipairs(self.markList) do
            local mark = self.marks.items[i]
            mark.line:ClearAllPoints()
            mark.line:SetPoint("TOPLEFT", frame, "TOPLEFT", At(spec[1]), 2)
            mark.line:SetSize(1, barHeight + 4)
            mark.text:ClearAllPoints()
            if spec[3] then
                mark.line:ClearAllPoints()
                mark.line:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", At(spec[1]), -2)
                mark.text:SetPoint("BOTTOM", mark.line, "TOP", 0, 1)
            else
                mark.text:SetPoint("TOP", mark.line, "BOTTOM", 0, -1)
            end
        end
        local above = false
        for _, spec in ipairs(self.markList) do if spec[3] then above = true end end
        self.above = above and (Style.Line("small") + 2) or 0
        return barHeight + Style.Line("small") + 4 + self.above
    end

    return track
end

-- Form fields: a small label over a control ------------------------------------------------------

function Kit.Field(parent, label, control)
    local field = { label = W.Text(parent, "label"), control = control }
    field.label:SetText(label)
    return field
end

-- Places fields left to right, wrapping to a new line, each `fieldWidth` wide. A label may wrap
-- (a "from the game" marker), so each line of fields is as tall as its tallest label.
function Kit.FlowFields(column, fields, width, fieldWidth, indent)
    indent = indent or 0
    local perLine = math.max(1, math.floor((width + 12) / (fieldWidth + 12)))
    local controlHeight = Style.Line("button") + 8
    local shown = {}
    for _, field in ipairs(fields) do
        if field.shown ~= false then shown[#shown + 1] = field
        else field.label:Hide(); field.control:Hide() end
    end
    local y = column.y + (column.first and 0 or 10)
    for first = 1, #shown, perLine do
        local labelHeight = Style.Line("label")
        for i = first, math.min(first + perLine - 1, #shown) do
            labelHeight = math.max(labelHeight, W.Wrap(shown[i].label, fieldWidth))
        end
        for i = first, math.min(first + perLine - 1, #shown) do
            local field, x = shown[i], indent + (i - first) * (fieldWidth + 12)
            field.label:ClearAllPoints()
            field.label:SetPoint("TOPLEFT", column.parent, "TOPLEFT", column.left + x, -y)
            field.label:Show()
            local control = field.control
            control:ClearAllPoints()
            control:SetPoint("TOPLEFT", column.parent, "TOPLEFT", column.left + x + (control.inset or 0), -(y + labelHeight + 2))
            control:SetSize(fieldWidth - (control.inset or 0) * 2, controlHeight)
            control:Show()
        end
        y = y + labelHeight + 2 + controlHeight + 12
    end
    column.first = false
    column.y = #shown > 0 and (y - 12) or column.y
    return column.y
end

-- Cards -----------------------------------------------------------------------------------------

-- A framed panel with an optional header band, drawn with textures on `parent` itself so it
-- always sits behind the page's text and controls. Placed by Layout's BeginCard and EndCard.
local CARD_BG_TOP, CARD_BG_BOTTOM = { .15, .14, .13, .78 }, { .07, .07, .08, .78 }
local CARD_EDGE = { .58, .52, .38, .55 }

local function Fill(texture, r, g, b, a)
    texture:SetTexture("Interface\\Buttons\\WHITE8X8")
    texture:SetVertexColor(r, g, b, a)
end

function Kit.Card(parent, title)
    local card = { parent = parent, edges = {} }
    card.bg = parent:CreateTexture(nil, "BACKGROUND", nil, -8)
    card.bg:SetTexture("Interface\\Buttons\\WHITE8X8")
    card.bg:SetGradient("VERTICAL", CreateColor(unpack(CARD_BG_BOTTOM)), CreateColor(unpack(CARD_BG_TOP)))
    for i = 1, 4 do
        card.edges[i] = parent:CreateTexture(nil, "BORDER", nil, 2)
        Fill(card.edges[i], unpack(CARD_EDGE))
    end
    card.band = parent:CreateTexture(nil, "BACKGROUND", nil, -7)
    card.band:SetTexture("Interface\\Buttons\\WHITE8X8")
    card.bandLine = parent:CreateTexture(nil, "BORDER", nil, 1)
    card.heading = W.Text(parent, "heading")
    card.note = W.Text(parent, "note")
    card.note:SetJustifyH("RIGHT")

    function card:SetTitle(text) self.title = text; self.heading:SetText(text or "") end
    function card:SetNote(text) self.note:SetText(text or "") end
    -- The header band's colour: gold by default, a class colour for a character.
    function card:SetAccent(r, g, b)
        self.band:SetGradient("HORIZONTAL", CreateColor(r, g, b, .22), CreateColor(r, g, b, 0))
        Fill(self.bandLine, r, g, b, .4)
    end
    function card:HeaderHeight()
        return self.title and (Style.Line("heading") + 12) or 0
    end
    function card:Place(x, y, width, height)
        local p = self.parent
        self.bg:ClearAllPoints()
        self.bg:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y)
        self.bg:SetSize(width, height)
        local e = self.edges
        e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y); e[1]:SetSize(width, 1)
        e[2]:ClearAllPoints(); e[2]:SetPoint("TOPLEFT", p, "TOPLEFT", x, -(y + height - 1)); e[2]:SetSize(width, 1)
        e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y); e[3]:SetSize(1, height)
        e[4]:ClearAllPoints(); e[4]:SetPoint("TOPLEFT", p, "TOPLEFT", x + width - 1, -y); e[4]:SetSize(1, height)
        local header = self:HeaderHeight()
        local hasHeader = header > 0
        self.band:SetShown(hasHeader)
        self.bandLine:SetShown(hasHeader)
        self.heading:SetShown(hasHeader)
        self.note:SetShown(hasHeader and (self.note:GetText() or "") ~= "")
        if hasHeader then
            self.band:ClearAllPoints()
            self.band:SetPoint("TOPLEFT", p, "TOPLEFT", x + 1, -(y + 1))
            self.band:SetSize(width - 2, header - 1)
            self.bandLine:ClearAllPoints()
            self.bandLine:SetPoint("TOPLEFT", p, "TOPLEFT", x + 1, -(y + header))
            self.bandLine:SetSize(width - 2, 1)
            self.note:SetWidth(0)
            local noteWidth = (self.note:GetText() or "") ~= "" and math.ceil(self.note:GetStringWidth()) + 8 or 0
            self.heading:ClearAllPoints()
            self.heading:SetPoint("TOPLEFT", p, "TOPLEFT", x + 12, -(y + 7))
            self.heading:SetWidth(width - 24 - noteWidth)
            self.heading:SetWordWrap(false)
            self.note:ClearAllPoints()
            self.note:SetPoint("TOPRIGHT", p, "TOPLEFT", x + width - 12, -(y + 7 + Style.Line("heading") - Style.Line("note")))
        end
        for _, t in ipairs({ self.bg, e[1], e[2], e[3], e[4] }) do t:Show() end
    end
    function card:Hide()
        for _, t in ipairs({ self.bg, self.band, self.bandLine, self.heading, self.note }) do t:Hide() end
        for _, t in ipairs(self.edges) do t:Hide() end
    end
    card:SetAccent(1, .82, 0)
    card:SetTitle(title)
    return card
end

-- A small card for one number: an icon, a coloured top edge, a label, the value and a detail
-- line. stat.label, stat.value and stat.detail are the texts; stat:Place(x, y, width) returns
-- the height used.
function Kit.Stat(parent, icon, r, g, b)
    local stat = { card = Kit.Card(parent), label = W.Text(parent, "label"), value = W.Text(parent, "heading"), detail = W.Text(parent, "note") }
    stat.icon = parent:CreateTexture(nil, "ARTWORK")
    stat.icon:SetTexture(icon)
    function stat:SetIcon(texture) self.icon:SetTexture(texture) end
    stat.icon:SetTexCoord(.08, .92, .08, .92)
    stat.accent = parent:CreateTexture(nil, "BORDER", nil, 3)
    Fill(stat.accent, r, g, b, .9)
    function stat:Measure(width)
        local size = Style.Line("heading") * 2
        local textWidth = width - size - 28
        return math.max(size, W.Wrap(self.label, textWidth) + W.Wrap(self.value, textWidth) + W.Wrap(self.detail, textWidth) + 4) + 20
    end
    function stat:Place(x, y, width, height)
        local size = Style.Line("heading") * 2
        self.card:Place(x, y, width, height)
        self.accent:ClearAllPoints()
        self.accent:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 1, -(y + 1))
        self.accent:SetSize(width - 2, 2)
        self.icon:ClearAllPoints()
        self.icon:SetPoint("TOPLEFT", parent, "TOPLEFT", x + 10, -(y + 12))
        self.icon:SetSize(size, size)
        local tx = x + size + 18
        self.label:ClearAllPoints()
        self.label:SetPoint("TOPLEFT", parent, "TOPLEFT", tx, -(y + 10))
        self.value:ClearAllPoints()
        self.value:SetPoint("TOPLEFT", self.label, "BOTTOMLEFT", 0, -2)
        self.detail:ClearAllPoints()
        self.detail:SetPoint("TOPLEFT", self.value, "BOTTOMLEFT", 0, -2)
    end
    return stat
end

-- Effort tag colours, as on the website: Quick green to Huge red.
Kit.EFFORT_COLORS = { q = "5fd068", m = "e8d44a", b = "e8964a", h = "ff6b5e" }

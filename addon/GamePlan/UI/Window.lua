-- Game Plan -- UI/Window.lua
-- The main window: Blizzard's portrait frame, tabs along the bottom, and the page lifecycle
-- (ADDON_DESIGN.md 3.3). A page's own sub-pages are tabs inside its cards (8.0), so the window has
-- none of its own. Nothing is created until the window first opens.

local _, ns = ...
local L, Style, W = ns.L, ns.Style, ns.Widgets

local Window = {}
ns.Window = Window

local DEFAULT_WIDTH, DEFAULT_HEIGHT = 900, 620
local MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT = 640, 420, 1800, 1300
local TITLE_HEIGHT = 24      -- the portrait frame's title bar
local SCROLLBAR_SPACE = 28

local tabs = {}              -- in display order: { key, label, shown, hidden, button }
local tabsByKey = {}
local pages = {}             -- tab key -> page
local current = {}           -- { tab = spec }
local frame, inset, scroll, child, errorNote
local layoutPending = false

-- Registration (done by page files as they load) -----------------------------------------------

-- spec = { key, label, shown = function, hidden = true }
-- `hidden` tabs (Settings) have no tab button; `shown` hides a tab while it returns false.
function Window.AddTab(spec)
    tabs[#tabs + 1] = spec
    tabsByKey[spec.key] = spec
end

-- page = { Build(frame), Refresh(frame), Layout(frame, width) -> height, Open(sub) }. Refresh
-- puts the current data in (it may take more frames from a pool); Layout then places everything.
-- Open(sub), if the page has it, picks one of its own tabs when the window is told to show it.
function Window.AddPage(id, page)
    pages[id] = page
end

function Window.HasPage(id)
    return pages[id] ~= nil
end

local function PageId(tab)
    return tab.key
end

local function TabShown(tab)
    return not tab.hidden and (not tab.shown or tab.shown())
end

-- Runs a page step. An error goes to the game's error handler; the return says if it worked.
local function Try(fn, ...)
    local args, count = { ... }, select("#", ...)
    return xpcall(function() return fn(unpack(args, 1, count)) end, geterrorhandler())
end

-- Placing the window -----------------------------------------------------------------------------

local function SavePosition()
    local point, _, relativePoint, x, y = frame:GetPoint(1)
    ns.db.ui.pos = { point = point, relativePoint = relativePoint, x = x, y = y }
end

local function Place()
    local ui = ns.db.ui
    frame:SetScale(Style.WindowScale())
    frame:SetSize(ui.width or DEFAULT_WIDTH, ui.height or DEFAULT_HEIGHT)
    frame:ClearAllPoints()
    if ui.pos then
        frame:SetPoint(ui.pos.point, UIParent, ui.pos.relativePoint, ui.pos.x, ui.pos.y)
    else
        frame:SetPoint("CENTER")
    end
end

-- Resizing from the grip. Done by hand rather than with StartSizing, which on a window anchored
-- by its centre, and scaled, could jump to a far larger size the moment the grip was pressed.
-- The top left corner stays put; the size follows the pointer, inside the bounds and the screen.

local sizing

local function StopResize(grip)
    if not sizing then return end
    sizing = nil
    grip:SetScript("OnUpdate", nil)
    ns.db.ui.width, ns.db.ui.height = math.floor(frame:GetWidth()), math.floor(frame:GetHeight())
    SavePosition()
end

local function FollowPointer(grip)
    if not IsMouseButtonDown("LeftButton") then return StopResize(grip) end
    local scale = frame:GetEffectiveScale()
    local x, y = GetCursorPosition()
    local screenWidth = UIParent:GetWidth() * UIParent:GetEffectiveScale() / scale
    local width = sizing.width + x / scale - sizing.x
    local height = sizing.height + sizing.y - y / scale
    width = math.max(MIN_WIDTH, math.min(width, MAX_WIDTH, screenWidth - sizing.left))
    height = math.max(MIN_HEIGHT, math.min(height, MAX_HEIGHT, sizing.top))
    frame:SetSize(math.floor(width), math.floor(height))
end

local function StartResize(grip)
    local scale = frame:GetEffectiveScale()
    local left, top = frame:GetLeft(), frame:GetTop()
    if not (left and top) then return end
    frame:ClearAllPoints()
    frame:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", left, top)
    local x, y = GetCursorPosition()
    sizing = { x = x / scale, y = y / scale, width = frame:GetWidth(), height = frame:GetHeight(), left = left, top = top }
    grip:SetScript("OnUpdate", FollowPointer)
end

-- Laying out the window's own parts ---------------------------------------------------------------

local function PageWidth()
    return math.floor(frame:GetWidth() - 10 - 16 - SCROLLBAR_SPACE)
end

local function LayoutTabs()
    local previous
    for _, tab in ipairs(tabs) do
        local button = tab.button
        if button then
            local shown = TabShown(tab)
            button:SetShown(shown)
            if shown then
                W.FitTab(button)
                button:ClearAllPoints()
                if previous then
                    button:SetPoint("TOPLEFT", previous, "TOPRIGHT", 3, 0)
                else
                    button:SetPoint("TOPLEFT", frame, "BOTTOMLEFT", 11, 2)
                end
                W.SelectTab(button, tab == current.tab)
                previous = button
            end
        end
    end
end

local function LayoutChrome()
    LayoutTabs()
    local band = 36           -- room under the title bar, clear of the portrait
    inset:ClearAllPoints()
    inset:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -(TITLE_HEIGHT + band))
    inset:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -6, 4)
end

-- Pages ------------------------------------------------------------------------------------------

local function LayoutPage(page)
    local width = PageWidth()
    local ok, height = Try(page.Layout, page.frame, width)
    if not ok then height = 0 end
    page.frame:SetSize(width, height)
    page.width, page.stale = width, false
    child:SetSize(width, math.max(1, height))
end

local function ShowPage(keepScroll)
    local id = PageId(current.tab)
    for otherId, other in pairs(pages) do
        if other.frame and otherId ~= id then other.frame:Hide() end
    end
    errorNote:Hide()
    local page = pages[id]
    if not page then return end
    if not page.frame then
        page.frame = CreateFrame("Frame", nil, child)
        page.frame:SetPoint("TOPLEFT")
        if not Try(page.Build, page.frame) then
            -- Built again next time; the frames made so far are hidden, not reused.
            page.frame:Hide()
            page.frame = nil
            errorNote:SetText(L.PAGE_ERROR)
            errorNote:Show()
            return
        end
    end
    page.frame:Show()
    if page.Refresh then Try(page.Refresh, page.frame) end
    LayoutPage(page)
    if not keepScroll then scroll:SetVerticalScroll(0) end
end

local function VisiblePage()
    if not (frame and frame:IsShown() and current.tab) then return nil end
    local page = pages[PageId(current.tab)]
    return page and page.frame and page or nil
end

-- The plan or the game's facts changed: the visible page shows it, once per frame.
local refreshPending = false
local function RefreshSoon()
    if refreshPending or not VisiblePage() then return end
    refreshPending = true
    C_Timer.After(0, function()
        refreshPending = false
        local page = VisiblePage()
        if not page then return end
        if page.Refresh then Try(page.Refresh, page.frame) end
        LayoutPage(page)
    end)
end


-- Re-lays out the visible page after a resize, once per frame however many size events arrive.
local function LayoutSoon()
    if layoutPending then return end
    layoutPending = true
    C_Timer.After(0, function()
        layoutPending = false
        if frame:IsShown() then
            LayoutChrome()
            local page = pages[PageId(current.tab)]
            if page and page.frame then LayoutPage(page) end
        end
    end)
end

-- For a page whose content changed height without a data change (a notes box growing).
function Window.Relayout()
    if VisiblePage() then LayoutSoon() end
end

-- Creating the window ------------------------------------------------------------------------------

local function CreateTabButtons()
    for _, tab in ipairs(tabs) do
        if not tab.hidden then
            tab.button = W.Tab(frame, tab.label, function() Window.Open(tab.key) end)
        end
    end
end

local function Create()
    frame = CreateFrame("Frame", "GamePlanFrame", UIParent, "PortraitFrameTemplate")
    if frame.SetPortraitToAsset then
        frame:SetPortraitToAsset(ns.ICON)
    else
        frame.PortraitContainer.portrait:SetTexture(ns.ICON)
    end
    frame:SetTitle(L.TITLE)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(MIN_WIDTH, MIN_HEIGHT, MAX_WIDTH, MAX_HEIGHT)
    frame:RegisterForDrag("LeftButton")
    frame:SetScript("OnDragStart", frame.StartMoving)
    frame:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); SavePosition() end)
    frame:SetScript("OnSizeChanged", LayoutSoon)
    frame:SetScript("OnShow", function() ns.Bus.Fire(ns.MSG.WINDOW_SHOWN) end)
    frame:SetScript("OnHide", function() ns.Bus.Fire(ns.MSG.WINDOW_HIDDEN) end)
    table.insert(UISpecialFrames, "GamePlanFrame")     -- Escape closes it

    local settings = W.IconButton(frame, "Interface\\Buttons\\UI-OptionsButton", L.SETTINGS,
        function() Window.Open("settings") end)
    settings:SetSize(16, 16)
    settings:SetPoint("RIGHT", frame.CloseButton, "LEFT", -2, 0)

    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -2, 2)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function(self) StartResize(self) end)
    grip:SetScript("OnMouseUp", function(self) StopResize(self) end)

    inset = CreateFrame("Frame", nil, frame, "InsetFrameTemplate")
    scroll = CreateFrame("ScrollFrame", nil, inset, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", 8, -8)
    scroll:SetPoint("BOTTOMRIGHT", -SCROLLBAR_SPACE, 8)
    child = CreateFrame("Frame", nil, scroll)
    scroll:SetScrollChild(child)
    errorNote = W.Text(child, "note")
    errorNote:SetPoint("TOPLEFT", 4, -4)
    errorNote:Hide()

    CreateTabButtons()
    Place()
    frame:Hide()     -- new frames start shown; hidden here so opening it counts as showing it
end

-- Opening and closing ----------------------------------------------------------------------------------

-- Shows a tab; `sub` picks one of the page's own tabs (a page with Open(sub) handles it).
function Window.Open(tabKey, subKey)
    if not frame then Create() end
    local tab = tabsByKey[tabKey or ns.db.ui.tab]
    if not tab or not (tab.hidden or TabShown(tab)) then tab = tabs[1] end
    current.tab = tab
    if not tab.hidden then ns.db.ui.tab = tab.key end
    local page = pages[tab.key]
    if page and page.Open then Try(page.Open, subKey) end
    LayoutChrome()
    frame:Show()
    ShowPage()
end

function Window.Toggle()
    if frame and frame:IsShown() then frame:Hide() else Window.Open() end
end

-- The window's frame, for popups that sit over it.
function Window.Frame()
    return frame
end

function Window.IsShown()
    return frame ~= nil and frame:IsShown()
end

function Window.Reset()
    ns.db.ui.pos, ns.db.ui.width, ns.db.ui.height = nil, nil, nil
    if frame then Place() end
end

-- Style and sync changes ---------------------------------------------------------------------------

ns.Bus.On("Window", ns.MSG.STYLE_CHANGED, function()
    for _, page in pairs(pages) do page.stale = true end
    if not frame then return end
    Place()
    if frame:IsShown() then
        LayoutChrome()
        ShowPage(true)
    end
end)

ns.Bus.On("Window", ns.MSG.SYNC_CHANGED, function()
    if not (frame and frame:IsShown()) then return end
    if TabShown(current.tab) or current.tab.hidden then LayoutChrome() else Window.Open(tabs[1].key) end
end)

ns.Bus.On("Window", ns.MSG.STATE_CHANGED, RefreshSoon)
ns.Bus.On("Window", ns.MSG.FACTS_CHANGED, RefreshSoon)
ns.Bus.On("Window", ns.MSG.NAMES_CHANGED, RefreshSoon)

ns.Bus.On("Window", ns.MSG.READY, function()
    ns.Slash.SetDefault(Window.Toggle)
    ns.Slash.Add("reset", Window.Reset, L.HELP_RESET)
end)

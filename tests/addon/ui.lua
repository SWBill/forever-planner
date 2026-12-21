-- Tests for UI/: fonts, the window, tabs, settings and the minimap button.

local T = {}

local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end
local function yes(value, what) if not value then error(what, 2) end end

local function login() STUB.Login("GamePlan") end

local function fontSize(ns, role)
    local _, size = ns.Style.Font(role):GetFont()
    return size
end

local function buttonsNamed(text)
    local out = {}
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if b.GetText and b:GetText() == text then out[#out + 1] = b end
    end
    return out
end

local function clickText(text)
    local b = buttonsNamed(text)[1]
    yes(b, "no visible button reads " .. text)
    STUB.Click(b)
    STUB.RunTimers()
end

-- Opens every tab and sub-tab, so every page has been built.
local function visitAll(ns)
    for _, key in ipairs({ "roster", "character", "gear", "professions", "legacy", "account", "settings" }) do
        ns.Window.Open(key)
    end
    for _, pair in ipairs({ { "character", "details" }, { "character", "professions" }, { "character", "legacy" },
        { "gear", "planner" }, { "gear", "shopping" }, { "legacy", "overview" }, { "legacy", "advisor" } }) do
        ns.Window.Open(pair[1], pair[2])
    end
    STUB.RunTimers()
end

-- Fonts -------------------------------------------------------------------------------------------

function T.fonts_start_from_blizzard_sizes(ns)
    login()
    eq(fontSize(ns, "body"), 12, "body")
    eq(fontSize(ns, "heading"), 16, "heading")
end

function T.text_size_is_independent_of_window_size(ns)
    login()
    GamePlanDB.ui.scale = 50
    ns.Style.Apply()
    -- At half window size, fonts double inside it, so on screen they stay at 12.
    eq(fontSize(ns, "body"), 24, "body at 50% window")
    GamePlanDB.ui.scale, GamePlanDB.ui.text = 100, 150
    ns.Style.Apply()
    eq(fontSize(ns, "body"), 18, "body at 150% text")
end

function T.lines_follow_text_size(ns)
    login()
    local normal = ns.Style.Line("body")
    GamePlanDB.ui.text = 150
    ns.Style.Apply()
    yes(ns.Style.Line("body") > normal, "line height didn't grow with the text")
end

function T.font_choices_without_shared_media(ns)
    login()
    local choices = ns.Style.FontChoices()
    eq(#choices, 1, "choices")
    eq(choices[1].value, false, "the game's font")
end

function T.font_choices_from_shared_media(ns)
    STUB.MAY_BE_NIL.LibStub = true
    LibStub = function(name)
        if name == "LibSharedMedia-3.0" then
            return { List = function() return { "Arial", "Expressway" } end,
                Fetch = function(_, _, fontName) return "Fonts\\" .. fontName .. ".ttf" end }
        end
    end
    login()
    eq(#ns.Style.FontChoices(), 3, "choices")
    GamePlanDB.ui.fonts.heading = "Expressway"
    ns.Style.Apply()
    eq((ns.Style.Font("heading"):GetFont()), "Fonts\\Expressway.ttf", "heading font")
    eq((ns.Style.Font("body"):GetFont()), "Fonts\\FRIZQT__.TTF", "body font unchanged")
    rawset(_G, "LibStub", nil)
end

-- Window ------------------------------------------------------------------------------------------

function T.nothing_built_until_opened(ns)
    login()
    eq(rawget(_G, "GamePlanFrame"), nil, "window exists before opening")
end

function T.slash_toggles_window(ns)
    login()
    STUB.Slash("")
    eq(ns.Window.IsShown(), true, "after first /gameplan")
    STUB.Slash("")
    eq(ns.Window.IsShown(), false, "after second /gameplan")
end

function T.window_is_blizzard_portrait_frame(ns)
    login()
    ns.Window.Open()
    eq(GamePlanFrame.template, "PortraitFrameTemplate", "template")
    eq(GamePlanFrame.portraitAsset, 979575, "portrait icon")
    eq(GamePlanFrame.TitleContainer.TitleText:GetText(), "Game Plan", "title")
    local escape = false
    for _, name in ipairs(UISpecialFrames) do if name == "GamePlanFrame" then escape = true end end
    yes(escape, "Escape doesn't close the window")
end

function T.tabs_in_website_order(ns)
    login()
    ns.Window.Open()
    local labels = {}
    for _, f in ipairs(STUB.Clickables(GamePlanFrame)) do
        if f.template == "PanelTabButtonTemplate" then labels[#labels + 1] = f:GetText() end
    end
    eq(table.concat(labels, ","), "Roster,Character,Gear,Professions,Legacy Points,Account & data", "tabs")
end

function T.sync_tab_only_when_unlocked(ns)
    login()
    ns.Window.Open()
    eq(#buttonsNamed("Sync"), 0, "Sync tab before link")
    STUB.Slash("link")
    eq(#buttonsNamed("Sync"), 1, "Sync tab after link")
    ns.Window.Open("sync")
    STUB.Slash("unlink")
    eq(#buttonsNamed("Sync"), 0, "Sync tab after unlink")
    eq(GamePlanDB.ui.tab, "roster", "moved off the hidden tab")
end

function T.clicking_tabs_selects_them(ns)
    login()
    ns.Window.Open()
    clickText("Gear")
    eq(GamePlanDB.ui.tab, "gear", "saved tab")
    eq(buttonsNamed("Gear")[1].selected, true, "Gear tab selected")
    eq(buttonsNamed("Roster")[1].selected, false, "Roster tab deselected")
end

function T.card_tabs_show_and_remember(ns)
    login()
    ns.Window.Open("gear")
    eq(#buttonsNamed("Gear planner"), 1, "Gear planner tab shown")
    clickText("Shopping list")
    eq(GamePlanDB.ui.sub.gear, "shopping", "saved tab")
    eq(buttonsNamed("Shopping list")[1].on, true, "Shopping list picked")
    clickText("Roster")
    eq(#buttonsNamed("Shopping list"), 0, "card tabs hidden on another page")
    ns.Window.Open("gear")
    eq(buttonsNamed("Shopping list")[1].on, true, "remembered")
end

function T.settings_sections_switch(ns)
    login()
    ns.Window.Open("settings")
    eq(#buttonsNamed("Reset window"), 1, "General first")
    for _, b in ipairs(STUB.Clickables(GamePlanFrame)) do
        if b.key == "minimap" and b:IsVisible() then STUB.Click(b) end
    end
    STUB.RunTimers()
    eq(#buttonsNamed("Reset window"), 0, "General hidden")
    eq(GamePlanDB.ui.sub.settings, "minimap", "remembered")
end

function T.reopens_on_last_tab(ns)
    login()
    ns.Window.Open("professions")
    STUB.Slash("")
    STUB.Slash("")
    eq(GamePlanDB.ui.tab, "professions", "tab after closing and opening")
end

function T.every_page_builds(ns)
    login()
    visitAll(ns)
    eq(#STUB.errors, 0, "errors while building pages: " .. table.concat(STUB.errors, " | "):sub(1, 900))
end

function T.broken_page_reported_and_retried(ns)
    login()
    local calls = 0
    ns.Window.AddTab({ key = "broken", label = "Broken" })
    ns.Window.AddPage("broken", {
        Build = function() calls = calls + 1; if calls == 1 then error("first build fails") end end,
        Layout = function() return 10 end,
    })
    ns.Window.Open("broken")
    eq(#STUB.errors, 1, "error reported")
    ns.Window.Open("roster")
    ns.Window.Open("broken")
    eq(calls, 2, "built again")
    STUB.errors = {}
end

function T.no_new_frames_on_restyle_or_resize(ns)
    login()
    visitAll(ns)
    ns.Window.Open("settings", "appearance")
    local before = STUB.Count()
    for _, combo in ipairs({ { 150, 60 }, { 80, 140 }, { 115, 100 } }) do
        GamePlanDB.ui.text, GamePlanDB.ui.scale = combo[1], combo[2]
        ns.Style.Apply()
        ns.Bus.Fire(ns.MSG.STYLE_CHANGED)
    end
    GamePlanFrame:SetSize(1200, 800)
    GamePlanFrame:SetSize(700, 450)
    STUB.RunTimers()
    visitAll(ns)
    eq(STUB.Count(), before, "objects created by re-layout")
end

function T.resize_grip_follows_the_pointer(ns)
    login()
    ns.Window.Open("roster")
    local f = GamePlanFrame
    f.scale = 1.25                     -- a scaled window is where the old sizing jumped
    f.left, f.top = 100, 800
    local grip
    for _, b in ipairs(STUB.frames) do
        if b.normalTexture == "Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up" then grip = b end
    end
    local width, height = f:GetWidth(), f:GetHeight()
    STUB.cursor = { 1000, 300 }
    STUB.mouseDown = true
    grip.scripts.OnMouseDown(grip)
    grip.scripts.OnUpdate(grip)
    eq(f:GetWidth(), width, "pressing the grip doesn't change the size")
    eq(f:GetHeight(), height, "or the height")
    STUB.cursor = { 1000 + 50 * 1.25, 300 - 40 * 1.25 }
    grip.scripts.OnUpdate(grip)
    eq(f:GetWidth(), width + 50, "wider by what the pointer moved")
    eq(f:GetHeight(), height + 40, "taller by what the pointer moved")
    STUB.cursor = { 99999, -99999 }
    grip.scripts.OnUpdate(grip)
    yes(f:GetWidth() <= 1920 / 1.25 - 100, "kept on the screen")
    yes(f:GetHeight() <= 800, "kept above the bottom of the screen")
    STUB.mouseDown = false
    grip.scripts.OnUpdate(grip)
    eq(grip.scripts.OnUpdate, nil, "stops when the button is let go")
    eq(GamePlanDB.ui.width, math.floor(f:GetWidth()), "size saved")
    eq(GamePlanDB.ui.pos.point, "TOPLEFT", "position saved by the corner that stayed put")
end

function T.resize_lays_out_once(ns)
    login()
    STUB.RunTimers()          -- the settle read after login
    ns.Window.Open("settings")
    STUB.RunTimers()          -- the first layout
    for width = 700, 1000, 50 do GamePlanFrame:SetSize(width, 600) end
    eq(#STUB.timers, 1, "layouts scheduled for a burst of size changes")
    STUB.RunTimers()
end

function T.buttons_grow_with_text(ns)
    login()
    ns.Window.Open("settings")
    local button = buttonsNamed("Reset window")[1]
    local normal = button:GetHeight()
    GamePlanDB.ui.text = 150
    ns.Style.Apply()
    ns.Bus.Fire(ns.MSG.STYLE_CHANGED)
    yes(button:GetHeight() > normal, "button didn't grow with the text")
end

function T.window_position_reset(ns)
    login()
    ns.Window.Open()
    GamePlanFrame.scripts.OnDragStop(GamePlanFrame)
    yes(GamePlanDB.ui.pos, "position not saved after a drag")
    STUB.Slash("reset")
    eq(GamePlanDB.ui.pos, nil, "position after reset")
end

-- Settings ----------------------------------------------------------------------------------------

function T.settings_opens_from_gear(ns)
    login()
    ns.Window.Open()
    for _, f in ipairs(STUB.Clickables(GamePlanFrame)) do
        if f.normalTexture == "Interface\\Buttons\\UI-OptionsButton" then STUB.Click(f) end
    end
    eq(#buttonsNamed("Reset window"), 1, "Settings page shown")
end

function T.text_size_presets(ns)
    login()
    ns.Window.Open("settings", "appearance")
    clickText("Large")
    eq(GamePlanDB.ui.text, 115, "text size")
    eq(fontSize(ns, "body"), 12 * 1.15, "body font")
end

function T.sliders_apply_on_release(ns)
    login()
    ns.Window.Open("settings", "appearance")
    local sliders = {}
    for i = 1, #STUB.frames do
        local f = STUB.frames[i]
        if f.template == "OptionsSliderTemplate" and f:IsVisible() then sliders[#sliders + 1] = f end
    end
    eq(#sliders, 2, "sliders")
    local text, window = sliders[1], sliders[2]
    text:SetValue(130)
    eq(GamePlanDB.ui.text, 100, "applied while dragging")
    eq(text.Text:GetText(), "130%", "label while dragging")
    text.scripts.OnMouseUp(text)
    eq(GamePlanDB.ui.text, 130, "applied on release")
    window:SetValue(80)
    window.scripts.OnMouseUp(window)
    eq(GamePlanDB.ui.scale, 80, "window size")
    eq(GamePlanFrame.scale, .8, "window scale")
end

function T.font_dropdown_picks(ns)
    STUB.MAY_BE_NIL.LibStub = true
    LibStub = function(name)
        if name == "LibSharedMedia-3.0" then
            return { List = function() return { "Expressway" } end, Fetch = function() return "Fonts\\X.ttf" end }
        end
    end
    login()
    ns.Window.Open("settings", "appearance")
    clickText("Game default")
    local menu = STUB.menus[#STUB.menus]
    eq(#menu.items, 2, "menu entries")
    eq(menu.items[1].isSelected(menu.items[1].data), true, "default ticked")
    menu.items[2].pick(menu.items[2].data)
    eq(GamePlanDB.ui.fonts.body, "Expressway", "body font saved")
    eq(#buttonsNamed("Expressway"), 1, "button shows the new choice")
    rawset(_G, "LibStub", nil)
end

function T.reset_window_needs_second_click(ns)
    login()
    ns.Window.Open()
    GamePlanFrame.scripts.OnDragStop(GamePlanFrame)
    ns.Window.Open("settings")
    STUB.Click(buttonsNamed("Reset window")[1])          -- no timers run: still within 4 seconds
    yes(GamePlanDB.ui.pos, "reset on the first click")
    STUB.Click(buttonsNamed("Click again to confirm")[1])
    eq(GamePlanDB.ui.pos, nil, "position after confirming")
    eq(#buttonsNamed("Reset window"), 1, "label back after confirming")
end

function T.reset_window_disarms_after_wait(ns)
    login()
    ns.Window.Open()
    GamePlanFrame.scripts.OnDragStop(GamePlanFrame)
    ns.Window.Open("settings")
    STUB.Click(buttonsNamed("Reset window")[1])
    STUB.RunTimers()                                      -- the 4 seconds pass
    eq(#buttonsNamed("Reset window"), 1, "label back after waiting")
    STUB.Click(buttonsNamed("Reset window")[1])
    yes(GamePlanDB.ui.pos, "reset by a click after the wait")
end

function T.options_panel_registered(ns)
    login()
    eq(STUB.optionsCategory.name, "Game Plan", "category")
end

-- Minimap button -------------------------------------------------------------------------------------

function T.minimap_button_at_login(ns)
    login()
    yes(GamePlanMinimapButton:IsShown(), "minimap button not shown")
    STUB.Click(GamePlanMinimapButton)
    eq(ns.Window.IsShown(), true, "left-click opens the window")
    STUB.Click(GamePlanMinimapButton, "RightButton")
    eq(#buttonsNamed("Reset window"), 1, "right-click opens settings")
end

function T.minimap_toggle_and_setting(ns)
    login()
    STUB.Slash("minimap")
    eq(GamePlanMinimapButton:IsShown(), false, "after /gameplan minimap")
    ns.Window.Open("settings", "minimap")
    local check
    for _, f in ipairs(STUB.Clickables(GamePlanFrame)) do if f.kind == "CheckButton" then check = f end end
    eq(check:GetChecked(), false, "setting shows it hidden")
    STUB.Click(check)
    eq(GamePlanMinimapButton:IsShown(), true, "shown again from settings")
end

function T.minimap_drag_only_updates_while_dragging(ns)
    login()
    local b = GamePlanMinimapButton
    b.scripts.OnDragStart(b)
    yes(b.scripts.OnUpdate, "no update while dragging")
    STUB.cursor = { 500, 600 }    -- straight above the minimap's centre
    b.scripts.OnUpdate(b)
    eq(math.floor(GamePlanDB.minimap.angle + .5), 90, "angle")
    b.scripts.OnDragStop(b)
    eq(b.scripts.OnUpdate, nil, "update left running after the drag")
end

function T.minimap_left_alone_when_collected(ns)
    login()
    local b = GamePlanMinimapButton
    b:SetParent(UIParent)
    b:ClearAllPoints()
    ns.MinimapButton.ResetPosition()
    eq(#b.points, 0, "moved after a collector took it")
end

function T.compartment_opens_window(ns)
    login()
    GamePlan_OnAddonCompartmentClick("GamePlan", "LeftButton")
    eq(ns.Window.IsShown(), true, "window")
end

function T.silent_with_ui_loaded(ns)
    login()
    eq(#STUB.printed, 0, "chat lines at login")
end

function T.tab_text_has_a_ceiling(ns)
    login()
    GamePlanDB.ui.text, GamePlanDB.ui.scale = 150, 60
    ns.Style.Apply()
    yes(fontSize(ns, "tab") <= 18, "tab text outgrows the tab art")
    yes(fontSize(ns, "body") > 18, "body text was capped too")
end

function T.current_text_preset_lit(ns)
    login()
    ns.Window.Open("settings", "appearance")
    clickText("Extra large")
    eq(buttonsNamed("Extra large")[1].lit, true, "Extra large lit")
    eq(buttonsNamed("Normal")[1].lit, false, "Normal lit")
end

function T.missing_saved_font_still_named(ns)
    GamePlanDB = { version = 1, ui = { fonts = { body = "Gone" } } }
    login()
    ns.Window.Open("settings", "appearance")
    eq(#buttonsNamed("Gone"), 1, "dropdown shows the saved name")
    eq((ns.Style.Font("body"):GetFont()), "Fonts\\FRIZQT__.TTF", "falls back to the game font")
end

-- Kit -------------------------------------------------------------------------------------------------

function T.wrapped_label_pushes_its_row_down(ns)
    login()
    local frame = CreateFrame("Frame", nil, UIParent)
    local long = ns.Kit.Field(frame, string.rep("from the game, just now ", 6), CreateFrame("Button", nil, frame))
    local short = ns.Kit.Field(frame, "Goal", CreateFrame("Button", nil, frame))
    local column = ns.Layout.Column(frame, 0, 0)
    ns.Kit.FlowFields(column, { long, short }, 400, 150)
    local longY, shortY = long.control.points[1][5], short.control.points[1][5]
    eq(longY, shortY, "controls in a line level with each other")
    yes(-longY > ns.Style.Line("label") * 2, "control below the wrapped label")
end

function T.cap_mark_sits_above_the_bar(ns)
    login()
    local frame = CreateFrame("Frame", nil, UIParent)
    local track = ns.Kit.Track(frame)
    track:Set(65, 11, 17, { { 16, "16 cap", true }, { 15, "15" } })
    track:Layout(600)
    yes(track.above > 0, "room kept above the bar")
    local point = track.marks.items[1].text:GetPoint(1)
    eq(point, "BOTTOM", "cap label anchored by its bottom, over the bar")
    eq(track.marks.items[2].text:GetPoint(1), "TOP", "reward label under the bar")
end

return T

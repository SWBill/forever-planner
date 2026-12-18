-- Forever Legacy Planner -- Locale/enUS.lua
-- Every word the player sees. Wording follows the web app exactly.
-- A translation is a new file that fills ns.L with the same keys; missing keys fall back to the key itself.

local _, ns = ...
local L = setmetatable({}, { __index = function(_, k) return k end })
ns.L = L

-- Title and tabs (web app: header and tab bar)
L.TITLE = "Forever Legacy Planner"
L.SUBTITLE = "Plan your WoW Forever account: characters, professions and Legacy Points."
L.TAB_ROSTER = "Roster"
L.TAB_CHAR = "Character"
L.TAB_GEAR = "Gear"
L.TAB_PROFS = "Professions"
L.TAB_LEGACY = "Legacy Points"
L.TAB_DATA = "Account & data"
L.TAB_SYNC = "Sync"
L.SUB_DETAILS = "Details"
L.SUB_PROFESSIONS = "Professions"
L.SUB_LEGACY = "Legacy"
L.SUB_GEARPLAN = "Gear planner"
L.SUB_SHOPPING = "Shopping list"
L.SUB_OVERVIEW = "Overview"
L.SUB_ADVISOR = "Legacy Advisor"
L.ADD_CHARACTER = "Add character"
L.SETTINGS = "Settings"
L.CLOSE = "Close"

-- Pages not built yet
L.NOT_BUILT = "This page isn't built yet. It will match the website's %s page."

-- Settings
L.SET_APPEARANCE = "Appearance"
L.SET_APPEARANCE_NOTE = "Text size and window size are separate: shrink the window and the text stays the size you pick."
L.SET_FONT_BODY = "Body font"
L.SET_FONT_BODY_NOTE = "Most text: lists, notes, buttons."
L.SET_FONT_HEADING = "Heading font"
L.SET_FONT_HEADING_NOTE = "Page and section headings."
L.SET_FONT_NUMBER = "Number font"
L.SET_FONT_NUMBER_NOTE = "Levels, skills, points and totals."
L.SET_TEXT_SIZE = "Text size"
L.SET_TEXT_SIZE_NOTE = "Applies when you let go of the slider."
L.SIZE_SMALL = "Small"
L.SIZE_NORMAL = "Normal"
L.SIZE_LARGE = "Large"
L.SIZE_XLARGE = "Extra large"
L.SET_SCALE = "Window size"
L.SET_SCALE_NOTE = "Makes the window and its spacing bigger or smaller. The text keeps its own size."
L.SET_CLASSCOLOUR = "Class colour"
L.SET_CLASSCOLOUR_NOTE = "When a character is selected, headings and highlights take that class's colour, as on the website."
L.SET_PREVIEW = "Preview"
L.SET_PREVIEW_TEXT = "Soul Juice reached Artisan Blacksmith: 1 Legacy Point."
L.SET_WINDOW = "Window"
L.SET_RESET_WINDOW = "Reset window position and size"
L.SET_RESET_WINDOW_NOTE = "Puts the window back in the middle of the screen at its starting size."
L.SET_MINIMAP = "Minimap button"
L.SET_MINIMAP_SHOW = "Show the minimap button"
L.SET_MINIMAP_SHOW_NOTE = "Left-click opens the planner, right-click opens these settings. It's also in the game's addon list by the minimap."
L.SET_MINIMAP_RESET = "Reset button position"
L.SET_SOURCES = "Data sources"
L.SET_SOURCES_NOTE = "Which addons the planner reads your other characters from, and in what order. Coming in a later build."
L.SET_ABOUT = "About"
L.SET_ABOUT_TEXT = "Version %s. Fonts: Cinzel and Source Sans 3, under the SIL Open Font License."
L.CLICK_AGAIN = "Click again to confirm"
L.FONT_GAME = "Game"
L.FONT_ADDON = "Forever Legacy Planner"
L.FONT_SHARED = "Shared Media"

-- Minimap tooltip
L.MM_LEFT = "Left-click: open or close"
L.MM_RIGHT = "Right-click: settings"
L.MM_DRAG = "Drag: move this button"

-- Slash help
L.HELP_HEAD = "Forever Legacy Planner commands:"
L.HELP_OPEN = "/flp  opens or closes the planner"
L.HELP_MINIMAP = "/flp minimap  shows or hides the minimap button"
L.HELP_RESET = "/flp reset  resets the window position and size"
L.SYNC_ON = "Sync unlocked for this account."
L.SYNC_OFF = "Sync hidden."
L.COMBAT_NOTE = "Editing is paused in combat."
L.PAGE_ERROR = "Something went wrong drawing this page. It will try again next time you open it."

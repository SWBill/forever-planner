-- Game Plan -- Locale/enUS.lua
-- Every word the player sees. A translation is a new file filling ns.L with the same keys.

local _, ns = ...

-- A missing key shows the key itself, so a gap is visible rather than an error.
ns.L = setmetatable({}, { __index = function(_, key) return key end })
local L = ns.L

L.TITLE = "Game Plan"

L.HELP_HEADING = "Game Plan commands:"
L.HELP_OPEN = "/gameplan - open or close the window"
L.HELP_HELP = "/gameplan help - this list"
L.HELP_MEM = "/gameplan mem - show how much memory Game Plan is using"
L.UNKNOWN_COMMAND = "Unknown command. Type /gameplan help for the list."

L.MEMORY = "Memory in use: %.0f KB"

L.SYNC_ON = "Sync is unlocked for this account."
L.SYNC_OFF = "Sync is hidden."
L.DEBUG_ON = "Debug messages on."
L.DEBUG_OFF = "Debug messages off."

L.HELP_RESET = "/gameplan reset - put the window back in the middle at its starting size"
L.HELP_MINIMAP = "/gameplan minimap - show or hide the minimap button"

L.SETTINGS = "Settings"
L.PAGE_ERROR = "Something went wrong drawing this page. It will try again next time you open it."
L.NOT_BUILT = "This page isn't built yet. It will match the website's %s page."

-- Tabs and sub-tabs, as named on the website
L.TAB_ROSTER = "Roster"
L.TAB_CHARACTER = "Character"
L.TAB_GEAR = "Gear"
L.TAB_PROFESSIONS = "Professions"
L.TAB_LEGACY = "Legacy Points"
L.TAB_ACCOUNT = "Account & data"
L.TAB_SYNC = "Sync"
L.SUB_DETAILS = "Details"
L.SUB_PROFESSIONS = "Professions"
L.SUB_LEGACY = "Legacy"
L.SUB_GEAR_PLANNER = "Gear planner"
L.SUB_SHOPPING = "Shopping list"
L.SUB_OVERVIEW = "Overview"
L.SUB_ADVISOR = "Legacy Advisor"

-- Settings page
L.APPEARANCE = "Appearance"
L.APPEARANCE_NOTE = "Text size and window size are separate: make the window smaller and the text keeps the size you choose."
L.FONT_BODY = "Body font"
L.FONT_BODY_NOTE = "Most text: lists, notes and buttons."
L.FONT_HEADING = "Heading font"
L.FONT_HEADING_NOTE = "Page and section headings."
L.FONT_NUMBER = "Number font"
L.FONT_NUMBER_NOTE = "Levels, skills, points and totals."
L.FONT_DEFAULT = "Game default"
L.FONT_MORE_NOTE = "More fonts appear here when another addon shares them through LibSharedMedia."
L.TEXT_SIZE = "Text size"
L.TEXT_SIZE_NOTE = "Applies when you let go of the slider."
L.SIZE_SMALL = "Small"
L.SIZE_NORMAL = "Normal"
L.SIZE_LARGE = "Large"
L.SIZE_XLARGE = "Extra large"
L.WINDOW_SIZE = "Window size"
L.WINDOW_SIZE_NOTE = "Makes the window and its spacing bigger or smaller. Text keeps its own size."
L.RESET_WINDOW = "Reset window"
L.RESET_WINDOW_NOTE = "Puts the window back in the middle of the screen at its starting size."
L.CLICK_AGAIN = "Click again to confirm"
L.MINIMAP = "Minimap button"
L.MINIMAP_SHOW = "Show the minimap button"
L.MINIMAP_SHOW_NOTE = "It's also in the game's addon list by the minimap, and /gameplan always opens the window."
L.MINIMAP_RESET = "Reset button position"
L.OPEN_SETTINGS = "Open Game Plan settings"

-- Minimap tooltip
L.MINIMAP_LEFT = "Left-click: open or close"
L.MINIMAP_RIGHT = "Right-click: settings"

L.LEGACY_FOUND = "Legacy challenges found in the game: %d, matched to the planner's: %d. Unmatched:"

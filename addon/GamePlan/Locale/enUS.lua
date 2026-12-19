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

-- Legacy Advisor: why a suggestion is made (the website's wording).
L.ADV_LEVEL_TO_GO = "%s is level %s, %s levels to go"
L.ADV_NOT_STARTED = "%s is level —, not started yet"
L.ADV_NEW_CLASS = "No %s on your account yet. Make one%s and reach level %s"
L.ADV_NEW_CLASS_RACES = " (%s)"
L.ADV_PROF_AT = "%s's %s is at %s, %s points to go"
L.ADV_PROF_AFTER = "%s could take %s when %s is dropped at 60"
L.ADV_PROF_FREE = "%s has a free profession slot for %s"
L.ADV_PROF_NEEDS_LEVEL = ". Needs level %s to train this far"
L.ADV_RANK_AT = "%s is rank %s"
L.ADV_RANK_NONE = "%s hasn't ranked yet"
L.ADV_RANK_WEEKLY = ". Honor ranks are earned week by week, best at level 60"
L.ADV_FOH = "Weekly journey, so it takes at least %s weeks"
L.ADV_BG = "Battleground reputation to Exalted"
L.ADV_HIGHER_FIRST = ". %s would want to be higher level first"
L.ADV_DUNGEON = "Best done around level %s"
L.ADV_RAID = "Level 60 raid, needs a group"
L.ADV_VALTHALAK = "Level 60 questline in Blackrock Spire"
L.ADV_EXPLORE = "Visit every zone on one character"
L.ADV_IS_LEVEL = ". %s is level %s"
L.LIST_SEPARATOR = ", "

-- Legacy Advisor: what adding a suggestion to the plan did.
L.ADV_DID_NEWCHAR = "Added a new %s with a level %s goal"
L.ADV_DID_LEVEL = "%s's level goal is now %s"
L.ADV_DID_PROF = "%s now plans %s to %s"
L.ADV_DID_RANK = "%s's honor rank goal is now %s"
L.ADV_DID_TICK = "%s added to %s's plan"
L.ADV_NEW_NAME = "New %s"

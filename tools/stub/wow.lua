-- A stand-in for the parts of the WoW API that Game Plan uses, for testing outside the game.
-- Strict on purpose: calling a method or reading a global that isn't defined here is an error,
-- so a misspelt API name fails a test instead of passing silently. Each API added here should be
-- one a Forever addon is known to use (ADDON_DESIGN.md 8.1). Text is measured roughly (half the
-- font size per character), which is enough to check that sizes follow the text.

STUB = { printed = {}, errors = {}, frames = {}, timers = {}, events = {}, memoryKB = 120,
    created = 0, menus = {}, cursor = { 0, 0 } }

-- Objects: every frame, texture, font string and font object --------------------------------------
local function strictIndex(class)
    return function(_, key)
        local method = class[key]
        -- Methods start with a capital letter, as in the game; other keys are the stub's own fields.
        if method == nil and type(key) == "string" and key:match("^%u") then
            error("stub: method not defined: " .. key, 2)
        end
        return method
    end
end

local function class(parent)
    local c = setmetatable({}, parent and { __index = parent } or nil)
    c.__meta = { __index = strictIndex(c) }
    return c
end

local function new(c, fields)
    STUB.created = STUB.created + 1
    return setmetatable(fields, c.__meta)
end

-- Font objects ------------------------------------------------------------------------------------
local Font = class()
function Font:SetFont(path, size, flags)
    if type(size) ~= "number" or size <= 0 or size > 200 then error("stub: bad font size " .. tostring(size), 2) end
    self.path, self.size, self.flags = path, size, flags
end
function Font:GetFont() return self.path, self.size, self.flags end
function Font:CopyFontObject(other) self.path, self.size, self.flags = other.path, other.size, other.flags end

function CreateFont(name)
    local font = new(Font, { path = "Fonts\\FRIZQT__.TTF", size = 12, flags = "" })
    _G[name] = font
    return font
end
local function blizzardFont(name, size) local f = CreateFont(name); f.size = size end
blizzardFont("GameFontHighlight", 12)
blizzardFont("GameFontHighlightSmall", 10)
blizzardFont("GameFontDisable", 12)
blizzardFont("GameFontNormalSmall", 10)
blizzardFont("GameFontNormal", 12)
blizzardFont("GameFontNormalLarge", 16)
blizzardFont("GameFontNormalHuge", 20)

-- Regions -----------------------------------------------------------------------------------------
local Region = class()
function Region:SetSize(w, h) self.w, self.h = w, h end
function Region:SetWidth(w) self.w = w end
function Region:SetHeight(h) self.h = h end
function Region:GetWidth() return self.w or 0 end
function Region:GetHeight() return self.h or 0 end
function Region:SetPoint(...) self.points[#self.points + 1] = { ... } end
function Region:ClearAllPoints() self.points = {} end
function Region:GetPoint(i)
    local p = self.points[i or 1]
    if not p then return nil end
    return p[1], UIParent, type(p[3]) == "string" and p[3] or p[1], 10, 20
end
function Region:SetAllPoints() self.points = { { "ALL" } } end
function Region:Show()
    local was = self.shown
    self.shown = true
    if not was and self.scripts and self.scripts.OnShow then self.scripts.OnShow(self) end
end
function Region:Hide()
    local was = self.shown
    self.shown = false
    if was and self.scripts and self.scripts.OnHide then self.scripts.OnHide(self) end
end
function Region:IsShown() return self.shown end
function Region:SetShown(on) if on then self:Show() else self:Hide() end end
function Region:IsVisible()
    local o = self
    while o do if not o.shown then return false end o = o.parent end
    return true
end
function Region:SetAlpha(a) self.alpha = a end
function Region:GetAlpha() return self.alpha or 1 end
function Region:GetParent() return self.parent end
-- Screen edges: unknown (nil) unless a test places the region.
function Region:GetTop() return self.top end
function Region:GetLeft() return self.left end
function Region:GetBottom() return self.bottom end
function Region:SetParent(parent) self.parent = parent end
-- The pointer is over nothing unless a test says so (STUB.hover = region).
function Region:IsMouseOver() return STUB.hover == self end

local Texture = class(Region)
STUB.texturesUsed = {}
function Texture:SetTexture(t) self.texture = t; STUB.texturesUsed[t] = true end
function Texture:SetAtlas(a) self.atlas = a; return true end
function Texture:SetColorTexture(r, g, b, a) self.color = { r, g, b, a } end
function Texture:SetVertexColor(r, g, b, a) self.vertex = { r, g, b, a } end
function Texture:SetGradient(orientation, from, to)
    if not (from and from.r and to and to.r) then error("stub: SetGradient needs two colours", 2) end
    self.gradient = { orientation, from, to }
end
function Texture:SetTexCoord(...) self.coords = { ... } end
function Texture:AddMaskTexture(mask) self.mask = mask end
function Texture:SetDesaturated(on) self.desaturated = on end

local FontString = class(Region)
function FontString:SetFontObject(font) self.font = font end
function FontString:GetFontObject() return self.font end
local function needFont(self) if not self.font then error("stub: font string has no font", 3) end end
function FontString:SetText(text) needFont(self); self.text = text end
function FontString:GetText() return self.text end
function FontString:SetJustifyH() end
function FontString:SetTextColor(r, g, b, a) self.textColor = { r, g, b, a } end
function FontString:SetWordWrap(on) self.wrap = on end
function FontString:SetJustifyV(v) self.justifyV = v end
function FontString:SetSpacing(n) self.spacing = n end
function FontString:GetStringWidth()
    needFont(self)
    return #tostring(self.text or "") * self.font.size * .5
end
function FontString:GetStringHeight()
    needFont(self)
    local lines = 1
    if self.wrap and self.w and self.w > 0 then lines = math.max(1, math.ceil(self:GetStringWidth() / self.w)) end
    return lines * self.font.size * 1.2
end

-- Frames ------------------------------------------------------------------------------------------
local Frame = class(Region)
function Frame:CreateTexture() return new(Texture, { parent = self, points = {}, shown = true }) end
STUB.strings = {}
function Frame:CreateFontString(_, _, template)
    local fs = new(FontString, { parent = self, points = {}, shown = true })
    if template then fs.font = _G[template] end
    STUB.strings[#STUB.strings + 1] = fs
    return fs
end
function Frame:SetScript(name, fn) self.scripts[name] = fn end
function Frame:GetScript(name) return self.scripts[name] end
function Frame:RegisterEvent(event)
    STUB.events[event] = STUB.events[event] or {}
    STUB.events[event][self] = true
end
function Frame:UnregisterEvent(event) if STUB.events[event] then STUB.events[event][self] = nil end end
function Frame:SetScale(s) self.scale = s end
function Frame:GetScale() return self.scale end
function Frame:GetEffectiveScale()
    local s, o = 1, self
    while o do s = s * (o.scale or 1); o = o.parent end
    return s
end
function Frame:GetCenter() return 500, 400 end
function Frame:SetFrameStrata() end
function Frame:SetFrameLevel(l) self.level = l end
function Frame:GetFrameLevel() return self.level or 1 end
function Frame:SetToplevel() end
function Frame:SetClampedToScreen() end
function Frame:EnableMouse() end
function Frame:SetMovable() end
function Frame:SetResizable() end
function Frame:SetResizeBounds(a, b, c, d) self.bounds = { a, b, c, d } end
function Frame:RegisterForDrag() end
function Frame:StartMoving() end
function Frame:StartSizing() end
function Frame:StopMovingOrSizing() end
function Frame:SetSize(w, h)
    local changed = w ~= self.w or h ~= self.h
    self.w, self.h = w, h
    if changed and self.scripts.OnSizeChanged then self.scripts.OnSizeChanged(self, w, h) end
end
function Frame:CreateMaskTexture()
    local mask = self:CreateTexture()
    mask.isMask = true
    return mask
end
function Frame:EnableMouseWheel(on) self.wheel = on end
-- scroll frames
function Frame:SetScrollChild(c) self.scrollChild = c end
function Frame:SetVerticalScroll(y) self.vscroll = y end
function Frame:GetVerticalScroll() return self.vscroll or 0 end
-- portrait frames
function Frame:SetPortraitToAsset(id) self.portraitAsset = id end
function Frame:SetTitle(text) self.TitleContainer.TitleText:SetText(text) end

local Button = class(Frame)
function Button:SetText(text)
    if not self.fontString then self.fontString = self:CreateFontString() end
    if not self.fontString.font then self.fontString.font = self.normalFont or GameFontNormal end
    self.fontString:SetText(text)
end
function Button:GetText() return self.fontString and self.fontString.text end
function Button:GetFontString() return self.fontString end
function Button:SetFontString(fs) self.fontString = fs end
function Button:SetNormalFontObject(font)
    self.normalFont = font
    if self.fontString then self.fontString.font = font end
end
function Button:SetHighlightFontObject() end
function Button:SetDisabledFontObject() end
function Button:SetNormalTexture(t) self.normalTexture = t end
function Button:SetHighlightTexture(t) self.highlightTexture = t end
function Button:SetPushedTexture(t) self.pushedTexture = t end
function Button:Enable() self.enabled = true end
function Button:Disable() self.enabled = false end
function Button:IsEnabled() return self.enabled end
function Button:LockHighlight() self.lit = true end
function Button:UnlockHighlight() self.lit = false end
function Button:RegisterForClicks(...) self.clicks = { ... } end
function Button:SetChecked(on) self.checked = on and true or false end
function Button:GetChecked() return self.checked end

local Slider = class(Frame)
function Slider:SetMinMaxValues(a, b) self.min, self.max = a, b end
function Slider:SetValueStep(s) self.step = s end
function Slider:SetObeyStepOnDrag() end
function Slider:SetValue(v)
    self.value = v
    if self.scripts.OnValueChanged then self.scripts.OnValueChanged(self, v) end
end
function Slider:GetValue() return self.value end

local EditBox = class(Frame)
function EditBox:SetAutoFocus() end
function EditBox:SetFontObject(font) self.font = font end
function EditBox:SetMaxLetters(n) self.maxLetters = n end
function EditBox:SetNumeric(on) self.numeric = on end
function EditBox:SetMultiLine(on) self.multiLine = on end
function EditBox:SetText(text) self.text = tostring(text) end
function EditBox:GetText() return self.text or "" end
function EditBox:SetFocus() self.focus = true end
function EditBox:ClearFocus()
    if not self.focus then return end
    self.focus = false
    local lost = self.scripts.OnEditFocusLost
    if lost then lost(self) end
end
function EditBox:HasFocus() return self.focus == true end
function EditBox:Enable() self.enabled = true end
function EditBox:Disable() self.enabled = false end
function EditBox:IsEnabled() return self.enabled ~= false end
function EditBox:SetTextColor() end
function EditBox:HighlightText() end

local KINDS = { Frame = Frame, Button = Button, CheckButton = Button, Slider = Slider, ScrollFrame = Frame, EditBox = EditBox }

-- What each Blizzard template adds, as far as Game Plan uses it.
local TEMPLATES = {
    PortraitFrameTemplate = function(f)
        f.CloseButton = CreateFrame("Button", nil, f)
        f.PortraitContainer = { portrait = f:CreateTexture() }
        f.TitleContainer = { TitleText = f:CreateFontString(nil, nil, "GameFontNormal") }
    end,
    InsetFrameTemplate = function() end,
    InputBoxTemplate = function() end,
    UIPanelScrollFrameTemplate = function(f) f.ScrollBar = CreateFrame("Slider", nil, f) end,
    UIPanelButtonTemplate = function(f) f.fontString = f:CreateFontString(nil, nil, "GameFontNormal") end,
    UIPanelCloseButton = function() end,
    UICheckButtonTemplate = function(f) f.Text = f:CreateFontString(nil, nil, "GameFontNormal") end,
    OptionsSliderTemplate = function(f)
        for _, key in ipairs({ "Low", "High", "Text" }) do f[key] = f:CreateFontString(nil, nil, "GameFontHighlightSmall") end
    end,
    PanelTabButtonTemplate = function(f)
        f.fontString = f:CreateFontString(nil, nil, "GameFontNormalSmall")
        f.Text = f.fontString
        f.Left, f.Right = f:CreateTexture(), f:CreateTexture()
    end,
}

function CreateFrame(kind, name, parent, template)
    local c = KINDS[kind]
    if not c then error("stub: frame kind not defined: " .. tostring(kind), 2) end
    if template and not TEMPLATES[template] then error("stub: template not defined: " .. template, 2) end
    local frame = new(c, { kind = kind, name = name, parent = parent, template = template,
        scripts = {}, points = {}, shown = true, enabled = true })
    STUB.frames[#STUB.frames + 1] = frame
    if template then TEMPLATES[template](frame) end
    if name then _G[name] = frame end
    return frame
end

function CreateColor(r, g, b, a) return { r = r, g = g, b = b, a = a } end

-- Globals the addon reads -------------------------------------------------------------------------
UIParent = CreateFrame("Frame", "UIParent")
UIParent.w, UIParent.h = 1920, 1080
Minimap = CreateFrame("Frame", "Minimap", UIParent)
Minimap.w, Minimap.h = 140, 140
SettingsPanel = CreateFrame("Frame", "SettingsPanel", UIParent)
GameTooltip = CreateFrame("Frame", "GameTooltip", UIParent)
GameTooltip.lines = {}
function GameTooltip:SetOwner(owner) self.owner = owner; self.lines = {} end
function GameTooltip:SetText(text) self.lines = { text } end
function GameTooltip:AddLine(text) self.lines[#self.lines + 1] = text end
function GameTooltip_Hide() GameTooltip:Hide() end
function GameTooltip:SetItemByID(id) self.lines = { "item " .. id } end
function GameTooltip:SetSpellByID(id) self.lines = { "spell " .. id } end

-- Names the game knows (STUB.names.item[id] etc.); an item not there yet is asked for.
STUB.names = { item = {}, spell = {}, quest = {} }
STUB.itemRequests = {}
C_Item = {
    GetItemNameByID = function(id) return STUB.names.item[id] end,
    RequestLoadItemDataByID = function(id) STUB.itemRequests[#STUB.itemRequests + 1] = id end,
    GetItemQualityByID = function(id) return STUB.names.item[id] and 4 or nil end,
}
ITEM_QUALITY_COLORS = { [4] = { r = .64, g = .21, b = .93 } }
C_Spell = { GetSpellName = function(id) return STUB.names.spell[id] end,
    GetSpellTexture = function(id) return 2000000 + id end }
C_Item.GetItemIconByID = function(id) return 1000000 + id end
-- The empty-slot art for an equipment slot, as the game gives it.
function GetInventorySlotInfo(name) return 1, "Interface\\PaperDoll\\" .. name end
C_Item.GetItemInfoInstant = function(id) return id, nil, nil, STUB.names.equip and STUB.names.equip[id] end
STUB.names.equip = {}

-- The cursor: STUB.cursor_item holds an item being dragged.
function GetCursorInfo() if STUB.cursorItem then return "item", STUB.cursorItem end end
function ClearCursor() STUB.cursorItem = nil end

-- Shift-clicks go to the chat box; hooks run after it.
STUB.hooks = {}
function ChatEdit_InsertLink(link) for _, hook in ipairs(STUB.hooks.ChatEdit_InsertLink or {}) do hook(link) end; return false end
function hooksecurefunc(target, name, hook)
    if type(target) == "string" then target, name, hook = nil, target, name end
    if target then error("stub: only global hooks are stood in for", 2) end
    STUB.hooks[name] = STUB.hooks[name] or {}
    table.insert(STUB.hooks[name], hook)
end
C_QuestLog = { GetTitleForQuestID = function(id) return STUB.names.quest[id] end }
UISpecialFrames = {}
SlashCmdList = {}

local baseCreated = STUB.created      -- the game's own objects above don't count as ours
local baseFrames = #STUB.frames

C_AddOns = {
    GetAddOnMetadata = function(addon, field)
        if field == "Version" then return "0.0.0-test" end
    end,
}
function UpdateAddOnMemoryUsage() end
function GetAddOnMemoryUsage() return STUB.memoryKB end
function GetTime() return STUB.time or 1000 end
function time() return STUB.clock or 1766000000 end
function date(format, t) return os.date(format, t) end
function GetCursorPosition() return STUB.cursor[1], STUB.cursor[2] end
-- Mouse buttons are up unless a test holds one (STUB.mouseDown = true).
function IsMouseButtonDown() return STUB.mouseDown == true end
function GetMinimapShape() return STUB.minimapShape or "ROUND" end
function HideUIPanel(f) f:Hide() end

C_Timer = { After = function(seconds, fn) STUB.timers[#STUB.timers + 1] = fn end }

function PanelTemplates_SelectTab(tab) tab.selected = true end
function PanelTemplates_DeselectTab(tab) tab.selected = false end

-- Records each menu opened, so tests can pick from it.
MenuUtil = {
    CreateContextMenu = function(owner, generator)
        local root = { items = {} }
        function root:SetScrollMode(height) self.scroll = height end
        function root:CreateTitle(text) self.titles = self.titles or {}; self.titles[#self.titles + 1] = text end
        function root:CreateRadio(text, isSelected, setSelected, data)
            self.items[#self.items + 1] = { text = text, isSelected = isSelected, pick = setSelected, data = data }
        end
        generator(owner, root)
        STUB.menus[#STUB.menus + 1] = root
    end,
}

Settings = {
    RegisterCanvasLayoutCategory = function(panel, name)
        STUB.optionsPanel = panel
        return { name = name }
    end,
    RegisterAddOnCategory = function(category) STUB.optionsCategory = category end,
}

function geterrorhandler()
    return function(err) STUB.errors[#STUB.errors + 1] = tostring(err) end
end
function securecallfunction(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then geterrorhandler()(err) end
end

function strtrim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
function strlower(s) return s:lower() end
print = function(...)
    local parts = {}
    for i = 1, select("#", ...) do parts[i] = tostring((select(i, ...))) end
    STUB.printed[#STUB.printed + 1] = table.concat(parts, " ")
end

-- The game world a test sets up --------------------------------------------------------------------
-- STUB.game holds what the game would report about the logged-in character and the account.
STUB.game = {
    player = { guid = "Player-1-0001", name = "Soul", class = "WARLOCK", race = "Troll", raceToken = "Troll",
        faction = "Horde", level = 60 },
    professions = {},           -- list: { name, skill, line } (gaps allowed: false)
    bags = { [0] = { slots = 16 } }, -- bag index -> { { id, count }, ... } (false for an empty slot;
                                -- slots = n for a size larger than the list)
    equipped = {},              -- inventory slot -> item ID
    enchanted = {},             -- inventory slot -> enchant ID on the worn item
    achievements = {},          -- category -> { id, ... }
    achievementInfo = {},       -- id -> { name, desc, completed, points }
    renown = 0, maxPoints = 65, build = "70959",
    combat = false,
    trade = nil,                -- { profession, recipes = { [id] = learned }, linked, guild, npc }
    reps = {},                  -- the Reputation window's list: { factionID, name, currentStanding,
                                -- isHeader, isChild, isHeaderWithRep }
    folded = {},                -- factionID -> { name, currentStanding }: under a folded heading,
                                -- so only answered by ID
    instance = nil,             -- { name, kind = "party"/"raid", id } while inside one
}

function IsInInstance()
    local i = STUB.game.instance
    if not i then return false, "none" end
    return true, i.kind
end
function GetInstanceInfo()
    local i = STUB.game.instance or { name = "Orgrimmar", kind = "none", id = 1 }
    return i.name, i.kind, 1, "Normal", 5, 0, false, i.id
end
-- Addon links in chat: the game hands them to EventRegistry's "SetItemRef"; STUB.ClickLink(link)
-- clicks one.
local itemRefCallbacks = {}
EventRegistry = { RegisterCallback = function(_, event, fn, owner)
    if event == "SetItemRef" then itemRefCallbacks[#itemRefCallbacks + 1] = fn end
end }
function STUB.ClickLink(link)
    for _, fn in ipairs(itemRefCallbacks) do fn(nil, link) end
end

-- The Reputation window's list, and factions by ID (folded ones too; nil for one the character
-- can't have).
C_Reputation = {
    GetNumFactions = function() return #STUB.game.reps end,
    GetFactionDataByIndex = function(i) return STUB.game.reps[i] end,
    GetFactionDataByID = function(id)
        for _, data in ipairs(STUB.game.reps) do if data.factionID == id then return data end end
        local folded = STUB.game.folded[id]
        if folded then return { factionID = id, name = folded.name, currentStanding = folded.currentStanding } end
    end,
}
FACTION_INACTIVE = "Inactive"

function strupper(s) return s:upper() end
Enum = { BagIndex = { Backpack = 0, Bag_1 = 1, Bag_2 = 2, Bag_3 = 3, Bag_4 = 4, ReagentBag = 5,
    CharacterBankTab_1 = 6, CharacterBankTab_2 = 7, CharacterBankTab_3 = 8, CharacterBankTab_4 = 9,
    CharacterBankTab_5 = 10, CharacterBankTab_6 = 11 } }
INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED = 1, 19

local function player() return STUB.game.player end
function UnitGUID(unit) return unit == "player" and player().guid or nil end
-- Forever's newer shape: the surname in the second return (STUB.game.player.surname).
function UnitName(unit)
    if unit ~= "player" then return nil end
    return player().name, player().surname
end
function UnitLevel(unit) return unit == "player" and player().level or 0 end
function UnitClass(unit) local p = player(); return p.class:sub(1, 1) .. p.class:sub(2):lower(), p.class end
function UnitRace(unit) local p = player(); return p.race, p.raceToken end
function UnitFactionGroup(unit) return player().faction end
function InCombatLockdown() return STUB.game.combat end
function GetBuildInfo() return "1.60.1", STUB.game.build, "Dec 1 2026", 16001 end

function GetProfessions()
    local list = STUB.game.professions
    local out = {}
    for i = 1, 6 do out[i] = list[i] and i or nil end
    return out[1], out[2], out[3], out[4], out[5], out[6]
end
function GetProfessionInfo(index)
    local p = STUB.game.professions[index]
    return p.name, 0, p.skill, 300, 0, 0, p.line
end

C_Container = {
    GetContainerNumSlots = function(bag) local b = STUB.game.bags[bag]; return b and math.max(#b, b.slots or 0) or 0 end,
    GetContainerItemInfo = function(bag, slot)
        local item = STUB.game.bags[bag] and STUB.game.bags[bag][slot]
        if not item then return nil end
        return { itemID = item[1], stackCount = item[2], isBound = item.bound == true }
    end,
}
function GetInventoryItemID(unit, slot) return STUB.game.equipped[slot] end
-- A worn item's link, with its enchant (STUB.game.enchanted[slot] = enchant ID) as the game writes it.
function GetInventoryItemLink(unit, slot)
    local id = STUB.game.equipped[slot]
    if not id then return nil end
    return "|cff1eff00|Hitem:" .. id .. ":" .. (STUB.game.enchanted[slot] or "") .. "::::::::60:::::|h[Item " .. id .. "]|h|r"
end

local function trade() return STUB.game.trade or {} end
C_TradeSkillUI = {
    IsTradeSkillLinked = function() return trade().linked == true end,
    IsTradeSkillGuild = function() return trade().guild == true end,
    IsNPCCrafting = function() return trade().npc == true end,
    GetBaseProfessionInfo = function() return STUB.game.trade and { professionName = trade().profession } or nil end,
    GetAllRecipeIDs = function()
        local ids = {}
        for id in pairs(trade().recipes or {}) do ids[#ids + 1] = id end
        table.sort(ids)
        return ids
    end,
    GetRecipeInfo = function(id)
        local learned = (trade().recipes or {})[id]
        if learned == nil then return nil end
        return { recipeID = id, learned = learned }
    end,
}

function GetCategoryList()
    local cats = {}
    for cat in pairs(STUB.game.achievements) do cats[#cats + 1] = cat end
    table.sort(cats)
    return cats
end
function GetCategoryNumAchievements(cat) return #(STUB.game.achievements[cat] or {}) end
-- GetAchievementInfo(category, index) or GetAchievementInfo(id)
function GetAchievementInfo(a, b)
    local id = b and STUB.game.achievements[a][b] or a
    local info = STUB.game.achievementInfo[id]
    if not info then return nil end
    STUB.achievementReads = (STUB.achievementReads or 0) + 1
    return id, info.name, 10, info.completed or false, 1, 1, 26, info.desc
end
C_Traits = {
    GetTraitCurrencyForAchievement = function(currency, id)
        local info = STUB.game.achievementInfo[id]
        return currency == 4225 and info and info.points or 0
    end,
    GetMaxAvailableTraitCurrency = function() return STUB.game.maxPoints end,
}
C_MajorFactions = { GetCurrentRenownLevel = function(faction) return faction == 2802 and STUB.game.renown or 0 end }

-- Driving the stand-in from tests --------------------------------------------------------------
function STUB.Fire(event, ...)
    local listeners = {}
    for frame in pairs(STUB.events[event] or {}) do listeners[#listeners + 1] = frame end
    for _, frame in ipairs(listeners) do
        local handler = frame.scripts.OnEvent
        if handler then handler(frame, event, ...) end
    end
end

function STUB.RunTimers()
    local due = STUB.timers
    STUB.timers = {}
    for _, fn in ipairs(due) do fn() end
end

function STUB.Login(addonName)
    STUB.Fire("ADDON_LOADED", addonName)
    STUB.Fire("PLAYER_LOGIN")
end

function STUB.Slash(text) SlashCmdList.GAMEPLAN(text) end

function STUB.Listening(event) return next(STUB.events[event] or {}) ~= nil end

-- A button only takes the clicks it registered for (left only, unless it says otherwise).
function STUB.Click(button, mouseButton)
    mouseButton = mouseButton or "LeftButton"
    if mouseButton ~= "LeftButton" then
        local takes = false
        for _, click in ipairs(button.clicks or {}) do
            if click == mouseButton .. "Up" or click == mouseButton .. "Down" or click == "AnyUp" then takes = true end
        end
        if not takes then error("stub: this button doesn't take " .. mouseButton .. " clicks", 2) end
    end
    if button.kind == "CheckButton" then button.checked = not button.checked end
    button.scripts.OnClick(button, mouseButton or "LeftButton")
end

-- Frames, textures, font strings and font objects the addon has made, not the game's own.
function STUB.Count() return STUB.created - baseCreated end
function STUB.FrameCount() return #STUB.frames - baseFrames end

-- Every shown, clickable frame under `root`, in creation order.
function STUB.Clickables(root)
    local out = {}
    for i = baseFrames + 1, #STUB.frames do
        local f = STUB.frames[i]
        if f.scripts.OnClick and f:IsVisible() then
            local o = f
            while o and o ~= root do o = o.parent end
            if o == root then out[#out + 1] = f end
        end
    end
    return out
end

-- Reading an undefined global is an error from here on, except the saved data before it's loaded
-- and the optional library lookup (done with rawget, so it never reaches here).
STUB.MAY_BE_NIL = { GamePlanDB = true }
setmetatable(_G, { __index = function(_, key)
    if STUB.MAY_BE_NIL[key] then return nil end
    error("stub: global not defined: " .. tostring(key), 2)
end })

-- Types into an edit box as a player would: focus, text, then click away.
function STUB.Type(box, text)
    box:SetFocus()
    box:SetText(text)
    box:ClearFocus()
end

-- Every shown edit box under `root`, in creation order.
function STUB.EditBoxes(root)
    local out = {}
    for i = baseFrames + 1, #STUB.frames do
        local f = STUB.frames[i]
        if f.kind == "EditBox" and f:IsVisible() then
            local o = f
            while o and o ~= root do o = o.parent end
            if o == root then out[#out + 1] = f end
        end
    end
    return out
end

-- The text of every shown font string under `root`, joined, for "does the page say X" checks.
function STUB.TextShown(root)
    local out = {}
    for _, fs in ipairs(STUB.strings) do
        if fs.text and fs:IsVisible() then
            local o = fs
            while o and o ~= root do o = o.parent end
            if o == root then out[#out + 1] = fs.text end
        end
    end
    return table.concat(out, "\n")
end

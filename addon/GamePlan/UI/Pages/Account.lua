-- Game Plan -- UI/Pages/Account.lua
-- Account & data: the account's name, faction, ruleset and notes, and starting the plan afresh.
-- The website's CSV and Google Drive cards stay on the website (ADDON_DESIGN.md 8.8).

local _, ns = ...
local L, Style, W, Kit, Layout, Pages, State = ns.L, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State

local FIELD_WIDTH = 200
local RULESETS = { "Normal", "PvP", "Roleplaying", "Hardcore" }
local parts = {}

local function Account() return State.Get().account end
local function Set(key, value) Account()[key] = value; Pages.Changed("account") end

local function Build(frame)
    parts.section = W.Section(frame, L.ACCOUNT)
    parts.fields = {
        Kit.Field(frame, L.ACCOUNT_NAME, W.Edit(frame, { maxLetters = 40 },
            function() return Account().name end, function(text) Set("name", text) end)),
        Kit.Field(frame, L.F_FACTION, W.Dropdown(frame,
            function() return { { value = "", text = L.NOT_DECIDED }, { value = "Alliance", text = "Alliance" }, { value = "Horde", text = "Horde" } } end,
            function() return Account().faction end, function(value) Set("faction", value) end)),
        Kit.Field(frame, L.RULESET, W.Dropdown(frame,
            function()
                local list = {}
                for _, ruleset in ipairs(RULESETS) do list[#list + 1] = { value = ruleset, text = ruleset } end
                return list
            end,
            function() return Account().ruleset end, function(value) Set("ruleset", value) end)),
    }
    parts.pvpNote = W.Text(frame, "note")
    parts.pvpNote:SetText(L.PVP_RULESET_NOTE)
    parts.notesLabel = W.Text(frame, "label")
    parts.notesLabel:SetText(L.ACCOUNT_NOTES)
    parts.notes = W.Notes(frame, function() return Account().notes end, function(text) Set("notes", text) end, ns.Window.Relayout)

    parts.fresh = W.Section(frame, L.START_FRESH)
    parts.freshNote = W.Text(frame, "note")
    parts.freshNote:SetText(L.START_FRESH_NOTE)
    parts.freshButton = W.ConfirmButton(frame, L.START_FRESH, L.START_FRESH_CONFIRM, function()
        ns.db.state = State.Fresh()
        Pages.Changed("fresh")
        ns.Window.Open("roster")
    end)
end

local function Refresh()
    for _, field in ipairs(parts.fields) do field.control:Update() end
    parts.notes:Update()
    parts.pvp = Account().ruleset == "PvP"
end

local function Heading(column, section, width, gap)
    column:Add(section.heading, Style.Line("heading"), gap)
    column:Add(section.rule, 1, 4)
    section.rule:SetSize(width, 1)
end

local function LayoutPage(frame, width)
    local inner = width - 16
    local column = Layout.Column(frame, 8, 8)
    Heading(column, parts.section, inner)
    Kit.FlowFields(column, parts.fields, inner, math.min(FIELD_WIDTH, inner))
    if parts.pvp then column:Add(parts.pvpNote, W.Wrap(parts.pvpNote, inner), 8) else parts.pvpNote:Hide() end
    column:Add(parts.notesLabel, Style.Line("label"), 14)
    column:Add(parts.notes, parts.notes:Fit(inner), 2)
    Heading(column, parts.fresh, inner, 20)
    column:Add(parts.freshNote, W.Wrap(parts.freshNote, inner), 6)
    W.FitButton(parts.freshButton, 120)
    column:Add(parts.freshButton, parts.freshButton:GetHeight(), 8)
    return column.y + 8
end

ns.Window.AddPage("account", { Build = Build, Refresh = Refresh, Layout = LayoutPage })

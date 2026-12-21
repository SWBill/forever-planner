-- Game Plan -- UI/Pages/Account.lua
-- Account & data (ADDON_DESIGN.md 12, step 8d): one card for the account, with the profile in
-- use in its corner, and two tabs: Details (name, faction, ruleset, notes) and Data (profiles,
-- what's saved, and starting the plan afresh). The website's CSV and Google Drive cards stay on
-- the website (8.8).

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Parts = ns.Parts

local FIELD_WIDTH = 200
local RULESETS = { "Normal", "PvP", "Roleplaying", "Hardcore" }
local SUBS = { { key = "details" }, { key = "data" } }
local FACTION_COLOR = { Horde = "ff5a4a", Alliance = "4a9eff" }
local parts = { msg = "" }

local function Account() return State.Get().account end
local function Set(key, value) Account()[key] = value; Pages.Changed("account") end

local function Build(frame)
    parts.header = Parts.Header(frame)
    parts.tabs = Parts.CardTabs(frame, function(key) Pages.SetSub("account", key) end)
    parts.profile = W.Dropdown(frame,
        function()
            local list = {}
            for _, name in ipairs(State.ProfileNames()) do list[#list + 1] = { value = name, text = L.PROFILE_N:format(name) } end
            return list
        end,
        State.ProfileName, State.UseProfile)

    -- Details
    local details = CreateFrame("Frame", nil, frame)
    details:SetAllPoints(frame)
    parts.details = details
    parts.fields = {
        Kit.Field(details, L.ACCOUNT_NAME, W.Edit(details, { maxLetters = 40 },
            function() return Account().name end, function(text) Set("name", text) end)),
        Kit.Field(details, L.F_FACTION, W.Dropdown(details,
            function() return { { value = "", text = L.NOT_DECIDED }, { value = "Alliance", text = "Alliance" }, { value = "Horde", text = "Horde" } } end,
            function() return Account().faction end, function(value) Set("faction", value) end)),
        Kit.Field(details, L.RULESET, W.Dropdown(details,
            function()
                local list = {}
                for _, ruleset in ipairs(RULESETS) do list[#list + 1] = { value = ruleset, text = ruleset } end
                return list
            end,
            function() return Account().ruleset end, function(value) Set("ruleset", value) end)),
    }
    parts.pvpNote = W.Text(details, "note")
    parts.pvpNote:SetText(L.PVP_RULESET_NOTE)
    parts.notesLabel = W.Text(details, "label")
    parts.notesLabel:SetText(L.ACCOUNT_NOTES)
    parts.notes = W.Notes(details, function() return Account().notes end, function(text) Set("notes", text) end, ns.Window.Relayout)

    -- Data
    local data = CreateFrame("Frame", nil, frame)
    data:SetAllPoints(frame)
    parts.data = data
    parts.summary = W.Text(data, "body")
    parts.profilesHead = Parts.SectionHead(data)
    parts.renameLabel = W.Text(data, "label")
    parts.renameLabel:SetText(L.PROFILE_NAME)
    parts.rename = W.Edit(data, { maxLetters = 40 }, State.ProfileName, function(text)
        parts.msg = State.RenameProfile(text) and "" or L.PROFILE_NAME_TAKEN
        Pages.Changed("profile")
    end)
    parts.new = W.Button(data, L.NEW_PROFILE, function() State.NewProfile(L.PROFILE_BASE, false) end)
    parts.copy = W.Button(data, L.COPY_PROFILE, function() State.NewProfile(State.ProfileName(), true) end)
    parts.delete = W.ConfirmButton(data, L.DELETE_PROFILE, L.DELETE_PROFILE_CONFIRM, function() State.DeleteProfile(State.ProfileName()) end)
    parts.profileMsg = W.Text(data, "body")
    parts.freshBox = Parts.Box(data, "deep")
    parts.freshBox:SetAccent(1, .42, .37)
    parts.freshNote = W.Text(data, "note")
    parts.freshNote:SetText(L.START_FRESH_NOTE)
    parts.freshButton = W.ConfirmButton(data, L.START_FRESH, L.START_FRESH_CONFIRM, function()
        State.StartFresh()
        ns.Window.Open("roster")
    end)
end

local function Refresh()
    local state, account = State.Get(), Account()
    local legacy = Pages.Account()
    local toGet = 0
    for _, char in ipairs(state.chars) do toGet = toGet + Pages.ToGet(char) end
    local faction = account.faction ~= "" and Kit.Color(FACTION_COLOR[account.faction] or "ffffff", account.faction) or Kit.Color("muted", L.NOT_DECIDED)
    parts.header:Set({ icon = ns.ICON, name = account.name ~= "" and account.name or L.ACCOUNT,
        line = faction .. Kit.Color("muted", " · " .. L.RULESET_N:format(account.ruleset)),
        chips = { L.CHARACTERS_CHIP:format(#state.chars), L.LEGACY_CHIP:format(legacy.earned, legacy.proj - legacy.earned, Master.TOTAL),
            L.STILL_TO_GET_N:format(toGet) },
        control = parts.profile })
    parts.profile:Update()
    parts.sub = Pages.Sub("account", SUBS)
    parts.tabs:Set({ { key = "details", label = L.SUB_DETAILS }, { key = "data", label = L.SUB_DATA } }, parts.sub.key)
    parts.details:SetShown(parts.sub.key == "details")
    parts.data:SetShown(parts.sub.key == "data")

    for _, field in ipairs(parts.fields) do field.control:Update() end
    parts.notes:Update()
    parts.pvp = account.ruleset == "PvP"

    local seen
    for _, char in ipairs(state.chars) do
        local facts = Pages.Facts(char)
        if facts and facts.seen and facts.seen.level and (not seen or facts.seen.level > seen) then seen = facts.seen.level end
    end
    parts.summary:SetText(L.DATA_SUMMARY:format(#state.chars) .. (seen and ("\n" .. L.LAST_READ:format(date("%d %b %H:%M", seen))) or ""))
    local names = State.ProfileNames()
    parts.profilesHead:Set(L.PROFILES, #names, L.PROFILE_IN_USE:format(State.ProfileName()))
    parts.rename:Update()
    W.SetLocked(parts.delete, #names < 2)
    parts.profileMsg:SetText(parts.msg ~= "" and Kit.Color("warn", parts.msg) or "")
end

local function LayoutDetails(column, inside)
    Kit.FlowFields(column, parts.fields, inside, math.min(FIELD_WIDTH, inside))
    if parts.pvp then column:Add(parts.pvpNote, W.Wrap(parts.pvpNote, inside), 8) else parts.pvpNote:Hide() end
    column:Add(parts.notesLabel, Style.Line("label"), 14)
    column:Add(parts.notes, parts.notes:Fit(inside), 2)
end

local function LayoutData(column, inside)
    local frame = parts.data
    column:Add(parts.summary, W.Wrap(parts.summary, inside))
    column.y = column.y + 16
    column.y = column.y + parts.profilesHead:Layout(column.left, column.y, inside)
    column:Add(parts.renameLabel, Style.Line("label"), 8)
    column:Add(parts.rename, Style.Line("button") + 8, 2, parts.rename.inset)
    parts.rename:SetWidth(math.min(FIELD_WIDTH, inside) - parts.rename.inset * 2)
    if parts.profileMsg:GetText() ~= "" then column:Add(parts.profileMsg, W.Wrap(parts.profileMsg, inside), 4) else parts.profileMsg:Hide() end
    W.FitButton(parts.new, 100)
    column:Add(parts.new, parts.new:GetHeight(), 10)
    local x = column.left + parts.new:GetWidth() + 8
    for _, button in ipairs({ parts.copy, parts.delete }) do
        W.FitButton(button, 100)
        button:ClearAllPoints()
        button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, -(column.y - parts.new:GetHeight()))
        button:Show()
        x = x + button:GetWidth() + 8
    end
    column.y = column.y + 18
    local top = column.y
    W.FitButton(parts.freshButton, 120)
    local h = W.Wrap(parts.freshNote, inside - 24) + 10 + parts.freshButton:GetHeight() + 20
    parts.freshBox:Place(column.left, top, inside, h)
    parts.freshNote:ClearAllPoints()
    parts.freshNote:SetPoint("TOPLEFT", frame, "TOPLEFT", column.left + 12, -(top + 10))
    parts.freshNote:Show()
    parts.freshButton:ClearAllPoints()
    parts.freshButton:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", column.left + 12, -(top + h - 10))
    parts.freshButton:Show()
    column.y = top + h
end

local function LayoutPage(frame, width)
    local inner = width - 16
    W.FitButton(parts.profile, 160)
    local y = 8 + parts.header:Layout(8, 8, inner)
    y = y + parts.tabs:Layout(8, y, inner)
    local tab = parts.sub.key == "details" and parts.details or parts.data
    local column = Layout.Column(tab, 20, y + 12)
    if parts.sub.key == "details" then LayoutDetails(column, inner - 24) else LayoutData(column, inner - 24) end
    parts.header:Frame(8, 8, inner, column.y + 12 - 8)
    return column.y + 20
end

-- Window.Open("account", sub) picks a tab.
local function Open(sub)
    if sub then ns.db.ui.sub.account = sub end
end

ns.Window.AddPage("account", { Build = Build, Refresh = Refresh, Layout = LayoutPage, Open = Open })

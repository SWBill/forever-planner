-- Game Plan -- UI/Pages/Character.lua
-- The Character tab: a picker down the left, and the picked character's Details, Professions or
-- Legacy on the right, as on the website. Values the game has confirmed are locked and marked.

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Legacy = ns.Legacy

local FIELD_WIDTH = 170
local CRAFT_NAMES, GATHER = {}, Master.GATHER
for _, craft in ipairs(Master.CRAFT) do CRAFT_NAMES[#CRAFT_NAMES + 1] = craft[1] end

local function Char() return Pages.Selected() end
local function Changed() Pages.Changed("character") end

-- Choices for the dropdowns --------------------------------------------------------------------------

local function ProfessionChoices(noneText)
    local list = { { value = "", text = noneText }, { title = true, text = L.CRAFTING } }
    for _, name in ipairs(CRAFT_NAMES) do list[#list + 1] = { value = name, text = name } end
    list[#list + 1] = { title = true, text = L.GATHERING }
    for _, name in ipairs(GATHER) do list[#list + 1] = { value = name, text = name } end
    return list
end

local function ClassChoices()
    local list = {}
    for _, class in ipairs(Master.CLASSES) do list[#list + 1] = { value = class[1], text = class[1] } end
    return list
end

local function RaceChoices()
    local list = { { value = "", text = "—" } }
    for _, race in ipairs(Master.RACES) do
        list[#list + 1] = { value = race[1], text = race[1] .. (race[2] == "Both" and "" or " (" .. race[2] .. ")") }
    end
    return list
end

local function FactionChoices()
    local faction = State.Get().account.faction
    return { { value = "", text = L.ACCOUNT_DEFAULT .. (faction ~= "" and " (" .. faction .. ")" or "") },
        { value = "Horde", text = "Horde" }, { value = "Alliance", text = "Alliance" } }
end

local function SpecChoices()
    local char = Char()
    local list = { { value = "", text = "—" } }
    for _, spec in ipairs(char and Master.SPECS[char.cls] or {}) do list[#list + 1] = { value = spec, text = spec } end
    return list
end

local function SecondaryChoices()
    return { { value = "", text = L.NOT_PLANNED }, { value = "Levelling", text = L.LEVELLING }, { value = "Max", text = L.MAX } }
end

local function RankChoices()
    local list = { { value = 0, text = L.UNRANKED } }
    for rank = 1, 14 do list[#list + 1] = { value = rank, text = L.RANK_N:format(rank) } end
    return list
end

-- A field bound to one key of the picked character.
local function CharGet(key) return function() local c = Char(); return c and c[key] or "" end end

-- The shell every sub-page shares: picker, header and summary -------------------------------------------

local function Shell(frame)
    local shell = { frame = frame }
    shell.picker = Kit.Pool(function()
        local entry = CreateFrame("Button", nil, frame)
        entry.title = W.Text(entry, "body")
        entry.sub = W.Text(entry, "small")
        entry.score = W.Text(entry, "number")
        entry.score:SetJustifyH("RIGHT")
        entry.lit = entry:CreateTexture(nil, "BACKGROUND")
        entry.lit:SetAllPoints()
        entry.lit:SetColorTexture(1, .82, 0, .1)
        entry.hover = entry:CreateTexture(nil, "BACKGROUND")
        entry.hover:SetAllPoints()
        entry.hover:SetColorTexture(1, 1, 1, .05)
        entry.hover:Hide()
        entry:SetScript("OnEnter", function(self) self.hover:Show() end)
        entry:SetScript("OnLeave", function(self) self.hover:Hide() end)
        entry:SetScript("OnClick", function(self)
            State.Get().sel = self.id
            Pages.Changed("selection")
        end)
        return entry
    end)
    shell.add = W.Button(frame, L.ADD_CHARACTER, function() Pages.AddChar() end)
    shell.title = W.Text(frame, "heading")
    shell.order = W.Text(frame, "note")
    shell.summary = W.Text(frame, "body")
    shell.none = W.Text(frame, "note")
    shell.none:SetText(L.PICK_A_CHARACTER)
    shell.rule = frame:CreateTexture(nil, "ARTWORK")
    shell.rule:SetColorTexture(1, 1, 1, .12)

    function shell:Refresh(account)
        local state = State.Get()
        for i, char in ipairs(state.chars) do
            local entry = self.picker:Get(i)
            entry.id = char.id
            entry.title:SetText(Pages.Name(char, true))
            entry.sub:SetText(Kit.Color("muted", char.cls .. " · " .. L.LVL_N:format(Pages.Level(char))))
            entry.score:SetText(Pages.PointsText(account, char))
            entry.lit:SetShown(char.id == state.sel)
            entry:Show()
        end
        self.picker:HideFrom(#state.chars + 1)
        self.count = #state.chars
        local char = Char()
        self.char = char
        if not char then return end
        local index = 0
        for i, c in ipairs(state.chars) do if c == char then index = i end end
        self.title:SetText(Pages.Name(char, true))
        self.order:SetText(L.IN_LEVELLING_ORDER:format(index))
        local bits = {}
        if char.race ~= "" then bits[#bits + 1] = char.race end
        bits[#bits + 1] = char.cls
        bits[#bits + 1] = L.LEVEL_N:format(Pages.Level(char)) .. (char.levelGoal > char.level and " → " .. char.levelGoal or "")
        local profs = {}
        for _, prof in ipairs(Legacy.AllProfs(char)) do
            if not prof.drop then profs[#profs + 1] = prof.p .. " " .. prof.skill .. (prof.goal > prof.skill and "→" .. prof.goal or "") end
        end
        self.summary:SetText(table.concat(bits, " · ") .. (#profs > 0 and " · " .. table.concat(profs, ", ") or ""))
    end

    -- Places the picker and header; returns the editor's left edge, width and the top of its body.
    function shell:Layout(width)
        local inner = width - 16
        local pickerWidth = math.max(170, math.min(230, math.floor(inner * .26)))
        local y = 8
        for i = 1, self.count do
            local entry = self.picker.items[i]
            entry.title:ClearAllPoints()
            entry.title:SetPoint("TOPLEFT", 6, -4)
            entry.score:ClearAllPoints()
            entry.score:SetPoint("TOPRIGHT", -6, -4)
            local pointsWidth = math.ceil(entry.score:GetStringWidth()) + 4
            local h = W.Wrap(entry.title, pickerWidth - 18 - pointsWidth)
            entry.sub:ClearAllPoints()
            entry.sub:SetPoint("TOPLEFT", entry.title, "BOTTOMLEFT", 0, -1)
            h = h + 1 + W.Wrap(entry.sub, pickerWidth - 12)
            entry:ClearAllPoints()
            entry:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 8, -y)
            entry:SetSize(pickerWidth, h + 8)
            y = y + h + 10
        end
        W.FitButton(self.add, pickerWidth)
        self.add:ClearAllPoints()
        self.add:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 8, -(y + 4))
        self.pickerBottom = y + 4 + self.add:GetHeight()

        local left = 8 + pickerWidth + 16
        local editorWidth = width - left - 8
        local hasChar = self.char ~= nil
        for _, region in ipairs({ self.title, self.order, self.summary, self.rule }) do region:SetShown(hasChar) end
        self.none:SetShown(not hasChar)
        local column = Layout.Column(self.frame, left, 8)
        if not hasChar then
            column:Add(self.none, W.Wrap(self.none, editorWidth))
            return left, editorWidth, column
        end
        self.order:SetWidth(0)
        local orderWidth = math.ceil(self.order:GetStringWidth()) + 4
        column:Add(self.title, W.Wrap(self.title, editorWidth - orderWidth - 8))
        self.order:ClearAllPoints()
        self.order:SetPoint("TOPRIGHT", self.frame, "TOPLEFT", left + editorWidth, -10)
        column:Add(self.rule, 1, 4)
        self.rule:SetSize(editorWidth, 1)
        column:Add(self.summary, W.Wrap(self.summary, editorWidth), 6)
        return left, editorWidth, column
    end

    return shell
end

-- A heading with a rule, placed in a column of the given width.
local function AddSection(column, section, width, gap)
    column:Add(section.heading, Style.Line("heading"), gap or 16)
    column:Add(section.rule, 1, 4)
    section.rule:SetSize(width, 1)
end

-- A field whose label shows when the game has confirmed it.
local function Labelled(frame, label, control, lockKey)
    local field = Kit.Field(frame, label, control)
    field.text, field.lockKey = label, lockKey
    return field
end

local function UpdateFields(fields, char)
    for _, field in ipairs(fields) do
        if field.control.Update then field.control:Update() end
        local key = type(field.lockKey) == "function" and field.lockKey(char) or field.lockKey
        local locked = key and key ~= "" and Pages.Locked(char, key)
        W.SetLocked(field.control, locked or field.disabled or false)
        field.label:SetText(field.text .. (locked and Pages.FromGame(char, key) or ""))
    end
end

-- Details -------------------------------------------------------------------------------------------------

local function DetailsPage()
    local p = {}
    local function Build(frame)
        p.shell = Shell(frame)
        local function Text(key, transform)
            return W.Edit(frame, { maxLetters = 40 }, CharGet(key), function(text)
                local char = Char()
                if char then char[key] = transform and transform(text) or text; Changed() end
            end)
        end
        local function Choice(key, choices)
            return W.Dropdown(frame, choices, CharGet(key), function(value)
                local char = Char()
                if char then char[key] = value; Changed() end
            end)
        end
        local function Number(key, onSet)
            return W.Edit(frame, { numeric = true, maxLetters = 2 }, CharGet(key), function(text)
                local char = Char()
                if char then onSet(char, Pages.Num(text, 0, 60, 0)); Changed() end
            end)
        end
        p.fields = {
            Labelled(frame, L.F_NAME, Text("name", function(t) t = t:match("^%s*(.-)%s*$"); return t ~= "" and t or L.UNNAMED end), "name"),
            Labelled(frame, L.F_SURNAME, Text("surname")),
            Labelled(frame, L.F_CLASS, Choice("cls", ClassChoices), "cls"),
            Labelled(frame, L.F_RACE, Choice("race", RaceChoices), "race"),
            Labelled(frame, L.F_FACTION, Choice("faction", FactionChoices), "faction"),
            Labelled(frame, L.F_SPEC1, Choice("spec1", SpecChoices)),
            Labelled(frame, L.F_SPEC2, Choice("spec2", SpecChoices)),
            Labelled(frame, L.F_LEVEL, Number("level", function(c, n)
                c.level = n
                if c.levelGoal < c.level then c.levelGoal = c.level end
            end), "level"),
            Labelled(frame, L.F_LEVEL_GOAL, Number("levelGoal", function(c, n) c.levelGoal = n end)),
        }
        p.faction = p.fields[5]
        p.problem = W.Text(frame, "body")
        p.hc = W.Check(frame, L.HARDCORE, function(on) local c = Char(); if c then c.hc = on; Changed() end end)
        p.noLegacy = W.Check(frame, L.IGNORE_FOR_LEGACY, function(on) local c = Char(); if c then c.noLegacy = on; Changed() end end)
        p.noLegacyNote = W.Text(frame, "note")
        p.noLegacyNote:SetText(L.IGNORE_FOR_LEGACY_NOTE)
        p.notesLabel = W.Text(frame, "label")
        p.notesLabel:SetText(L.F_NOTES)
        p.notes = W.Notes(frame, CharGet("notes"), function(text)
            local c = Char()
            if c then c.notes = text; Changed() end
        end, ns.Window.Relayout)
        p.delete = W.ConfirmButton(frame, L.DELETE_CHARACTER, L.DELETE_CHARACTER_CONFIRM, function()
            local c = Char()
            if c then ns.Characters.Remove(c.id) end
        end)
    end

    local function Refresh()
        local account = Pages.Account()
        p.shell:Refresh(account)
        local char = p.shell.char
        if not char then return end
        local race = Pages.RACE[char.race]
        p.faction.shown = char.race == "" or (race and race.faction == "Both") or false
        UpdateFields(p.fields, char)
        local problem = Pages.RaceProblem(char)
        p.problem:SetText(problem ~= "" and Kit.Color("warn", problem) or "")
        p.hc:SetChecked(char.hc)
        p.noLegacy:SetChecked(char.noLegacy)
        p.notes:Update()
    end

    local function LayoutPage(frame, width)
        local left, editorWidth, column = p.shell:Layout(width)
        local char = p.shell.char
        local regions = { p.problem, p.hc, p.noLegacy, p.noLegacyNote, p.notesLabel, p.notes, p.delete }
        for _, region in ipairs(regions) do region:SetShown(char ~= nil) end
        if not char then
            for _, field in ipairs(p.fields) do field.label:Hide(); field.control:Hide() end
            return math.max(column.y, p.shell.pickerBottom) + 8
        end
        Kit.FlowFields(column, p.fields, editorWidth, math.min(FIELD_WIDTH, editorWidth))
        if p.problem:GetText() ~= "" then column:Add(p.problem, W.Wrap(p.problem, editorWidth), 8) else p.problem:Hide() end
        W.FitCheck(p.hc)
        W.FitCheck(p.noLegacy)
        column:Add(p.hc, p.hc:GetHeight(), 12)
        column:Add(p.noLegacy, p.noLegacy:GetHeight(), 4)
        column:Add(p.noLegacyNote, W.Wrap(p.noLegacyNote, editorWidth - 28), 0, 28)
        column:Add(p.notesLabel, Style.Line("label"), 14)
        column:Add(p.notes, p.notes:Fit(editorWidth), 2)
        W.FitButton(p.delete, 120)
        column:Add(p.delete, p.delete:GetHeight(), 14)
        return math.max(column.y, p.shell.pickerBottom) + 8
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

-- Professions ---------------------------------------------------------------------------------------------

local function ProfessionsPage()
    local p = {}
    local function Slot(i) local c = Char(); return c and c.profs[i] end

    local function Build(frame)
        p.shell = Shell(frame)
        p.section = W.Section(frame, L.PROFESSIONS)
        p.sectionNote = W.Text(frame, "note")
        p.sectionNote:SetText(L.PROFESSIONS_NOTE)
        p.slots = {}
        for i = 1, 2 do
            local slot = {}
            local function SlotNumber(key, after)
                return W.Edit(frame, { numeric = true, maxLetters = 3 },
                    function() local s = Slot(i); if not s then return "" end; return after and s.after[key] or s[key] end,
                    function(text)
                        local s = Slot(i)
                        if not s then return end
                        local n = Pages.Num(text, 0, 300, 0)
                        local target = after and s.after or s
                        target[key] = n
                        if key == "skill" and target.goal < target.skill then target.goal = target.skill end
                        Changed()
                    end)
            end
            slot.fields = {
                Labelled(frame, L.PROFESSION_N:format(i), W.Dropdown(frame, function() return ProfessionChoices(L.NONE) end,
                    function() local s = Slot(i); return s and s.p or "" end,
                    function(value)
                        local s = Slot(i)
                        if not s then return end
                        s.p = value
                        if value == "" then s.skill, s.goal, s.drop, s.after = 0, 300, false, State.BlankAfter() end
                        Changed()
                    end)),
                Labelled(frame, L.SKILL_NOW, SlotNumber("skill"), function(c) return c.profs[i].p end),
                Labelled(frame, L.GOAL, SlotNumber("goal")),
            }
            slot.drop = W.Check(frame, L.DROP_AT_60, function(on) local s = Slot(i); if s then s.drop = on; Changed() end end)
            slot.afterFields = {
                Labelled(frame, "", W.Dropdown(frame, function() return ProfessionChoices(L.NOT_DECIDED) end,
                    function() local s = Slot(i); return s and s.after.p or "" end,
                    function(value)
                        local s = Slot(i)
                        if not s then return end
                        if value == "" then s.after = State.BlankAfter() else s.after.p = value end
                        Changed()
                    end)),
                Labelled(frame, L.SKILL_NOW, SlotNumber("skill", true), function(c) return c.profs[i].after.p end),
                Labelled(frame, L.GOAL, SlotNumber("goal", true)),
            }
            slot.afterWarn = W.Text(frame, "body")
            p.slots[i] = slot
        end
        p.lifetime = W.Text(frame, "note")
        p.same = W.Text(frame, "body")
        p.secondaries = {}
        for i, secondary in ipairs(Master.SECONDARY) do
            local key = secondary[1]
            p.secondaries[i] = Labelled(frame, secondary[2], W.Dropdown(frame, SecondaryChoices, CharGet(key), function(value)
                local c = Char()
                if c then c[key] = value; Changed() end
            end), secondary[2])
        end
    end

    local function Refresh()
        p.shell:Refresh(Pages.Account())
        local char = p.shell.char
        if not char then return end
        for i, slot in ipairs(p.slots) do
            local prof = char.profs[i]
            slot.fields[2].disabled = prof.p == ""
            slot.fields[3].disabled = prof.p == ""
            UpdateFields(slot.fields, char)
            slot.drop:SetChecked(prof.drop)
            W.SetLocked(slot.drop, prof.p == "")
            slot.showAfter = prof.p ~= "" and prof.drop
            if slot.showAfter then
                slot.afterFields[1].text = L.REPLACE_AT_60:format(prof.p)
                slot.afterFields[2].disabled = prof.after.p == ""
                slot.afterFields[3].disabled = prof.after.p == ""
                UpdateFields(slot.afterFields, char)
                local other = char.profs[3 - i]
                local dup = prof.after.p ~= "" and (prof.after.p == prof.p or (other.p == prof.after.p and not other.drop))
                slot.afterWarn:SetText(dup and Kit.Color("warn", L.ALREADY_KEPT:format(prof.after.p)) or "")
            end
        end
        local all = Legacy.AllProfs(char)
        if #all > 2 then
            local names = {}
            for _, prof in ipairs(all) do
                names[#names + 1] = prof.p .. (prof.drop and L.DROPPED_AT_60 or prof.after and L.FROM_60 or "")
            end
            p.lifetime:SetText(L.TRAINS_N:format(char.name, #all, table.concat(names, ", ")))
        else
            p.lifetime:SetText("")
        end
        p.same:SetText(char.profs[1].p ~= "" and char.profs[1].p == char.profs[2].p and Kit.Color("warn", L.SAME_PROFESSION) or "")
        UpdateFields(p.secondaries, char)
    end

    local function LayoutPage(frame, width)
        local left, editorWidth, column = p.shell:Layout(width)
        local char = p.shell.char
        local all = { p.section.heading, p.section.rule, p.sectionNote, p.lifetime, p.same }
        for _, region in ipairs(all) do region:SetShown(char ~= nil) end
        local fieldWidth = math.min(FIELD_WIDTH - 30, editorWidth)
        for _, slot in ipairs(p.slots) do
            slot.drop:SetShown(char ~= nil)
            for _, field in ipairs(slot.fields) do field.shown = char ~= nil end
            for _, field in ipairs(slot.afterFields) do field.shown = char ~= nil and slot.showAfter end
            slot.afterWarn:SetShown(char ~= nil and slot.showAfter and slot.afterWarn:GetText() ~= "")
        end
        for _, field in ipairs(p.secondaries) do field.shown = char ~= nil end
        if not char then
            for _, slot in ipairs(p.slots) do Kit.FlowFields(column, slot.fields, editorWidth, fieldWidth); Kit.FlowFields(column, slot.afterFields, editorWidth, fieldWidth) end
            Kit.FlowFields(column, p.secondaries, editorWidth, fieldWidth)
            return math.max(column.y, p.shell.pickerBottom) + 8
        end
        AddSection(column, p.section, editorWidth)
        column:Add(p.sectionNote, W.Wrap(p.sectionNote, editorWidth), 4)
        for _, slot in ipairs(p.slots) do
            Kit.FlowFields(column, slot.fields, editorWidth, fieldWidth)
            W.FitCheck(slot.drop)
            column:Add(slot.drop, slot.drop:GetHeight(), 6)
            if slot.showAfter then
                Kit.FlowFields(column, slot.afterFields, editorWidth - 20, fieldWidth, 20)
                if slot.afterWarn:IsShown() then column:Add(slot.afterWarn, W.Wrap(slot.afterWarn, editorWidth - 20), 6, 20) end
            else
                Kit.FlowFields(column, slot.afterFields, editorWidth, fieldWidth)
            end
        end
        if p.lifetime:GetText() ~= "" then column:Add(p.lifetime, W.Wrap(p.lifetime, editorWidth), 10) else p.lifetime:Hide() end
        if p.same:GetText() ~= "" then column:Add(p.same, W.Wrap(p.same, editorWidth), 8) else p.same:Hide() end
        Kit.FlowFields(column, p.secondaries, editorWidth, fieldWidth)
        return math.max(column.y, p.shell.pickerBottom) + 8
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

-- Legacy ---------------------------------------------------------------------------------------------------

local SEG_OPTIONS = { { "none", "—" }, { "plan", L.SEG_PLAN }, { "done", L.SEG_DONE }, { "ignore", L.SEG_IGNORE } }
local GROUPS = { { "dng", L.DUNGEONS }, { "raid", L.RAIDS }, { "adv", L.ADVENTURE } }

local function LegacyPage()
    local p = {}

    local function Toggle(frame, challenge)
        local id = challenge[1]
        local row = { name = W.Text(frame, "body"), desc = W.Text(frame, "small") }
        row.name:SetText(challenge[2])
        row.desc:SetText(challenge[3])
        row.seg = W.Seg(frame, SEG_OPTIONS,
            function() local c = Char(); return c and c.t[id] or "none" end,
            function(value)
                local c = Char()
                if not c then return end
                c.t[id] = value ~= "none" and value or nil
                Changed()
            end)
        return row
    end

    local function Build(frame)
        p.shell = Shell(frame)
        p.ignored = W.Text(frame, "body")
        p.pvp = W.Section(frame, L.PVP)
        p.hcNote = W.Text(frame, "note")
        p.hcNote:SetText(L.PVP_HARDCORE)
        local function Rank(key, onSet)
            return W.Dropdown(frame, RankChoices, CharGet(key), function(value)
                local c = Char()
                if c then onSet(c, value); Changed() end
            end)
        end
        p.ranks = {
            Labelled(frame, L.RANK_NOW, Rank("rank", function(c, n) c.rank = n; if c.rankGoal < c.rank then c.rankGoal = c.rank end end)),
            Labelled(frame, L.RANK_GOAL, Rank("rankGoal", function(c, n) c.rankGoal = n end)),
        }
        p.toggles = { pvp = {} }
        for _, challenge in ipairs(Master.TOGGLES.pvp) do table.insert(p.toggles.pvp, Toggle(frame, challenge)) end
        p.groups = {}
        for _, group in ipairs(GROUPS) do
            local g = { section = W.Section(frame, group[2]), rows = {} }
            for _, challenge in ipairs(Master.TOGGLES[group[1]]) do table.insert(g.rows, Toggle(frame, challenge)) end
            p.groups[#p.groups + 1] = g
        end
        p.adds = W.Section(frame, "")
        p.addsCount = W.Text(frame, "number")
        p.addsList = W.Text(frame, "body")
        p.dupNote = W.Text(frame, "body")
        p.dupNote:SetText(Kit.Color("warn", L.DUP_NOTE))
        p.dupList = W.Text(frame, "body")
    end

    local function Rows()
        local rows = {}
        for _, row in ipairs(p.toggles.pvp) do rows[#rows + 1] = row end
        for _, g in ipairs(p.groups) do for _, row in ipairs(g.rows) do rows[#rows + 1] = row end end
        return rows
    end

    local function Refresh()
        local account = Pages.Account()
        p.shell:Refresh(account)
        local char = p.shell.char
        if not char then return end
        p.ignored:SetText(L.LEGACY_IGNORED:format(char.name))
        UpdateFields(p.ranks, char)
        for _, row in ipairs(Rows()) do
            row.seg:Update()
        end
        local mine = Legacy.Contributions(account, char)
        p.adds.heading:SetText(L.POINTS_ADDS:format(char.name))
        p.addsCount:SetText(L.N_EARNED_PLANNED:format(#mine.done, Kit.Color("plan", #mine.plan)))
        local names = {}
        for _, id in ipairs(mine.done) do names[#names + 1] = Kit.Color("done", Legacy.BY_ID[id].name) end
        for _, id in ipairs(mine.plan) do names[#names + 1] = Kit.Color("plan", Legacy.BY_ID[id].name) end
        if #names == 0 and #mine.dup == 0 then
            p.addsList:SetText(Kit.Color("muted", L.ADDS_NOTHING))
        else
            p.addsList:SetText(table.concat(names, ", "))
        end
        local dups = {}
        for _, dup in ipairs(mine.dup) do
            dups[#dups + 1] = Legacy.BY_ID[dup.id].name .. Kit.Color("muted", " · " .. (dup.by and dup.by.name or L.DONE_IN_GAME))
        end
        p.dupList:SetText(table.concat(dups, ", "))
        p.hasDups = #dups > 0
    end

    local function LayoutRow(column, row, width)
        local segWidth, segHeight = row.seg:Fit()
        local textWidth = width - segWidth - 12
        local h = W.Wrap(row.name, textWidth)
        column:Add(row.name, h, 8)
        row.seg:ClearAllPoints()
        row.seg:SetPoint("TOPRIGHT", column.parent, "TOPLEFT", column.left + width, -(column.y - h))
        local d = W.Wrap(row.desc, textWidth)
        column:Add(row.desc, d, 1)
        if h + d + 1 < segHeight then column:Skip(segHeight - h - d - 1) end
    end

    local function LayoutPage(frame, width)
        local left, editorWidth, column = p.shell:Layout(width)
        local char = p.shell.char
        local active = char ~= nil and not char.noLegacy
        local pvpOn = active and not char.hc
        p.ignored:SetShown(char ~= nil and char.noLegacy)
        for _, region in ipairs({ p.pvp.heading, p.pvp.rule, p.adds.heading, p.adds.rule, p.addsCount, p.addsList }) do region:SetShown(active) end
        p.hcNote:SetShown(active and char.hc)
        p.dupNote:SetShown(active and p.hasDups)
        p.dupList:SetShown(active and p.hasDups)
        for _, field in ipairs(p.ranks) do field.shown = pvpOn end
        for _, row in ipairs(p.toggles.pvp) do
            row.name:SetShown(pvpOn); row.desc:SetShown(pvpOn); row.seg:SetShown(pvpOn)
        end
        for _, g in ipairs(p.groups) do
            g.section.heading:SetShown(active); g.section.rule:SetShown(active)
            for _, row in ipairs(g.rows) do row.name:SetShown(active); row.desc:SetShown(active); row.seg:SetShown(active) end
        end
        if not char then
            Kit.FlowFields(column, p.ranks, editorWidth, FIELD_WIDTH)
            return math.max(column.y, p.shell.pickerBottom) + 8
        end
        if char.noLegacy then
            column:Add(p.ignored, W.Wrap(p.ignored, editorWidth), 12)
            Kit.FlowFields(column, p.ranks, editorWidth, FIELD_WIDTH)
            return math.max(column.y, p.shell.pickerBottom) + 8
        end
        AddSection(column, p.pvp, editorWidth)
        if char.hc then
            column:Add(p.hcNote, W.Wrap(p.hcNote, editorWidth), 6)
            Kit.FlowFields(column, p.ranks, editorWidth, FIELD_WIDTH)
        else
            Kit.FlowFields(column, p.ranks, editorWidth, math.min(FIELD_WIDTH, editorWidth))
            for _, row in ipairs(p.toggles.pvp) do LayoutRow(column, row, editorWidth) end
        end
        for _, g in ipairs(p.groups) do
            AddSection(column, g.section, editorWidth)
            for _, row in ipairs(g.rows) do LayoutRow(column, row, editorWidth) end
        end
        AddSection(column, p.adds, editorWidth)
        p.addsCount:ClearAllPoints()
        p.addsCount:SetPoint("BOTTOMRIGHT", p.adds.rule, "TOPRIGHT", 0, 4)
        column:Add(p.addsList, W.Wrap(p.addsList, editorWidth), 6)
        if p.hasDups then
            column:Add(p.dupNote, W.Wrap(p.dupNote, editorWidth), 10)
            column:Add(p.dupList, W.Wrap(p.dupList, editorWidth), 4)
        end
        return math.max(column.y, p.shell.pickerBottom) + 8
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

ns.Window.AddPage("character/details", DetailsPage())
ns.Window.AddPage("character/professions", ProfessionsPage())
ns.Window.AddPage("character/legacy", LegacyPage())

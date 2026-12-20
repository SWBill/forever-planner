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
        entry.bg = entry:CreateTexture(nil, "BACKGROUND", nil, -8)
        entry.bg:SetAllPoints()
        entry.bg:SetColorTexture(0, 0, 0, .3)
        entry.tint = entry:CreateTexture(nil, "BACKGROUND", nil, -7)
        entry.tint:SetAllPoints()
        entry.tint:SetTexture("Interface\\Buttons\\WHITE8X8")
        entry.edge = entry:CreateTexture(nil, "BORDER")
        entry.edge:SetPoint("TOPLEFT")
        entry.edge:SetPoint("BOTTOMLEFT")
        entry.edge:SetWidth(3)
        entry.lit = Kit.Atlas(entry, "auctionhouse-ui-row-select", { 1, .82, 0, .14 }, "BACKGROUND")
        entry.hover = Kit.Atlas(entry, "auctionhouse-ui-row-highlight", { 1, 1, 1, .06 }, "BACKGROUND")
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
    shell.header = Kit.Card(frame, "")
    shell.summary = W.Text(frame, "body")
    shell.none = W.Text(frame, "note")
    shell.none:SetText(L.PICK_A_CHARACTER)

    function shell:Refresh(account)
        local state = State.Get()
        for i, char in ipairs(state.chars) do
            local entry = self.picker:Get(i)
            entry.id = char.id
            entry.title:SetText(Pages.Name(char, true))
            entry.sub:SetText(Kit.Color("muted", char.cls .. " · " .. L.LVL_N:format(Pages.Level(char))))
            entry.score:SetText(Pages.PointsText(account, char))
            entry.lit:SetShown(char.id == state.sel)
            local r, g, b = Kit.ClassRGB(char.cls)
            entry.edge:SetColorTexture(r, g, b, .9)
            entry.tint:SetGradient("HORIZONTAL", CreateColor(r, g, b, char.id == state.sel and .3 or .14), CreateColor(r, g, b, 0))
            entry:Show()
        end
        self.picker:HideFrom(#state.chars + 1)
        self.count = #state.chars
        local char = Char()
        self.char = char
        if not char then return end
        local index = 0
        for i, c in ipairs(state.chars) do if c == char then index = i end end
        self.header:SetTitle(Kit.ClassIcon(char.cls) .. Pages.FullName(char))
        self.header.heading:SetTextColor(Kit.ClassRGB(char.cls))
        self.header:SetAccent(Kit.ClassRGB(char.cls))
        self.header:SetNote(L.IN_LEVELLING_ORDER:format(index))
        local bits = {}
        if char.race ~= "" then bits[#bits + 1] = char.race end
        bits[#bits + 1] = char.cls
        bits[#bits + 1] = L.LEVEL_N:format(Pages.Level(char)) .. (char.levelGoal > char.level and " " .. Kit.ARROW .. " " .. char.levelGoal or "")
        local profs = {}
        for _, prof in ipairs(Legacy.AllProfs(char)) do
            if not prof.drop then profs[#profs + 1] = prof.p .. " " .. prof.skill .. (prof.goal > prof.skill and Kit.ARROW .. prof.goal or "") end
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
            entry.title:SetPoint("TOPLEFT", 9, -5)
            entry.score:ClearAllPoints()
            entry.score:SetPoint("TOPRIGHT", -6, -5)
            local pointsWidth = math.ceil(entry.score:GetStringWidth()) + 4
            local h = W.Wrap(entry.title, pickerWidth - 21 - pointsWidth)
            entry.sub:ClearAllPoints()
            entry.sub:SetPoint("TOPLEFT", entry.title, "BOTTOMLEFT", 0, -1)
            h = h + 1 + W.Wrap(entry.sub, pickerWidth - 12)
            entry:ClearAllPoints()
            entry:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 8, -y)
            entry:SetSize(pickerWidth, h + 10)
            y = y + h + 14
        end
        W.FitButton(self.add, pickerWidth)
        self.add:ClearAllPoints()
        self.add:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 8, -(y + 4))
        self.pickerBottom = y + 4 + self.add:GetHeight()

        local left = 8 + pickerWidth + 16
        local editorWidth = width - left - 8
        local hasChar = self.char ~= nil
        self.summary:SetShown(hasChar)
        self.none:SetShown(not hasChar)
        local column = Layout.Column(self.frame, left, 8)
        if not hasChar then
            self.header:Hide()
            column:Add(self.none, W.Wrap(self.none, editorWidth))
            return left, editorWidth, column
        end
        local inside = column:BeginCard(self.header, editorWidth)
        column:Add(self.summary, W.Wrap(self.summary, inside))
        column:EndCard(self.header)
        return left, editorWidth, column
    end

    return shell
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
            Labelled(frame, L.F_SURNAME, Text("surname"), "surname"),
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
        p.card = Kit.Card(frame, L.SUB_DETAILS)
        p.notesCard = Kit.Card(frame, L.F_NOTES)
        p.problem = W.Text(frame, "body")
        p.hc = W.Check(frame, L.HARDCORE, function(on) local c = Char(); if c then c.hc = on; Changed() end end)
        p.noLegacy = W.Check(frame, L.IGNORE_FOR_LEGACY, function(on) local c = Char(); if c then c.noLegacy = on; Changed() end end)
        p.noLegacyNote = W.Text(frame, "note")
        p.noLegacyNote:SetText(L.IGNORE_FOR_LEGACY_NOTE)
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
        local regions = { p.problem, p.hc, p.noLegacy, p.noLegacyNote, p.notes, p.delete }
        for _, region in ipairs(regions) do region:SetShown(char ~= nil) end
        if not char then
            p.card:Hide()
            p.notesCard:Hide()
            for _, field in ipairs(p.fields) do field.label:Hide(); field.control:Hide() end
            return math.max(column.y, p.shell.pickerBottom) + 8
        end
        local inside = column:BeginCard(p.card, editorWidth)
        Kit.FlowFields(column, p.fields, inside, math.min(FIELD_WIDTH, inside))
        if p.problem:GetText() ~= "" then column:Add(p.problem, W.Wrap(p.problem, inside), 8) else p.problem:Hide() end
        W.FitCheck(p.hc)
        W.FitCheck(p.noLegacy)
        column:Add(p.hc, p.hc:GetHeight(), 12)
        column:Add(p.noLegacy, p.noLegacy:GetHeight(), 4)
        column:Add(p.noLegacyNote, W.Wrap(p.noLegacyNote, inside - 28), 0, 28)
        column:EndCard(p.card)
        inside = column:BeginCard(p.notesCard, editorWidth)
        column:Add(p.notes, p.notes:Fit(inside))
        column:EndCard(p.notesCard)
        W.FitButton(p.delete, 120)
        column:Add(p.delete, p.delete:GetHeight(), 12)
        return math.max(column.y, p.shell.pickerBottom) + 8
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

-- Professions ---------------------------------------------------------------------------------------------

local function ProfessionsPage()
    local p = {}
    local RefreshRecipes
    local function Slot(i) local c = Char(); return c and c.profs[i] end

    local function Build(frame)
        p.shell = Shell(frame)
        p.section = Kit.Card(frame, L.PROFESSIONS)
        p.secondaryCard = Kit.Card(frame, L.SECONDARY_PROFESSIONS)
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
        p.recipesCard = Kit.Card(frame, L.RECIPES_WANTED)
        p.recipesNone = W.Text(frame, "note")
        p.recipesFoot = W.Text(frame, "note")
        p.recipesFoot:SetText(L.RECIPES_FOOT)
        p.recipes = Kit.Pool(function()
            local row = { name = W.Text(frame, "body"), note = W.Text(frame, "small"), low = W.Text(frame, "body"),
                reqLabel = W.Text(frame, "label"), line = frame:CreateTexture(nil, "BORDER") }
            row.line:SetColorTexture(1, 1, 1, .07)
            row.reqLabel:SetText(L.NEEDS_SKILL)
            row.req = W.Edit(frame, { numeric = true, maxLetters = 3 },
                function() local v = (State.Get().account.recipeSkill or {})[tostring(row.spell)]; return v and tostring(v) or "" end,
                function(text)
                    local account = State.Get().account
                    account.recipeSkill = account.recipeSkill or {}
                    local n = Pages.Num(text, 0, 300, 0)
                    account.recipeSkill[tostring(row.spell)] = n > 0 and n or nil
                    Changed()
                end)
            row.seg = W.Seg(frame, { { "", L.NOT_CHECKED }, { true, L.KNOWN }, { false, L.NOT_KNOWN } },
                function()
                    local c = Char()
                    local v = c and c.recipes[tostring(row.spell)]
                    if v == nil then return "" end
                    return v
                end,
                function(value)
                    local c = Char()
                    if not c then return end
                    if value == "" then c.recipes[tostring(row.spell)] = nil else c.recipes[tostring(row.spell)] = value end
                    Changed()
                end)
            function row:Hide()
                for _, r in ipairs({ self.name, self.note, self.low, self.reqLabel, self.line, self.req, self.seg }) do r:Hide() end
            end
            function row:Show() end
            return row
        end)
        p.secondaries = {}
        for i, secondary in ipairs(Master.SECONDARY) do
            local key = secondary[1]
            p.secondaries[i] = Labelled(frame, secondary[2], W.Dropdown(frame, SecondaryChoices, CharGet(key), function(value)
                local c = Char()
                if c then c[key] = value; Changed() end
            end), secondary[2])
        end
    end

    -- recipesHTML(): recipes the account's gear plans need from this character's crafts. Where
    -- the game has read that profession window, known or not known is the game's word.
    RefreshRecipes = function(char)
        local state, names = State.Get(), ns.Scan.Names.Source(State.Get())
        local mine = {}
        for _, r in ipairs(ns.Gear.WantedRecipes(state)) do
            if ns.Gear.ProfOf(char, r.skill) then mine[#mine + 1] = r end
        end
        local crafts = {}
        for _, prof in ipairs(Legacy.AllProfs(char)) do
            for _, name in ipairs(CRAFT_NAMES) do if prof.p == name and not prof.drop then crafts[#crafts + 1] = name end end
        end
        p.recipeCount = #mine
        p.hasCrafts = #crafts > 0
        p.recipesNone:SetText(#mine == 0 and L.RECIPES_NONE:format(table.concat(crafts, L.OR)) or "")
        p.recipesCard:SetNote(#mine > 0 and L.RECIPES_NOTE:format(char.name) or "")
        ns.Util.StableSort(mine, function(a, b)
            local na, nb = Master.SKILLS[a.skill] or "", Master.SKILLS[b.skill] or ""
            if na ~= nb then return ns.Util.CompareText(na, nb) < 0 end
            return a.spell < b.spell
        end)
        local facts = Pages.Facts(char)
        for i, r in ipairs(mine) do
            local row = p.recipes:Get(i)
            row.spell = r.spell
            local prof = ns.Gear.ProfOf(char, r.skill)
            local req = tonumber((state.account.recipeSkill or {})[tostring(r.spell)]) or 0
            row.isLow = prof.skill < math.max(req, 1)
            local made = ns.GearText.Name(r.makes.type, r.makes.id, names)
            row.name:SetText(made .. (r.makes.type ~= "spell" and Kit.Color("muted", " · " .. names.Text("spell", r.spell)) or ""))
            local wanted = {}
            for _, w in ipairs(r.wanted) do
                wanted[#wanted + 1] = Kit.ClassName(w.c.cls, w.c.name) .. " " .. w.p.slot .. (w.p.k == "e" and L.ENCHANT_SUFFIX or "")
            end
            local skillName = Master.SKILLS[r.skill] or ""
            local read = facts and facts.recipes and facts.recipes[skillName]
            row.fromGame = read ~= nil
            row.note:SetText(Kit.Color("muted", L.WANTED_BY:format(skillName, table.concat(wanted, ", ")))
                .. (row.fromGame and Pages.FromGame(char, "recipes") or ""))
            row.low:SetText(Kit.Color("warn", L.SKILL_TOO_LOW:format(prof.skill .. (req > 0 and (" / " .. req) or ""))))
            row.req:Update()
            row.seg:Update()
            for _, button in ipairs(row.seg.buttons) do W.SetLocked(button, row.fromGame) end
        end
        p.recipes:HideFrom(#mine + 1)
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
        RefreshRecipes(char)
    end

    local function LayoutPage(frame, width)
        local left, editorWidth, column = p.shell:Layout(width)
        local char = p.shell.char
        local all = { p.sectionNote, p.lifetime, p.same }
        for _, region in ipairs(all) do region:SetShown(char ~= nil) end
        if not char then p.section:Hide(); p.secondaryCard:Hide(); p.recipesCard:Hide() end
        p.recipes:HideFrom(1)
        p.recipesNone:Hide()
        p.recipesFoot:Hide()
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
        local inside = column:BeginCard(p.section, editorWidth)
        fieldWidth = math.min(FIELD_WIDTH - 30, inside)
        column:Add(p.sectionNote, W.Wrap(p.sectionNote, inside))
        for _, slot in ipairs(p.slots) do
            Kit.FlowFields(column, slot.fields, inside, fieldWidth)
            W.FitCheck(slot.drop)
            column:Add(slot.drop, slot.drop:GetHeight(), 6)
            if slot.showAfter then
                Kit.FlowFields(column, slot.afterFields, inside - 20, fieldWidth, 20)
                if slot.afterWarn:IsShown() then column:Add(slot.afterWarn, W.Wrap(slot.afterWarn, inside - 20), 6, 20) end
            else
                Kit.FlowFields(column, slot.afterFields, inside, fieldWidth)
            end
        end
        if p.lifetime:GetText() ~= "" then column:Add(p.lifetime, W.Wrap(p.lifetime, inside), 10) else p.lifetime:Hide() end
        if p.same:GetText() ~= "" then column:Add(p.same, W.Wrap(p.same, inside), 8) else p.same:Hide() end
        column:EndCard(p.section)
        inside = column:BeginCard(p.secondaryCard, editorWidth)
        Kit.FlowFields(column, p.secondaries, inside, fieldWidth)
        column:EndCard(p.secondaryCard)
        if p.recipeCount > 0 or p.hasCrafts then
            inside = column:BeginCard(p.recipesCard, editorWidth)
            if p.recipeCount == 0 then
                column:Add(p.recipesNone, W.Wrap(p.recipesNone, inside))
            else
                local reqWidth = 70
                for i = 1, p.recipeCount do
                    local row = p.recipes.items[i]
                    if i > 1 then column:Add(row.line, 1, 8); row.line:SetSize(inside, 1) else row.line:Hide() end
                    local rightWidth
                    if row.isLow then
                        row.seg:Hide()
                        row.low:SetWidth(0)
                        rightWidth = math.min(200, math.ceil(row.low:GetStringWidth()))
                    else
                        row.low:Hide()
                        rightWidth = row.seg:Fit()
                    end
                    local textWidth = inside - rightWidth - reqWidth - 24
                    local top = column.y + (i > 1 and 8 or 0)
                    column.y, column.first = top, false
                    row.name:ClearAllPoints()
                    row.name:SetPoint("TOPLEFT", frame, "TOPLEFT", column.left, -top)
                    local h = W.Wrap(row.name, textWidth)
                    row.note:ClearAllPoints()
                    row.note:SetPoint("TOPLEFT", row.name, "BOTTOMLEFT", 0, -2)
                    h = h + 2 + W.Wrap(row.note, textWidth)
                    row.name:Show(); row.note:Show()
                    row.reqLabel:ClearAllPoints()
                    row.reqLabel:SetPoint("TOPLEFT", frame, "TOPLEFT", column.left + textWidth + 12, -top)
                    row.reqLabel:SetWidth(reqWidth)
                    row.reqLabel:Show()
                    row.req:ClearAllPoints()
                    row.req:SetPoint("TOPLEFT", row.reqLabel, "BOTTOMLEFT", row.req.inset, -2)
                    row.req:SetSize(reqWidth - row.req.inset * 2, Style.Line("button") + 8)
                    row.req:Show()
                    local right = row.isLow and row.low or row.seg
                    right:ClearAllPoints()
                    right:SetPoint("TOPRIGHT", frame, "TOPLEFT", column.left + inside, -top)
                    if row.isLow then W.Wrap(row.low, rightWidth) end
                    right:Show()
                    column.y = top + math.max(h, Style.Line("label") + Style.Line("button") + 10)
                end
                column:Add(p.recipesFoot, W.Wrap(p.recipesFoot, inside), 10)
            end
            column:EndCard(p.recipesCard)
        else
            p.recipesCard:Hide()
        end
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
        local row = { name = W.Text(frame, "body"), desc = W.Text(frame, "small"), line = frame:CreateTexture(nil, "BORDER") }
        row.line:SetColorTexture(1, 1, 1, .07)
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
        p.ignoredCard = Kit.Card(frame, L.SUB_LEGACY)
        p.pvp = Kit.Card(frame, L.PVP)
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
            local g = { section = Kit.Card(frame, group[2]), rows = {} }
            for _, challenge in ipairs(Master.TOGGLES[group[1]]) do table.insert(g.rows, Toggle(frame, challenge)) end
            p.groups[#p.groups + 1] = g
        end
        p.adds = Kit.Card(frame, "")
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
        p.adds:SetTitle(L.POINTS_ADDS:format(char.name))
        p.adds:SetNote(L.N_EARNED_PLANNED:format(#mine.done, Kit.Color("plan", #mine.plan)))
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

    local function LayoutRow(column, row, width, first)
        local segWidth, segHeight = row.seg:Fit()
        local textWidth = width - segWidth - 12
        local h = W.Wrap(row.name, textWidth)
        if first then
            row.line:Hide()
        else
            column:Skip(6)
            column:Add(row.line, 1, 0)
            row.line:SetSize(width, 1)
        end
        column:Add(row.name, h, first and 0 or 6)
        row.seg:Show()
        row.seg:ClearAllPoints()
        row.seg:SetPoint("TOPRIGHT", column.parent, "TOPLEFT", column.left + width, -(column.y - h))
        local d = W.Wrap(row.desc, textWidth)
        column:Add(row.desc, d, 1)
        if h + d + 1 < segHeight then column:Skip(segHeight - h - d - 1) end
    end

    local function HideAll()
        for _, card in ipairs({ p.ignoredCard, p.pvp, p.adds }) do card:Hide() end
        for _, g in ipairs(p.groups) do g.section:Hide() end
        for _, row in ipairs(Rows()) do row.name:Hide(); row.desc:Hide(); row.seg:Hide(); row.line:Hide() end
        for _, region in ipairs({ p.ignored, p.hcNote, p.addsList, p.dupNote, p.dupList }) do region:Hide() end
        for _, field in ipairs(p.ranks) do field.label:Hide(); field.control:Hide() end
    end

    local function LayoutPage(frame, width)
        local left, editorWidth, column = p.shell:Layout(width)
        local char = p.shell.char
        HideAll()
        if not char then return math.max(column.y, p.shell.pickerBottom) + 8 end
        if char.noLegacy then
            local inside = column:BeginCard(p.ignoredCard, editorWidth)
            column:Add(p.ignored, W.Wrap(p.ignored, inside))
            column:EndCard(p.ignoredCard)
            return math.max(column.y, p.shell.pickerBottom) + 8
        end
        local inside = column:BeginCard(p.pvp, editorWidth)
        if char.hc then
            column:Add(p.hcNote, W.Wrap(p.hcNote, inside))
        else
            for _, field in ipairs(p.ranks) do field.shown = true end
            Kit.FlowFields(column, p.ranks, inside, math.min(FIELD_WIDTH, inside))
            column:Skip(6)
            for i, row in ipairs(p.toggles.pvp) do LayoutRow(column, row, inside, false) end
        end
        column:EndCard(p.pvp)
        for _, g in ipairs(p.groups) do
            inside = column:BeginCard(g.section, editorWidth)
            for i, row in ipairs(g.rows) do LayoutRow(column, row, inside, i == 1) end
            column:EndCard(g.section)
        end
        inside = column:BeginCard(p.adds, editorWidth)
        column:Add(p.addsList, W.Wrap(p.addsList, inside))
        if p.hasDups then
            column:Add(p.dupNote, W.Wrap(p.dupNote, inside), 10)
            column:Add(p.dupList, W.Wrap(p.dupList, inside), 4)
        end
        column:EndCard(p.adds)
        return math.max(column.y, p.shell.pickerBottom) + 8
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

ns.Window.AddPage("character/details", DetailsPage())
ns.Window.AddPage("character/professions", ProfessionsPage())
ns.Window.AddPage("character/legacy", LegacyPage())

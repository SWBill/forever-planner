-- Game Plan -- UI/Pages/Character.lua
-- The Character tab: the raised character list on the left, and the picked character's card on
-- the right: class icon, name, current values, and Details, Professions and Legacy as tabs inside
-- it (ADDON_DESIGN.md 12, step 8d). Values the game has confirmed are locked and marked.

local _, ns = ...
local L, Master, Style, W, Kit, Layout, Pages, State = ns.L, ns.Master, ns.Style, ns.Widgets, ns.Kit, ns.Layout, ns.Pages, ns.State
local Legacy, Parts = ns.Legacy, ns.Parts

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
        -- One box for name and surname: WoW names are one word, so it splits at the first space.
        local name = W.Edit(frame, { maxLetters = 60 }, function() local c = Char(); return c and Pages.FullName(c) or "" end,
            function(text)
                local char = Char()
                if not char then return end
                local first, rest = text:match("^%s*(%S*)%s*(.-)%s*$")
                char.name = first ~= "" and first or L.UNNAMED
                char.surname = rest
                Changed()
            end)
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
            Labelled(frame, L.F_NAME, name, "name"),
            Labelled(frame, L.F_CLASS, Choice("cls", ClassChoices), "cls"),
            Labelled(frame, L.F_RACE, Choice("race", RaceChoices), "race"),
            Labelled(frame, L.F_FACTION, Choice("faction", FactionChoices), "faction"),
            Labelled(frame, L.F_SPEC1, Choice("spec1", SpecChoices)),
            Labelled(frame, L.F_SPEC2, Choice("spec2", SpecChoices)),
            Labelled(frame, L.F_LEVEL_GOAL, Number("levelGoal", function(c, n) c.levelGoal = n end)),
        }
        p.faction = p.fields[4]
        p.notesLabel = W.Text(frame, "label")
        p.notesLabel:SetText(L.F_NOTES)
        p.problem = W.Text(frame, "body")
        p.noLegacy = W.Check(frame, L.IGNORE_FOR_LEGACY, function(on) local c = Char(); if c then c.noLegacy = on; Changed() end end)
        p.noProfs = W.Check(frame, L.IGNORE_PROFESSIONS, function(on) local c = Char(); if c then c.noProfs = on; Changed() end end)
        p.notes = W.Notes(frame, CharGet("notes"), function(text)
            local c = Char()
            if c then c.notes = text; Changed() end
        end, ns.Window.Relayout)
        p.delete = W.ConfirmButton(frame, L.DELETE_CHARACTER, L.DELETE_CHARACTER_CONFIRM, function()
            local c = Char()
            if c then ns.Characters.Remove(c.id) end
        end)
    end

    local function Refresh(char)
        local race = Pages.RACE[char.race]
        p.faction.shown = char.race == "" or (race and race.faction == "Both") or false
        UpdateFields(p.fields, char)
        local problem = Pages.RaceProblem(char)
        p.problem:SetText(problem ~= "" and Kit.Color("warn", problem) or "")
        p.noLegacy:SetChecked(char.noLegacy)
        p.noProfs:SetChecked(char.noProfs)
        p.notes:Update()
    end

    local function LayoutPage(column, inside)
        Kit.FlowFields(column, p.fields, inside, math.min(FIELD_WIDTH, inside))
        if p.problem:GetText() ~= "" then column:Add(p.problem, W.Wrap(p.problem, inside), 8) else p.problem:Hide() end
        W.FitCheck(p.noLegacy)
        W.FitCheck(p.noProfs)
        column:Add(p.noLegacy, p.noLegacy:GetHeight(), 12)
        column:Add(p.noProfs, p.noProfs:GetHeight(), 4)
        column:Add(p.notesLabel, Style.Line("label"), 12)
        column:Add(p.notes, p.notes:Fit(inside), 2)
        W.FitButton(p.delete, 120)
        column:Add(p.delete, p.delete:GetHeight(), 14)
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

-- Recipes the account's gear plans want from this character's crafts (none if it ignores
-- professions).
local function MyRecipes(char)
    local mine = {}
    if char.noProfs then return mine end
    for _, r in ipairs(ns.Gear.WantedRecipes(State.Get())) do
        if ns.Gear.ProfOf(char, r.skill) then mine[#mine + 1] = r end
    end
    return mine
end

-- Professions ---------------------------------------------------------------------------------------------

local function ProfessionsPage()
    local p = {}
    local RefreshRecipes
    local function Slot(i) local c = Char(); return c and c.profs[i] end

    local function Build(frame)
        p.section = Kit.Card(frame, L.PROFESSIONS)
        p.secondaryCard = Kit.Card(frame, L.SECONDARY_PROFESSIONS)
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
        local mine = MyRecipes(char)
        local crafts = {}
        for _, prof in ipairs(Legacy.AllProfs(char)) do
            for _, name in ipairs(CRAFT_NAMES) do if prof.p == name and not prof.drop then crafts[#crafts + 1] = name end end
        end
        p.recipeCount = #mine
        p.hasCrafts = #crafts > 0 and not char.noProfs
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

    local function Refresh(char)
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

    local function LayoutPage(column, editorWidth)
        local frame = column.parent
        p.recipes:HideFrom(1)
        p.recipesNone:Hide()
        p.recipesFoot:Hide()
        for _, slot in ipairs(p.slots) do
            for _, field in ipairs(slot.afterFields) do field.shown = slot.showAfter end
            slot.afterWarn:SetShown(slot.showAfter and slot.afterWarn:GetText() ~= "")
        end
        local inside = column:BeginCard(p.section, editorWidth, 0)
        local fieldWidth = math.min(FIELD_WIDTH - 30, inside)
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
        p.ignored = W.Text(frame, "body")
        p.ignoredCard = Kit.Card(frame, L.SUB_LEGACY)
        p.pvp = Kit.Card(frame, L.PVP)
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

    local function Refresh(char, account)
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
        for _, region in ipairs({ p.ignored, p.addsList, p.dupNote, p.dupList }) do region:Hide() end
        for _, field in ipairs(p.ranks) do field.label:Hide(); field.control:Hide() end
    end

    local function LayoutPage(column, editorWidth, char)
        HideAll()
        if char.noLegacy then
            local inside = column:BeginCard(p.ignoredCard, editorWidth, 0)
            column:Add(p.ignored, W.Wrap(p.ignored, inside))
            column:EndCard(p.ignoredCard)
            return
        end
        local inside = column:BeginCard(p.pvp, editorWidth, 0)
        for _, field in ipairs(p.ranks) do field.shown = true end
        Kit.FlowFields(column, p.ranks, inside, math.min(FIELD_WIDTH, inside))
        column:Skip(6)
        for _, row in ipairs(p.toggles.pvp) do LayoutRow(column, row, inside, false) end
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
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

-- Reputation ------------------------------------------------------------------------------------------------

-- Classic standings: the lowest value of each (Hated .. Exalted), then the top of Exalted.
local STANDING_FLOOR = { -42000, -6000, -3000, 0, 3000, 9000, 21000, 42000, 42999 }
local STANDING_NAME = { "Hated", "Hostile", "Unfriendly", "Neutral", "Friendly", "Honored", "Revered", "Exalted" }
local STANDING_COLOR = { { .8, .13, .13 }, { 1, 0, 0 }, { .93, .4, .13 }, { 1, 1, 0 }, { 0, 1, 0 }, { 0, 1, .53 },
    { 0, 1, .8 }, { 0, 1, 1 } }

-- A standing's level (1-8) and how far into it: done of `need`.
local function Standing(value)
    for level = 8, 1, -1 do
        if value >= STANDING_FLOOR[level] then
            return level, value - STANDING_FLOOR[level], STANDING_FLOOR[level + 1] - STANDING_FLOOR[level]
        end
    end
    return 1, 0, STANDING_FLOOR[2] - STANDING_FLOOR[1]
end

-- The game's word for a level, or the English one.
local function StandingName(level)
    return rawget(_G, "FACTION_STANDING_LABEL" .. level) or STANDING_NAME[level]
end

-- The reputations shown for a character: by the game's heading, in the game's order.
local function Reputations(char)
    local facts = Pages.Facts(char)
    local reps = facts and facts.reps
    if not reps then return nil end
    local factions = ns.db.factions
    local byHeading, headings = {}, {}
    for id, value in pairs(reps) do
        local heading = factions.group[id] or 0
        if not byHeading[heading] then
            byHeading[heading] = {}
            headings[#headings + 1] = heading
        end
        table.insert(byHeading[heading], { id = id, value = value,
            name = factions.names[id] or ns.Locations.FACTIONS[id] or ("#" .. id), place = factions.place[id] or 9999 })
    end
    table.sort(headings, function(a, b) return (factions.heading[a] or 999) < (factions.heading[b] or 999) end)
    local out = {}
    for _, heading in ipairs(headings) do
        local list = byHeading[heading]
        table.sort(list, function(a, b) return a.place < b.place or (a.place == b.place and a.name < b.name) end)
        out[#out + 1] = { name = heading ~= 0 and factions.names[heading] or L.REP_OTHER, list = list }
    end
    return out
end

local function ReputationPage()
    local p = {}

    local function Build(frame)
        p.none = W.Text(frame, "note")
        p.none:SetText(L.REP_LOG_IN)
        p.heads = Kit.Pool(function() return Parts.SectionHead(frame) end)
        p.cards = Kit.Pool(function()
            local card = { box = Parts.Box(frame, "box"), name = W.Text(frame, "body"), standing = W.Text(frame, "small"),
                value = W.Text(frame, "small"), bar = Kit.Track(frame) }
            card.standing:SetJustifyH("RIGHT")
            card.value:SetJustifyH("RIGHT")
            function card:Hide()
                self.box:Hide()
                for _, r in ipairs({ self.name, self.standing, self.value }) do r:Hide() end
                self.bar.frame:Hide()
            end
            return card
        end)
    end

    local function Refresh(char)
        local groups = Reputations(char)
        p.groups = groups
        local nHead, nCard = 0, 0
        if groups then
            for _, group in ipairs(groups) do
                nHead = nHead + 1
                local exalted = 0
                for _, rep in ipairs(group.list) do if rep.value >= STANDING_FLOOR[8] then exalted = exalted + 1 end end
                p.heads:Get(nHead):Set(group.name, #group.list, exalted > 0 and L.N_EXALTED:format(exalted) or nil)
                group.first = nCard + 1
                for _, rep in ipairs(group.list) do
                    nCard = nCard + 1
                    local card = p.cards:Get(nCard)
                    local level, done, need = Standing(rep.value)
                    local r, g, b = unpack(STANDING_COLOR[level])
                    card.name:SetText(rep.name)
                    card.standing:SetText(StandingName(level))
                    card.standing:SetTextColor(r, g, b)
                    card.value:SetText(level < 8 and (done .. Kit.Color("muted", " / " .. need)) or "")
                    card.bar:SetFill(r * .75, g * .75, b * .75)
                    card.bar:Set(need, level < 8 and done or need, 0)
                end
                group.last = nCard
            end
        end
        p.heads:HideFrom(nHead + 1)
        p.cards:HideFrom(nCard + 1)

    end

    local function LayoutCard(frame, card, x, y, width)
        local line = Style.Line("body")
        card.standing:SetWidth(0)
        local standingWidth = math.ceil(card.standing:GetStringWidth())
        card.name:ClearAllPoints()
        card.name:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -(y + 8))
        card.name:SetWidth(width - 26 - standingWidth)
        card.name:SetWordWrap(false)
        card.name:Show()
        card.standing:ClearAllPoints()
        card.standing:SetPoint("TOPRIGHT", frame, "TOPLEFT", x + width - 10, -(y + 9))
        card.standing:Show()
        local cy = y + 8 + line + 5
        card.value:ClearAllPoints()
        card.value:SetPoint("TOPRIGHT", frame, "TOPLEFT", x + width - 10, -cy)
        card.value:Show()
        card.value:SetWidth(0)
        local valueWidth = card.value:GetText() ~= "" and math.ceil(card.value:GetStringWidth()) + 8 or 0
        card.bar.frame:ClearAllPoints()
        card.bar.frame:SetPoint("TOPLEFT", frame, "TOPLEFT", x + 10, -(cy + math.floor((Style.Line("small") - 8) / 2)))
        card.bar:Layout(width - 20 - valueWidth, 8)
        card.bar.frame:Show()
        cy = cy + Style.Line("small") + 8
        card.box:Place(x, y, width, cy - y)
        return cy - y
    end

    local function LayoutPage(column, width)
        local frame = column.parent
        if not p.groups then
            column:Add(p.none, W.Wrap(p.none, width))
            return
        end
        p.none:Hide()
        local columns = width >= 600 and 3 or width >= 380 and 2 or 1
        local gap = 8
        local cardWidth = math.floor((width - (columns - 1) * gap) / columns)
        local y = column.y
        for i, group in ipairs(p.groups) do
            if i > 1 then y = y + 14 end
            y = y + p.heads.items[i]:Layout(column.left, y, width) + 8
            local col, rowTop, rowBottom = 0, y, y
            for c = group.first, group.last do
                if col == columns then col, rowTop = 0, rowBottom + gap end
                local h = LayoutCard(frame, p.cards.items[c], column.left + col * (cardWidth + gap), rowTop, cardWidth)
                rowBottom = math.max(rowBottom, rowTop + h)
                col = col + 1
            end
            y = rowBottom
        end
        column.y, column.first = y, false
    end

    return { Build = Build, Refresh = Refresh, Layout = LayoutPage }
end

-- The page: the character list, the character's card, and its tabs ---------------------------------------

local SUBS = {
    { key = "details", label = L.SUB_DETAILS, page = DetailsPage() },
    { key = "professions", label = L.SUB_PROFESSIONS, page = ProfessionsPage() },
    { key = "legacy", label = L.SUB_LEGACY, page = LegacyPage() },
    { key = "reputation", label = L.SUB_REPUTATION, page = ReputationPage() },
}
local parts = {}

local function Build(frame)
    parts.frame = frame
    parts.list = Parts.SideList(frame, function(key)
        State.Get().sel = key
        Pages.Changed("selection")
    end)
    parts.divider = Parts.Divider(frame)
    parts.add = W.Button(frame, L.ADD_CHARACTER, function() Pages.AddChar() end)
    parts.header = Parts.Header(frame)
    parts.tabs = Parts.CardTabs(frame, function(key) Pages.SetSub("character", key) end)
    parts.none = W.Text(frame, "note")
    parts.none:SetText(L.PICK_A_CHARACTER)
    -- Each tab's controls live on a frame of their own, shown only while it's picked.
    for _, sub in ipairs(SUBS) do
        sub.frame = CreateFrame("Frame", nil, frame)
        sub.frame:SetAllPoints(frame)
        sub.page.Build(sub.frame)
    end
end

-- How many factions the game has told us about for a character, for the tab's count.
local function RepCount(char)
    local facts = Pages.Facts(char)
    if not (facts and facts.reps) then return nil end
    local n = 0
    for _ in pairs(facts.reps) do n = n + 1 end
    return n
end

local function Refresh()
    local state, account = State.Get(), Pages.Account()
    parts.list:Set(L.STAT_CHARACTERS, tostring(#state.chars), Pages.CharEntries(function(char)
        return Pages.PointsText(account, char)
    end), state.sel)
    local char = Pages.Selected()
    parts.char = char
    parts.sub = Pages.Sub("character", SUBS)
    for _, sub in ipairs(SUBS) do sub.frame:SetShown(char ~= nil and sub == parts.sub) end
    if not char then return end

    local index = 0
    for i, c in ipairs(state.chars) do if c == char then index = i end end
    local line = { (char.race ~= "" and (char.race .. " ") or "") .. char.cls }
    local faction = Pages.FactionOf(char)
    if faction ~= "" then line[#line + 1] = faction end
    line[#line + 1] = L.IN_LEVELLING_ORDER:format(index)
    local chips = { L.LEVEL_N:format(Pages.Level(char)) }
    for _, prof in ipairs({ char.profs[1], char.profs[2] }) do
        if prof.p ~= "" then chips[#chips + 1] = prof.p .. " " .. prof.skill end
    end
    parts.header:Set(Pages.CharHeader(char, table.concat(line, " · "), chips, {
        text = L.GEAR_PLANNER_N:format(Pages.ToGet(char)) .. " " .. Kit.ARROW,
        onClick = function() ns.Window.Open("gear", "planner") end }))

    local mine = Legacy.Contributions(account, char)
    parts.tabs:Set({
        { key = "details", label = L.SUB_DETAILS },
        { key = "professions", label = L.SUB_PROFESSIONS, count = #MyRecipes(char) > 0 and #MyRecipes(char) or nil },
        { key = "legacy", label = L.SUB_LEGACY, count = not char.noLegacy and (#mine.done .. (#mine.plan > 0 and (" +" .. #mine.plan) or "")) or nil },
        { key = "reputation", label = L.SUB_REPUTATION, count = RepCount(char) },
    }, parts.sub.key)
    parts.sub.page.Refresh(char, account)
end

local function LayoutPage(frame, width)
    local left, right, listBottom, dividerX, listWidth = Parts.SideLayout(parts.list, width, 8)
    W.FitButton(parts.add, listWidth)
    parts.add:ClearAllPoints()
    parts.add:SetPoint("TOPLEFT", frame, "TOPLEFT", 8, -(listBottom + 8))
    parts.add:Show()
    listBottom = listBottom + 8 + parts.add:GetHeight()
    local char = parts.char
    parts.none:SetShown(char == nil)
    local bottom
    if not char then
        parts.header:Hide()
        parts.tabs:Hide()
        parts.none:ClearAllPoints()
        parts.none:SetPoint("TOPLEFT", frame, "TOPLEFT", left, -8)
        bottom = 8 + W.Wrap(parts.none, right)
    else
        local y = 8 + parts.header:Layout(left, 8, right)
        y = y + parts.tabs:Layout(left, y, right)
        local column = Layout.Column(parts.sub.frame, left + 12, y + 12)
        parts.sub.page.Layout(column, right - 24, char)
        bottom = column.y + 12
        parts.header:Frame(left, 8, right, bottom - 8)
    end
    bottom = math.max(bottom, listBottom)
    parts.divider:Place(dividerX, 8, bottom - 8)
    return bottom + 8
end

-- Window.Open("character", sub) picks a tab.
local function Open(sub)
    if sub then ns.db.ui.sub.character = sub end
end

ns.Window.AddPage("character", { Build = Build, Refresh = Refresh, Layout = LayoutPage, Open = Open })

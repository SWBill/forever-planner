-- Game Plan -- Logic/Advisor.lua
-- The Legacy Advisor: the quickest ways to earn more Legacy points. Ports of the website's
-- levelCost, effortLabel, advSuggestions, advPrereqs, advCounts, advView and applyAdvice, checked
-- against them by the parity tests. Everything here takes the plan as an argument; only Apply
-- changes it.

local _, ns = ...
local Master, L, Util, State = ns.Master, ns.L, ns.Util, ns.State
local BY_ID = ns.Legacy.BY_ID

local Advisor = {}
ns.Advisor = Advisor

local ORDER = { q = 0, m = 1, b = 2, h = 3 }
local LEVEL_TIERS = { 25, 45, 60 }

-- JavaScript's > between two tags' order: false when either tag is unknown.
local function Harder(a, b)
    local x, y = ORDER[a], ORDER[b]
    return x ~= nil and y ~= nil and x > y
end

local function Split(id)
    local parts = {}
    for part in id:gmatch("[^:]+") do parts[#parts + 1] = part end
    return parts
end

local function CharById(state, id)
    for _, char in ipairs(state.chars) do
        if char.id == id then return char end
    end
end

-- levelCost(): rough effort to level from a to b.
function Advisor.LevelCost(from, to)
    local total = 0
    -- Bracketed as the website adds it: the order changes the last digits, and ties.
    for level = math.max(1, from), to - 1 do total = total + (0.25 + level * 0.012) end
    return total
end

-- effortLabel(): the effort tag key for an effort number.
function Advisor.EffortKey(effort)
    return effort <= 3.5 and "q" or effort <= 8 and "m" or effort <= 16 and "b" or "h"
end

-- tagOf(): the EFFORT_TAGS entry { key, name, weight } for a key, or nil.
function Advisor.Tag(key)
    for _, tag in ipairs(Master.EFFORT_TAGS) do
        if tag[1] == key then return tag end
    end
end
local Tag = Advisor.Tag

-- effortOverride(): the player's own rating for a challenge: the rating character's, else the
-- account's.
local function Override(state, id, ratingWho)
    local char = ratingWho and ratingWho ~= "any" and CharById(state, ratingWho) or nil
    return (char and char.effort and Tag(char.effort[id])) or Tag((state.account.effort or {})[id])
end

local function LevelOf(char) return math.max(char.level or 0, 1) end

-- bestForLevel(): the character cheapest to bring to `need`, with that cost; first wins a tie.
local function BestForLevel(chars, need)
    local best, bestCost = nil, 1e9
    for _, char in ipairs(chars) do
        local cost = Advisor.LevelCost(LevelOf(char), need)
        if cost < bestCost then best, bestCost = char, cost end
    end
    return best and { c = best, cost = bestCost } or nil
end

-- advPrereqs(): the challenges that must come first. Level needs are judged on the suggested
-- character: a level not reached yet means the levelling challenge that covers it.
function Advisor.Prereqs(suggestion)
    local id, parts, out, char = suggestion.id, Split(suggestion.id), {}, suggestion.c
    local function LevelsTo(need, cls)
        local level = char and LevelOf(char) or 1
        if level >= need then return end
        local tier = 60
        for _, t in ipairs(LEVEL_TIERS) do
            if t >= need then tier = t; break end
        end
        out[#out + 1] = "cls:" .. cls .. ":" .. tier
    end
    local kind = parts[1]
    if kind == "cls" then
        local level = tonumber(parts[3])
        if level == 45 then out[#out + 1] = "cls:" .. parts[2] .. ":25" end
        if level == 60 then out[#out + 1] = "cls:" .. parts[2] .. ":45" end
    elseif kind == "prof" then
        local skill = tonumber(parts[3])
        if skill == 225 then out[#out + 1] = "prof:" .. parts[2] .. ":150" end
        if skill == 300 then out[#out + 1] = "prof:" .. parts[2] .. ":225" end
        if char then LevelsTo(Master.PROF_LEVEL[skill] or 1, char.cls) end
    elseif kind == "rank" then
        local rank = tonumber(parts[2])
        for i, r in ipairs(Master.RANKS) do
            if r[1] == rank and i > 1 then out[#out + 1] = "rank:" .. Master.RANKS[i - 1][1] end
        end
        if char then LevelsTo(60, char.cls) end
    elseif kind == "foh" then
        if parts[2] == "7" then out[#out + 1] = "foh:4" end
        if parts[2] == "10" then out[#out + 1] = "foh:7" end
    elseif char then
        local need = suggestion.cat == "dng" and Master.DNG_LEVEL[id]
            or (id == "adv:explore" and 1 or (suggestion.cat == "pvp" and 20 or 60))
        LevelsTo(need, char.cls)
    end
    return out
end

-- The suggestion for one challenge, or nil. `chars` are the Who's characters, `normal` those
-- not on Hardcore.
local function Suggest(state, challenge, who, chars, normal)
    local id, parts, cat = challenge.id, Split(challenge.id), challenge.cat
    local F = string.format

    if cat == "cls" then
        local cls, level = parts[2], tonumber(parts[3])
        local best
        for _, char in ipairs(chars) do
            if char.cls == cls and (not best or LevelOf(char) > LevelOf(best)) then best = char end
        end
        if best then
            local why = best.level ~= 0 and F(L.ADV_LEVEL_TO_GO, best.name, best.level, level - best.level)
                or F(L.ADV_NOT_STARTED, best.name)
            return { id = id, c = best, effort = Advisor.LevelCost(LevelOf(best), level), why = why,
                act = { t = "level", cid = best.id, to = level } }
        elseif who == "any" then
            local races, faction = {}, state.account.faction
            for _, race in ipairs(Master.RACES) do
                local playable = false
                for _, c in ipairs(race[3]) do if c == cls then playable = true end end
                if playable and (faction == "" or race[2] == faction or race[2] == "Both") then
                    races[#races + 1] = race[1]
                end
            end
            local list = #races > 0 and F(L.ADV_NEW_CLASS_RACES, table.concat(races, L.LIST_SEPARATOR)) or ""
            return { id = id, c = nil, effort = Advisor.LevelCost(1, level) + 2,
                why = F(L.ADV_NEW_CLASS, cls, list, level), act = { t = "newchar", cls = cls, to = level } }
        end
        return nil
    end

    if cat == "prof" then
        local name, target = parts[2], tonumber(parts[3])
        local candidates, profChars = {}, {}
        for _, char in ipairs(chars) do if not char.noProfs then profChars[#profChars + 1] = char end end
        for _, char in ipairs(profChars) do
            for i, prof in ipairs(char.profs) do
                if prof.p == name then
                    candidates[#candidates + 1] = { c = char, from = prof.skill, slot = i - 1, after = false, has = true }
                elseif prof.drop and prof.after and prof.after.p == name then
                    candidates[#candidates + 1] = { c = char, from = prof.after.skill, slot = i - 1, after = true, has = true }
                end
            end
        end
        if #candidates == 0 then
            for _, char in ipairs(profChars) do
                for i, prof in ipairs(char.profs) do
                    if prof.p == "" then
                        candidates[#candidates + 1] = { c = char, from = 0, slot = i - 1, after = false, has = false }
                    elseif prof.drop and (not prof.after or prof.after.p == "") then
                        candidates[#candidates + 1] = { c = char, from = 0, slot = i - 1, after = true, has = false, replaces = prof.p }
                    end
                end
            end
        end
        local best
        for _, k in ipairs(candidates) do
            local need = Master.PROF_LEVEL[target] or 1
            local gap = math.max(0, need - LevelOf(k.c))
            k.effort = math.max(0, target - k.from) / 25 + (k.has and 0 or 1) + (target == 300 and 1.5 or 0)
                + (gap > 0 and Advisor.LevelCost(LevelOf(k.c), need) * 0.5 or 0)
            k.gap, k.need = gap, need
            if not best or k.effort < best.effort then best = k end
        end
        if not best then return nil end
        local why
        if best.has then why = F(L.ADV_PROF_AT, best.c.name, name, best.from, target - best.from)
        elseif best.after then why = F(L.ADV_PROF_AFTER, best.c.name, name, best.replaces)
        else why = F(L.ADV_PROF_FREE, best.c.name, name) end
        if best.gap > 0 then why = why .. F(L.ADV_PROF_NEEDS_LEVEL, best.need) end
        return { id = id, c = best.c, effort = best.effort, why = why,
            act = { t = "prof", cid = best.c.id, slot = best.slot, after = best.after, p = name, to = target } }
    end

    if cat == "pvp" then
        if #normal == 0 then return nil end
        -- A character's rank goal is as far as they plan to go: ranks above it are ignored for them.
        if parts[1] == "rank" then
            local rank, best = tonumber(parts[2]), nil
            for _, char in ipairs(normal) do
                if (char.rankGoal or 0) >= rank then
                    local r, br = char.rank or 0, best and (best.rank or 0)
                    if not best or r > br or (r == br and LevelOf(char) > LevelOf(best)) then best = char end
                end
            end
            if not best then return nil end
            local effort = math.max(1, Master.RANK_EFFORT[rank] - (Master.RANK_EFFORT[best.rank] or 0) * 0.6)
                + Advisor.LevelCost(LevelOf(best), 60) * 0.6
            local why = (best.rank ~= 0 and F(L.ADV_RANK_AT, best.name, best.rank) or F(L.ADV_RANK_NONE, best.name))
                .. L.ADV_RANK_WEEKLY
            return { id = id, c = best, effort = effort, why = why, act = { t = "rank", cid = best.id, to = rank } }
        end
        local field = parts[1] == "foh"
        local best = BestForLevel(normal, field and 20 or 30)
        local why = (field and F(L.ADV_FOH, parts[2]) or L.ADV_BG)
            .. (best.cost > 0.5 and F(L.ADV_HIGHER_FIRST, best.c.name) or "")
        return { id = id, c = best.c, effort = Master.FIXED_EFFORT[id] + best.cost * 0.6, why = why,
            act = { t = "tick", cid = best.c.id } }
    end

    local need = cat == "dng" and Master.DNG_LEVEL[id] or (id == "adv:explore" and 1 or 60)
    local best = BestForLevel(chars, need)
    if not best then return nil end
    local why = cat == "dng" and F(L.ADV_DUNGEON, need) or cat == "raid" and L.ADV_RAID
        or id == "adv:valth" and L.ADV_VALTHALAK or L.ADV_EXPLORE
    if best.cost > 0.5 then
        why = why .. F(L.ADV_IS_LEVEL, best.c.name, best.c.level ~= 0 and best.c.level or "—")
    end
    return { id = id, c = best.c, effort = Master.FIXED_EFFORT[id] + best.cost * 0.7, why = why,
        act = { t = "tick", cid = best.c.id } }
end

-- advSuggestions(): every unearned, unignored challenge with the best way to get it, easiest
-- first. who: "any" or a character ID; cat: "all" or a category; ratingWho: whose ratings apply
-- (defaults to who).
function Advisor.Suggestions(state, account, who, cat, ratingWho)
    if ratingWho == nil then ratingWho = who end
    local chars, normal = {}, {}
    for _, char in ipairs(state.chars) do
        if not char.noLegacy and (who == "any" or char.id == who) then
            chars[#chars + 1] = char
            if not char.hc then normal[#normal + 1] = char end
        end
    end
    local ignored = {}
    for _, char in ipairs(state.chars) do
        for key, value in pairs(char.t or {}) do
            if value == "ignore" then ignored[key] = true end
        end
    end

    local out = {}
    for _, challenge in ipairs(Master.ALL) do
        local result = account.res[challenge.id]
        if result.status ~= "done" and not ignored[challenge.id] then
            local s = Suggest(state, challenge, who, chars, normal)
            if s then
                s.cat, s.name = challenge.cat, challenge.name
                s.status, s.credit = result.status, result.credit
                out[#out + 1] = s
            end
        end
    end

    -- The player's own ratings, and what each suggestion's tag defaults to.
    local ratingChar = ratingWho ~= "any" and CharById(state, ratingWho) or nil
    local accountEffort = state.account.effort or {}
    for _, s in ipairs(out) do
        s.base = s.effort
        s.est = Advisor.EffortKey(s.base)
        s.acctTag = accountEffort[s.id] or ""
        s.charTag = ratingChar and ratingChar.effort[s.id] or ""
        local override = Override(state, s.id, ratingWho)
        if override then s.effort = override[3] + s.base / 100 end
        -- In a character's view the default is the account's rating, if any; in Any, the estimate.
        if ratingChar then
            s.levelDefault = s.acctTag ~= "" and s.acctTag or s.est
            s.custom = s.charTag
        else
            s.levelDefault = s.est
            s.custom = s.acctTag
        end
        s.cur = s.custom ~= "" and s.custom or s.levelDefault
    end

    -- A challenge can't be easier than one it needs first: lift its tag to the hardest unearned
    -- prerequisite.
    local byId, memo = {}, {}
    for _, s in ipairs(out) do byId[s.id] = s end
    local function Effective(s, seen)
        if memo[s.id] then return memo[s.id] end
        seen = seen or {}
        if seen[s.id] then return { tag = s.cur } end
        seen[s.id] = true
        local best = { tag = s.cur }
        for _, pid in ipairs(Advisor.Prereqs(s)) do
            local q = byId[pid]
            if q then
                local e = Effective(q, seen)
                if Harder(e.tag, best.tag) then
                    best = { tag = e.tag, by = (e.by and Harder(e.tag, q.cur)) and e.by or q }
                end
            end
        end
        memo[s.id] = best
        return best
    end
    for _, s in ipairs(out) do
        local e = Effective(s)
        if e.by and Harder(e.tag, s.cur) then
            s.raisedFrom, s.cur, s.raisedBy = s.cur, e.tag, e.by
            s.effort = Tag(e.tag)[3] + s.base / 100
        end
    end

    if cat ~= "all" then
        local kept = {}
        for _, s in ipairs(out) do
            if s.cat == cat then kept[#kept + 1] = s end
        end
        out = kept
    end
    return Util.StableSort(out, function(x, y)
        if x.effort ~= y.effort then return x.effort < y.effort end
        return Util.CompareText(x.name, y.name) < 0
    end)
end

-- advCounts(): how many suggestions each category has for this Who, planned or not.
function Advisor.Counts(state, account, who)
    local counts = {}
    for _, s in ipairs(Advisor.Suggestions(state, account, who, "all")) do
        counts[s.cat] = (counts[s.cat] or 0) + 1
    end
    return counts
end

-- advView(): the Advisor page's lists. open: not planned yet; planned: in the plan, judged on the
-- character they're planned on; tally: per effort tag, { n, p = planned }; next: the next reward
-- the plan doesn't reach, and gap: the planned points still needed for it.
function Advisor.View(state, account, who, cat)
    local list = Advisor.Suggestions(state, account, who, cat)
    local open, planned, per = {}, {}, {}
    for _, s in ipairs(list) do
        if s.status == "none" then open[#open + 1] = s end
    end
    for _, s in ipairs(list) do
        if s.status == "plan" then
            local c = s.credit
            if c and who == "any" then
                if not per[c.id] then
                    per[c.id] = {}
                    for _, x in ipairs(Advisor.Suggestions(state, account, c.id, cat, who)) do per[c.id][x.id] = x end
                end
                s = per[c.id][s.id] or s
            end
            planned[#planned + 1] = s
        end
    end
    Util.StableSort(planned, function(x, y) return x.effort < y.effort end)
    local tally = {}
    for _, tag in ipairs(Master.EFFORT_TAGS) do tally[tag[1]] = { n = 0, p = 0 } end
    local function Count(s)
        local key = tally[s.cur] and s.cur or s.est
        tally[key].n = tally[key].n + 1
        if s.status == "plan" then tally[key].p = tally[key].p + 1 end
    end
    for _, s in ipairs(open) do Count(s) end
    for _, s in ipairs(planned) do Count(s) end
    local nextReward
    for _, reward in ipairs(Master.REWARDS) do
        if account.proj < reward[1] then nextReward = reward; break end
    end
    return { list = list, open = open, planned = planned, tally = tally, next = nextReward,
        gap = nextReward and math.max(0, nextReward[1] - account.proj) or 0 }
end

-- applyAdvice(): adds a suggestion to the plan. Changes `state`; announcing it is the caller's.
-- Returns what was done, for the page to show, or nil if its character is gone.
function Advisor.Apply(state, s)
    local act, F = s.act, string.format
    local char = act.cid and CharById(state, act.cid) or nil
    if act.t == "newchar" then
        char = State.BlankChar()
        char.name, char.cls, char.levelGoal = F(L.ADV_NEW_NAME, act.cls), act.cls, act.to
        state.chars[#state.chars + 1] = char
        return F(L.ADV_DID_NEWCHAR, act.cls, act.to)
    end
    if not char then return nil end
    if act.t == "level" then
        char.levelGoal = math.max(char.levelGoal or 0, act.to)
        return F(L.ADV_DID_LEVEL, char.name, char.levelGoal)
    elseif act.t == "prof" then
        local prof = char.profs[act.slot + 1]
        if act.after then
            prof.after = prof.after or State.BlankAfter()
            if prof.after.p ~= act.p then prof.after = { p = act.p, skill = 0, goal = act.to }
            else prof.after.goal = math.max(prof.after.goal, act.to) end
        elseif prof.p ~= act.p then
            prof.p, prof.skill, prof.goal, prof.drop, prof.after = act.p, 0, act.to, false, State.BlankAfter()
        else
            prof.goal = math.max(prof.goal, act.to)
        end
        return F(L.ADV_DID_PROF, char.name, act.p, act.to)
    elseif act.t == "rank" then
        char.rankGoal = math.max(char.rankGoal or 0, act.to)
        return F(L.ADV_DID_RANK, char.name, char.rankGoal)
    elseif act.t == "tick" then
        char.t[s.id] = "plan"
        return F(L.ADV_DID_TICK, s.name, char.name)
    end
end

-- Parity adapters, addon side: the same as tools/parity/adapters.js, for the addon's ports.

local NS = rawget(_G, "TEST_NS")
local P = {}
rawset(_G, "PARITY", P)

local function Copy(t)
    if type(t) ~= "table" then return t end
    local out = {}
    for k, v in pairs(t) do out[k] = Copy(v) end
    return out
end
local function IdOf(c) return c and c.id or nil end
local function Ids(list)
    local out = {}
    for i, c in ipairs(list) do out[i] = c.id end
    return out
end
local function Map(list, fn)
    local out = {}
    for i, v in ipairs(list) do out[i] = fn(v) end
    return out
end
local function Plan(case)
    local state = NS.State.Normalize(Copy(case.S))
    return state, NS.Legacy.Account(state.chars)
end

function P.contributions(case)
    local state, acc = Plan(case)
    return Map(state.chars, function(c)
        local o = NS.Legacy.Contributions(acc, c)
        return { id = c.id, done = o.done, plan = o.plan,
            dup = Map(o.dup, function(d) return { id = d.id, by = IdOf(d.by) } end) }
    end)
end

function P.legacySummary(case)
    local state, acc = Plan(case)
    return NS.Legacy.Summary(acc, state.chars)
end

function P.profCoverage(case)
    local state = Plan(case)
    local cov = NS.Professions.Coverage(state.chars)
    local function Row(r)
        return { p = r.p, kept = r.kept, status = r.status, list = Map(r.list, function(o) return { c = o.c.id, x = o.x } end) }
    end
    return { craft = Map(cov.craft, Row), gather = Map(cov.gather, Row),
        secondary = Map(cov.secondary, function(s) return { key = s.key, name = s.name, max = Ids(s.max), lev = Ids(s.lev) } end) }
end

local function Suggestion(o)
    return { id = o.id, c = IdOf(o.c), effort = o.effort, why = o.why, act = o.act, cat = o.cat, name = o.name,
        status = o.status, credit = IdOf(o.credit), base = o.base, est = o.est, acctTag = o.acctTag,
        charTag = o.charTag, levelDefault = o.levelDefault, custom = o.custom, cur = o.cur,
        raisedFrom = o.raisedFrom, raisedBy = o.raisedBy and o.raisedBy.id or nil, pre = NS.Advisor.Prereqs(o) }
end

function P.advSuggestions(case)
    local state, acc = Plan(case)
    return Map(case.runs, function(r)
        return Map(NS.Advisor.Suggestions(state, acc, r.who, r.cat, r.ratingWho), Suggestion)
    end)
end

function P.advView(case)
    local state, acc = Plan(case)
    local v = NS.Advisor.View(state, acc, case.who, case.cat)
    return { counts = NS.Advisor.Counts(state, acc, case.who), list = Map(v.list, Suggestion),
        open = Map(v.open, Suggestion), planned = Map(v.planned, Suggestion), tally = v.tally, next = v.next, gap = v.gap }
end

function P.applyAdvice(case)
    local state = Plan(case)
    local said = {}
    for i, k in ipairs(case.picks) do
        local list = NS.Advisor.Suggestions(state, NS.Legacy.Account(state.chars), case.who, "all")
        if #list > 0 then
            local label = NS.Advisor.Apply(state, list[k % #list + 1])
            said[i] = label and (label .. ".") or ""
        else
            said[i] = ""
        end
    end
    return { said = said, S = state }
end

local function Group(g)
    return { stop = g.stop, items = g.items, ench = g.ench, chars = g.chars, reag = g.reag, cost = g.cost, score = g.score,
        entries = Map(g.entries, function(e) return { c = e.c.id, slot = e.p.slot, id = e.p.id } end) }
end

function P.shoppingList(case)
    local state = Plan(case)
    local L = NS.Gear.ShoppingList(state.chars, NS.Gear.Names(state))
    local all = {}
    for _, c in ipairs(L.cats) do for _, g in ipairs(c.groups) do all[#all + 1] = g end end
    return { cats = Map(L.cats, function(c) return { key = c.key, name = c.name, groups = Map(c.groups, Group) } end),
        best = Map(L.best, Group), total = L.total, totalE = L.totalE, stops = L.stops,
        bestCost = NS.Gear.SumCosts(L.best), allCost = NS.Gear.SumCosts(all) }
end

function P.crafting(case)
    local state = Plan(case)
    return {
        status = Map(case.recipes, function(r)
            local st = NS.Gear.CraftStatus(state, r[1], r[2])
            return { state = st.state, who = Ids(st.who), low = Map(st.low, function(o) return { c = o.c.id, x = o.x } end) }
        end),
        wanted = Map(NS.Gear.WantedRecipes(state), function(r)
            return { spell = r.spell, skill = r.skill, makes = r.makes, wanted = Map(r.wanted, function(w) return { c = w.c.id, id = w.p.id } end) }
        end),
    }
end

function P.parseSources(case)
    local pieces, err = NS.WowheadImport.Read(case.text)
    if pieces then return { pieces = pieces } end
    return { error = err }
end

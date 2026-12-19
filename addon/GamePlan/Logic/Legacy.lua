-- Game Plan -- Logic/Legacy.lua
-- Who has earned or planned which Legacy challenge. Ports of the website's allProfs, charStatus,
-- account, contributions and legacySummary, checked against them by the parity tests. Pure: plan
-- in, plain tables out.

local _, ns = ...
local Master = ns.Master

local Legacy = {}
ns.Legacy = Legacy

local CRAFT_NAMES, BY_ID = {}, {}
for _, craft in ipairs(Master.CRAFT) do CRAFT_NAMES[craft[1]] = true end
for _, challenge in ipairs(Master.ALL) do BY_ID[challenge.id] = challenge end
Legacy.BY_ID = BY_ID

-- allProfs(): every profession a character holds over its life: the two slots, plus the
-- replacement for any slot dropped at max level.
function Legacy.AllProfs(char)
    local out = {}
    for i, prof in ipairs(char.profs) do
        if prof.p ~= "" then
            out[#out + 1] = { p = prof.p, skill = prof.skill, goal = prof.goal, drop = prof.drop, slot = i - 1, after = false }
        end
        if prof.drop and prof.after and prof.after.p ~= "" then
            out[#out + 1] = { p = prof.after.p, skill = prof.after.skill, goal = prof.after.goal, drop = false, slot = i - 1, after = true }
        end
    end
    return out
end

-- charStatus(): challenge id -> "done" or "plan" for one character.
function Legacy.CharStatus(char)
    local status = {}
    local function Put(id, value)
        if value and status[id] ~= "done" then status[id] = value end
    end
    if char.level > 0 or char.levelGoal > 0 then
        for _, tier in ipairs(Master.LV) do
            local level = tier[1]
            Put("cls:" .. char.cls .. ":" .. level,
                char.level >= level and "done" or (char.levelGoal >= level and "plan" or nil))
        end
    end
    for _, prof in ipairs(Legacy.AllProfs(char)) do
        if CRAFT_NAMES[prof.p] then
            for _, tier in ipairs(Master.SK) do
                local skill = tier[1]
                Put("prof:" .. prof.p .. ":" .. skill,
                    prof.skill >= skill and "done" or (prof.goal >= skill and "plan" or nil))
            end
        end
    end
    if not char.hc then
        for _, rank in ipairs(Master.RANKS) do
            Put("rank:" .. rank[1], char.rank >= rank[1] and "done" or (char.rankGoal >= rank[1] and "plan" or nil))
        end
    end
    -- The website walks the ticks in their saved order; sorted here so both agree on the
    -- same plan (the result doesn't depend on the order, as Put never undoes a "done").
    local ids = {}
    for id in pairs(char.t) do ids[#ids + 1] = id end
    table.sort(ids)
    for _, id in ipairs(ids) do
        local challenge = BY_ID[id]
        local tick = char.t[id]
        if challenge and not (char.hc and challenge.cat == "pvp") and (tick == "done" or tick == "plan") then
            Put(id, tick)
        end
    end
    return status
end

-- account(): the account's totals. res[id] = { status = "done"|"plan"|"none", credit = char }.
function Legacy.Account(chars)
    local counted = {}
    for _, char in ipairs(chars) do
        if not char.noLegacy then counted[#counted + 1] = { c = char, m = Legacy.CharStatus(char) } end
    end
    local res, earned, projected = {}, 0, 0
    for _, challenge in ipairs(Master.ALL) do
        local doneBy, planBy
        for _, entry in ipairs(counted) do
            local value = entry.m[challenge.id]
            if value == "done" and not doneBy then doneBy = entry.c end
            if value == "plan" and not planBy then planBy = entry.c end
        end
        local status = doneBy and "done" or (planBy and "plan" or "none")
        res[challenge.id] = { status = status, credit = doneBy or planBy }
        if status == "done" then
            earned, projected = earned + 1, projected + 1
        elseif status == "plan" then
            projected = projected + 1
        end
    end
    return { res = res, earned = earned, proj = projected, st = counted }
end

-- contributions(): what one character brings to the account. done and plan hold the challenges
-- credited to them; dup the ones they also cover but someone else is credited with, as
-- { id, by }. Listed in the master data's order (the website lists them in the order charStatus
-- found them; the parity tests compare both in this order).
function Legacy.Contributions(account, char)
    local out, statuses = { done = {}, plan = {}, dup = {} }, {}
    for _, entry in ipairs(account.st) do
        if entry.c == char then statuses = entry.m end
    end
    for _, challenge in ipairs(Master.ALL) do
        local id, status = challenge.id, statuses[challenge.id]
        if status then
            local result = account.res[id]
            if result.credit == char then
                local list = out[status]
                list[#list + 1] = id
            else
                out.dup[#out.dup + 1] = { id = id, by = result.credit }
            end
        end
    end
    return out
end

-- legacySummary(): the Legacy page's numbers. cats: { key, name, total, earned, planned } per
-- category; spend: points each character can spend now; rewards: { pts, state, n } per reward
-- ("got"; "plan" with n still to earn; "short" with n more to plan); hc: the Hardcore pool's
-- { earned, proj }, or nil without Hardcore characters.
function Legacy.Summary(account, chars)
    local cats = {}
    for _, cat in ipairs(Master.CATS) do
        local total, earned, planned = 0, 0, 0
        for _, challenge in ipairs(Master.ALL) do
            if challenge.cat == cat.key then
                total = total + 1
                local status = account.res[challenge.id].status
                if status == "done" then earned = earned + 1
                elseif status == "plan" then planned = planned + 1 end
            end
        end
        cats[#cats + 1] = { key = cat.key, name = cat.name, total = total, earned = earned, planned = planned }
    end
    local rewards = {}
    for _, reward in ipairs(Master.REWARDS) do
        local pts = reward[1]
        if account.earned >= pts then rewards[#rewards + 1] = { pts = pts, state = "got", n = 0 }
        elseif account.proj >= pts then rewards[#rewards + 1] = { pts = pts, state = "plan", n = pts - account.earned }
        else rewards[#rewards + 1] = { pts = pts, state = "short", n = pts - account.proj } end
    end
    local hardcore = {}
    for _, char in ipairs(chars) do
        if char.hc then hardcore[#hardcore + 1] = char end
    end
    local hc
    if #hardcore > 0 then
        local pool = Legacy.Account(hardcore)
        hc = { earned = pool.earned, proj = pool.proj }
    end
    return { cats = cats, spend = math.min(account.earned, Master.SPEND_CAP), rewards = rewards, hc = hc }
end

-- Not from the website: the game's word on top of account(). A challenge the game says is done
-- counts as earned even when no character carries it (nobody who has logged in could have done
-- it), shown as done in game with no character named. `done` is { [challenge ID] = true }.
function Legacy.WithGame(account, done)
    for id in pairs(done) do
        local result = account.res[id]
        if result and result.status ~= "done" then
            if result.status ~= "plan" then account.proj = account.proj + 1 end
            account.earned = account.earned + 1
            result.status, result.credit, result.game = "done", nil, true
        end
    end
    return account
end

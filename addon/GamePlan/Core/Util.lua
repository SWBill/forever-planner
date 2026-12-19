-- Game Plan -- Core/Util.lua
-- Small helpers shared across files. A helper only goes here once two files need it.

local _, ns = ...

local Util = {}
ns.Util = Util

-- Copies every key from `defaults` that `target` lacks, into nested tables too. Values the
-- target already has are left alone, so a player's settings survive new defaults being added.
function Util.Fill(target, defaults)
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            if type(target[key]) ~= "table" then target[key] = {} end
            Util.Fill(target[key], value)
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

-- A set of handlers grouped by key (an event or a message) and owner (the module that added
-- them). Owners can drop one handler or all of theirs at once. Handlers may be added or removed
-- while a key is being delivered: additions wait for the next delivery, removals take effect at
-- once, and nothing is allocated per delivery. onFirst(key) and onLast(key) report when a key
-- gains its first handler or loses its last, so the events frame only listens to what's wanted.
function Util.NewRegistry(onFirst, onLast)
    local lists = {}       -- key -> { { owner = , fn = , gone = }, ... }
    local depth = 0        -- how many deliveries are running (they can nest)
    local dirty = {}       -- keys with removed entries still to be cleared out

    local function Compact(key)
        local list = lists[key]
        if not list then return end
        local n = 0
        for i = 1, #list do
            local entry = list[i]
            if not entry.gone then n = n + 1; list[n] = entry end
        end
        for i = #list, n + 1, -1 do list[i] = nil end
        if n == 0 then
            lists[key] = nil
            if onLast then onLast(key) end
        end
    end

    local registry = {}

    function registry.Add(owner, key, fn)
        local list = lists[key]
        if not list then
            list = {}
            lists[key] = list
            if onFirst then onFirst(key) end
        end
        for i = 1, #list do
            local entry = list[i]
            if entry.owner == owner and not entry.gone then entry.fn = fn; return end
        end
        list[#list + 1] = { owner = owner, fn = fn }
    end

    function registry.Remove(owner, key)
        local list = lists[key]
        if not list then return end
        for i = 1, #list do
            local entry = list[i]
            if entry.owner == owner and not entry.gone then
                entry.gone = true
                if depth == 0 then Compact(key) else dirty[key] = true end
                return
            end
        end
    end

    function registry.RemoveOwner(owner)
        local keys = {}
        for key in pairs(lists) do keys[#keys + 1] = key end
        for i = 1, #keys do registry.Remove(owner, keys[i]) end
    end

    function registry.Has(key)
        return lists[key] ~= nil
    end

    function registry.Deliver(key, ...)
        local list = lists[key]
        if not list then return end
        depth = depth + 1
        for i = 1, #list do     -- the length is fixed here, so additions wait for next time
            local entry = list[i]
            if not entry.gone then ns.SafeCall(entry.fn, key, ...) end
        end
        depth = depth - 1
        if depth == 0 and next(dirty) then
            for dirtyKey in pairs(dirty) do dirty[dirtyKey] = nil; Compact(dirtyKey) end
        end
    end

    return registry
end

-- A value from the game, or nil if the game is hiding it. Newer clients can return "secret"
-- values (mostly in combat) that can't be stored or compared; an unknown keeps the last good one.
function Util.Plain(value)
    local isSecret = rawget(_G, "issecretvalue")
    if isSecret and isSecret(value) then return nil end
    return value
end

-- Wraps fn so that however many times it's asked for within `seconds`, it runs once, at the end.
-- For bursts of events (a stack of bag updates, a profession list filling in).
function Util.Coalesce(seconds, fn)
    local pending = false
    return function()
        if pending then return end
        pending = true
        C_Timer.After(seconds, function()
            pending = false
            fn()
        end)
    end
end

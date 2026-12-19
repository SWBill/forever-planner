-- Game Plan -- Scan/Legacy.lua
-- The account's Legacy challenges and points, read from the game (ADDON_DESIGN.md 6.2). A
-- challenge is an achievement worth Legacy points; completion is one state for the whole
-- Battle.net account. The achievements are found once per game build by walking every category,
-- as Blizzard's own Legacy window does; after that only those achievements are read.

local _, ns = ...
local Master, Plain = ns.Master, ns.Util.Plain

ns.Scan = ns.Scan or {}
local LegacyScan = {}
ns.Scan.Legacy = LegacyScan

local POINTS_CURRENCY = 4225     -- Legacy Points
local LEGACY_TRACK = 2802        -- its renown level is the points earned

-- Our challenge for an achievement: by the ID once confirmed in the master data, else by the
-- achievement's name or description (the website's wording comes from the game's).
local byName, byText = {}, {}
for _, challenge in ipairs(Master.ALL) do
    byName[strlower(challenge.name)] = challenge.id
    byText[strlower(challenge.desc)] = challenge.id
end

local function Match(achievement, name, description)
    return Master.ACHIEVEMENTS[achievement]     -- the build script writes number keys
        or (name and byName[strlower(name)])
        or (description and byText[strlower(description)])
end

local function Build()
    local _, build = GetBuildInfo()
    return build
end

-- Walks every achievement category for the ones worth Legacy points. Returns false if the game
-- isn't ready to list them yet, so it's tried again next time.
function LegacyScan.Discover(legacy)
    local ids, unmatched, found = {}, {}, 0
    for _, category in ipairs(GetCategoryList()) do
        for i = 1, GetCategoryNumAchievements(category, true) or 0 do
            local id, name, _, _, _, _, _, description = GetAchievementInfo(category, i)
            id = Plain(id)
            if id and (Plain(C_Traits.GetTraitCurrencyForAchievement(POINTS_CURRENCY, id)) or 0) > 0 then
                found = found + 1
                local challenge = Match(id, Plain(name), Plain(description))
                ids[id] = challenge or false
                if not challenge then unmatched[id] = Plain(name) or "?" end
            end
        end
    end
    if found == 0 then return false end
    legacy.ids, legacy.unmatched, legacy.build = ids, unmatched, Build()
    return true
end

-- Updates `legacy` (saved data) with what's completed and the points, and returns the set of
-- completed challenge IDs. A challenge seen done is never read again.
function LegacyScan.Read(legacy)
    if legacy.build ~= Build() or not next(legacy.ids) then
        if not LegacyScan.Discover(legacy) then return legacy.done end
    end
    for id, challenge in pairs(legacy.ids) do
        if challenge and not legacy.done[challenge] then
            local _, _, _, completed = GetAchievementInfo(id)
            if Plain(completed) then legacy.done[challenge] = true end
        end
    end
    -- Points are never spent or lost, so a lower read (0 while the game is loading) is ignored.
    local points = Plain(C_MajorFactions.GetCurrentRenownLevel(LEGACY_TRACK))
    if points and points > (legacy.points or 0) then legacy.points = points end
    local max = Plain(C_Traits.GetMaxAvailableTraitCurrency(POINTS_CURRENCY, false))
    if max and max > 0 then legacy.max = max end
    return legacy.done
end

-- Whether an achievement is one of the Legacy challenges, for the "achievement earned" event.
function LegacyScan.IsChallenge(legacy, achievement)
    return legacy.ids[achievement] ~= nil
end

-- Hidden: what the walk found, so challenges the name match missed can be added to the master
-- data's ACHIEVEMENTS table.
ns.Bus.On("LegacyScan", ns.MSG.READY, function()
    ns.Slash.Add("legacy", function()
        local legacy = ns.db.legacy
        local found, matched = 0, 0
        for _, challenge in pairs(legacy.ids) do
            found = found + 1
            if challenge then matched = matched + 1 end
        end
        ns.Print(ns.L.LEGACY_FOUND:format(found, matched))
        for id, name in pairs(legacy.unmatched) do print("  " .. id .. "  " .. name) end
    end)
end)

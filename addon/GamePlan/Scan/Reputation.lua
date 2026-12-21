-- Game Plan -- Scan/Reputation.lua
-- The logged-in character's reputations, read from the game. Each faction's standing goes in
-- the character's facts (reps = { [factionID] = standing }); the game's names for factions and
-- the heading each one is listed under (Horde, Steamwheedle Cartel, Other...) are kept for the
-- whole account, as the game shows them the same on every character.
--
-- The visible list gives the headings and the order. A faction under a heading folded shut isn't
-- in that list, so the shipped factions and any this character had before are also read by ID,
-- which the game answers whether or not the heading is open. Headings are never opened or shut
-- here: that would change the player's own Reputation window.

local _, ns = ...

ns.Scan = ns.Scan or {}
local RepScan = {}
ns.Scan.Reputation = RepScan

-- Reads the reputations into `known` (the character's reps, kept between reads) and the
-- account's `factions` = { names, group, heading, place }. Returns false if the game can't answer.
function RepScan.Read(known, factions)
    local api = rawget(_G, "C_Reputation")
    if not (api and api.GetNumFactions and api.GetFactionDataByIndex) then return false end
    local seen = {}
    local function Record(data)
        local id, standing = data.factionID, data.currentStanding
        if type(id) ~= "number" or id == 0 or type(standing) ~= "number" then return end
        known[id] = standing
        if type(data.name) == "string" and data.name ~= "" then factions.names[id] = data.name end
        seen[id] = true
    end

    local inactive = rawget(_G, "FACTION_INACTIVE")
    local heading, place, headings = nil, 0, 0
    for i = 1, api.GetNumFactions() do
        local data = api.GetFactionDataByIndex(i)
        if data and type(data.factionID) == "number" then
            if data.isHeader and not data.isChild then
                -- The Inactive heading files nothing: those factions keep their real heading.
                if data.name == inactive then
                    heading = false
                else
                    heading = data.factionID
                    headings = headings + 1
                    factions.names[heading] = data.name
                    factions.heading[heading] = headings
                end
            end
            if not data.isHeader or data.isHeaderWithRep then
                Record(data)
                place = place + 1
                if heading then
                    factions.group[data.factionID] = heading
                    factions.place[data.factionID] = place
                end
            end
        end
    end

    -- Factions out of sight under a folded heading, by ID.
    if api.GetFactionDataByID then
        local ids = {}
        for id in pairs(ns.Locations.FACTIONS) do ids[id] = true end
        for id in pairs(known) do ids[id] = true end
        for id in pairs(ids) do
            if not seen[id] then
                local data = api.GetFactionDataByID(id)
                if data then Record(data) end
            end
        end
    end
    return true
end

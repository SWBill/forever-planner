-- Game Plan -- UI/Nudge.lua
-- Entering a dungeon or raid, one line in chat says what the logged-in character's active gear
-- list still wants there, by wing, with a link to the shopping list (ADDON_DESIGN.md 12, step
-- 8e). Once per visit; nothing when nothing's needed; a Settings tick box turns it off.

local _, ns = ...
local L, State = ns.L, ns.State

local LINK = "addon:GamePlan:shop"
local lastVisit          -- the instance this was said for, so moving between its zones says nothing
local lastCat = "dng"

-- Our zone for the instance the game says we're in, matched by name (the game's, or ours).
local function ZoneOf(name)
    for _, inst in ipairs(ns.Locations.INSTANCES) do
        local zone = inst.zone
        local ours = ns.Master.ZONES[zone]
        if ns.Scan.Names.Area(zone) == name or (ours and ours[1] == name) then return zone end
    end
end

local function Me()
    local guid = UnitGUID("player")
    for _, char in ipairs(State.Get().chars) do
        if char.gp and char.gp.guid == guid then return char end
    end
end

local function Check()
    if not ns.db.notify.dungeons then return end
    local inInstance, kind = IsInInstance()
    if not inInstance or (kind ~= "party" and kind ~= "raid") then lastVisit = nil; return end
    local name, _, _, _, _, _, _, instanceID = GetInstanceInfo()
    if instanceID == lastVisit then return end
    lastVisit = instanceID
    local zone, me = ZoneOf(name), Me()
    if not (zone and me) then return end
    local data = ns.GearShop.Sections({ me }, ns.Scan.Names.Source(State.Get()), {})
    local total, parts = 0, {}
    for _, section in ipairs(data.sections) do
        for _, card in ipairs(section.cards) do
            if card.zone == zone and card.count > 0 then
                total = total + card.count
                lastCat = section.key
                if card.wing and card.wing ~= "" then
                    parts[#parts + 1] = (card.wing == "*" and L.ANY_WING_SHORT or card.wing) .. " " .. card.count
                end
            end
        end
    end
    if total == 0 then return end
    ns.Print(L.NUDGE:format(me.name, total, total == 1 and L.PIECE or L.PIECES)
        .. (#parts > 1 and (" (" .. table.concat(parts, ", ") .. ")") or "")
        .. " |cff71d5ff|H" .. LINK .. "|h[" .. L.SUB_SHOPPING .. "]|h|r")
end

-- The link opens the character's shopping list on the section that has the instance.
local owner = {}
if EventRegistry and EventRegistry.RegisterCallback then
    EventRegistry:RegisterCallback("SetItemRef", function(_, link)
        if link ~= LINK then return end
        local me = Me()
        if me then State.Get().sel = me.id end
        ns.db.ui.sub.shopping = lastCat
        ns.Window.Open("gear", "shopping")
    end, owner)
end

ns.Events.On("Nudge", "PLAYER_ENTERING_WORLD", function() C_Timer.After(2, Check) end)
ns.Events.On("Nudge", "ZONE_CHANGED_NEW_AREA", function() C_Timer.After(2, Check) end)

-- Game Plan -- Model/GearLists.lua
-- A character's gear lists (ADDON_DESIGN.md 12, step 8e): the active one is `char.gear` and feeds
-- the shopping list; the others are in `char.gearLists`, planned ahead (pre-BiS now, phase 1 raid
-- gear next). A list is numbered 0 for the active one and 1..n for the others.

local _, ns = ...
local State = ns.State

local GearLists = {}
ns.GearLists = GearLists

-- List n of a character (0: the active one), or nil.
function GearLists.Get(char, n)
    if n == 0 then return char.gear end
    return char.gearLists[n]
end

function GearLists.Count(char)
    return 1 + #char.gearLists
end

-- Adds an empty list named `name`; returns its number.
function GearLists.New(char, name)
    local list = State.BlankGear()
    list.name = name
    table.insert(char.gearLists, list)
    return #char.gearLists
end

-- Makes list n the active one; the one that was active takes its place among the others.
function GearLists.MakeActive(char, n)
    if n == 0 or not char.gearLists[n] then return end
    char.gear, char.gearLists[n] = char.gearLists[n], char.gear
end

-- Deletes list n. Deleting the active list makes the first other list active. The only list
-- can't be deleted. Returns false if nothing was deleted.
function GearLists.Delete(char, n)
    if #char.gearLists == 0 or not GearLists.Get(char, n) then return false end
    if n == 0 then
        char.gear = table.remove(char.gearLists, 1)
    else
        table.remove(char.gearLists, n)
    end
    return true
end

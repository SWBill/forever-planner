-- Game Plan -- Logic/Professions.lua
-- Who takes each profession across the account. Port of the website's profCoverage, checked
-- against it by the parity tests. Pure: characters in, plain tables out.

local _, ns = ...
local Master, AllProfs = ns.Master, ns.Legacy.AllProfs

local Professions = {}
ns.Professions = Professions

-- Every character holding profession `name`, as { c = character, x = allProfs entry }.
local function Who(chars, name)
    local list = {}
    for _, char in ipairs(chars) do
        for _, prof in ipairs(AllProfs(char)) do
            if prof.p == name then list[#list + 1] = { c = char, x = prof } end
        end
    end
    return list
end

-- status: "covered" (one character keeps a craft at max level), "kept" (more than one does; for
-- gathering, any), "alldrop" (everyone who has it swaps it at max level) or "nobody".
local function Row(chars, name, isCraft)
    local list, kept = Who(chars, name), 0
    for _, holder in ipairs(list) do
        if not holder.x.drop then kept = kept + 1 end
    end
    local status
    if kept > 0 then status = (isCraft and kept == 1) and "covered" or "kept"
    else status = #list > 0 and "alldrop" or "nobody" end
    return { p = name, list = list, kept = kept, status = status }
end

-- { craft = rows, gather = rows, secondary = { key, name, max = characters, lev = characters } }
function Professions.Coverage(all)
    -- Characters set to Ignore professions don't count.
    local chars = {}
    for _, char in ipairs(all) do if not char.noProfs then chars[#chars + 1] = char end end
    local out = { craft = {}, gather = {}, secondary = {} }
    for _, craft in ipairs(Master.CRAFT) do out.craft[#out.craft + 1] = Row(chars, craft[1], true) end
    for _, name in ipairs(Master.GATHER) do out.gather[#out.gather + 1] = Row(chars, name, false) end
    for _, secondary in ipairs(Master.SECONDARY) do
        local key, max, lev = secondary[1], {}, {}
        for _, char in ipairs(chars) do
            if char[key] == "Max" then max[#max + 1] = char
            elseif char[key] == "Levelling" then lev[#lev + 1] = char end
        end
        out.secondary[#out.secondary + 1] = { key = key, name = secondary[2], max = max, lev = lev }
    end
    return out
end

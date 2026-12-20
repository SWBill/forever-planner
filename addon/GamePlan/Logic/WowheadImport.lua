-- Game Plan -- Logic/WowheadImport.lua
-- Reads Wowhead's Sources export (forum markup) into gear pieces. Port of the website's
-- parseSources and parseSource, checked against them by the parity tests on the owner's nine
-- pre-BiS lists. Pure: text in, pieces out.
--
-- JavaScript's case-insensitive patterns become matches on a lower-case copy of the text; numbers
-- read the same either way, and the one word kept as written (a reputation standing) is taken
-- from the original at the same place.

local _, ns = ...
local L = ns.L

local Import = {}
ns.WowheadImport = Import

local function Trim(s) return (s:match("^%s*(.-)%s*$")) end

-- The first place `plain` (lower case) appears in `low` from `from`, or nil.
local function Find(low, plain, from) return low:find(plain, from or 1, true) end

-- [money currency=ID,amount] first, else [money=copper]; nil if neither.
local function CostOf(text)
    local low = text:lower()
    local cur, amt = low:match("%[money currency=(%d+),(%d+)%]")
    if cur then return { cur = tonumber(cur), amt = tonumber(amt) } end
    local copper = low:match("%[money=(%d+)%]")
    return copper and { copper = tonumber(copper) } or nil
end

local STANDINGS = { "friendly", "honored", "revered", "exalted" }

-- parseSource(): one source cell. A cell can hold several lines: further sources, a
-- "Vendor: [money=…]" price, or a note such as "Black Market". The first source line with its
-- own price is read (else the first), with a separate price line as its cost.
function Import.ParseSource(cell)
    local raw = cell
    local lines, priced, sources = {}, nil, {}
    for line in (cell .. "\n"):gmatch("(.-)\r?\n") do
        line = Trim(line)
        if line ~= "" then lines[#lines + 1] = line end
    end
    for _, line in ipairs(lines) do
        if line:lower():match("^vendor:") then priced = priced or line else sources[#sources + 1] = line end
    end
    local s = sources[1] or ""
    for _, line in ipairs(sources) do
        if Find(line:lower(), "[money") then s = line; break end
    end
    local low = s:lower()
    local cost = CostOf(s) or (priced and CostOf(priced)) or nil

    local npc = low:match("^%[npc=(%d+)%]")
    if npc then
        local zone = low:match("^%[npc=%d+%]%s*%(%[zone=(%d+)%]%)")
        return { t = cost and "vendor" or "drop", npc = tonumber(npc), zone = zone and tonumber(zone) or 0, cost = cost, raw = raw }
    end

    local spell, skill = low:match("^%[spell=(%d+)%]%s*%(%[skill=(%d+)%]%)")
    if spell then
        local reag = {}
        local close = s:find(")", 1, true)
        local tail = close and s:sub(close + 1):lower() or ""
        local from = 1
        while true do
            local a, b, item = tail:find("%[item=(%d+)%]", from)
            if not a then break end
            local count = tail:match("^%s*x(%d+)", b + 1)
            reag[#reag + 1] = { tonumber(item), count and tonumber(count) or 1 }
            from = b + 1
        end
        return { t = "craft", spell = tonumber(spell), skill = tonumber(skill), reag = reag, raw = raw }
    end

    local zoneDrop = low:match("zone drop%s*%(%[zone=(%d+)%]%)")
    if zoneDrop then return { t = "zonedrop", zone = tonumber(zoneDrop), raw = raw } end

    local quest = low:match("^%[quest=(%d+)%]")
    if quest then
        local zone = low:match("^%[quest=%d+%]%s*%(%[zone=(%d+)%]%)")
        return { t = "quest", quest = tonumber(quest), zone = zone and tonumber(zone) or 0, cost = cost, raw = raw }
    end

    -- A token: an item handed in at a vendor, usually with a gold price on the next line.
    local token = low:match("^%[item=(%d+)%]")
    if token then return { t = "token", item = tonumber(token), cost = cost, raw = raw } end

    local faction = low:match("%[faction=(%d+)%]")
    if faction then
        local at, len
        for _, word in ipairs(STANDINGS) do
            local p = Find(low, word)
            if p and (not at or p < at) then at, len = p, #word end
        end
        return { t = "rep", faction = tonumber(faction), standing = at and s:sub(at, at + len - 1) or "", cost = cost, raw = raw }
    end

    -- "Quest ([zone=…])": a quest Wowhead gives no ID for. \b in the website's pattern: the word
    -- ends there.
    if low:match("^quest") and not low:match("^quest[%w_]") then
        local zone = low:match("^quest%s*%(%[zone=(%d+)%]%)")
        return { t = "quest", quest = 0, zone = zone and tonumber(zone) or 0, cost = cost, raw = raw }
    end

    if low == "drop" or low:match("^world%s+drop$") then return { t = "worlddrop", raw = raw } end

    local zone = low:match("%[zone=(%d+)%]")
    if zone then return { t = "zonedrop", zone = tonumber(zone), raw = raw } end
    return { t = "other", raw = raw }
end

-- The next [tab name=…] or [tr…]…[/tr] at or after `from`: kind, start, end, and the tab's name.
-- As the website's split: whichever starts first; a [tr…] with no [/tr] after it isn't one.
local function NextToken(text, low, from)
    local best
    local tabAt = Find(low, "[tab name=", from)
    if tabAt then
        local close = Find(low, "]", tabAt)
        if close then best = { "tab", tabAt, close, text:sub(tabAt + 10, close - 1) } end
    end
    local search = from
    while true do
        local trAt = Find(low, "[tr", search)
        if not trAt or (best and trAt > best[2]) then break end
        local close = Find(low, "]", trAt)
        local finish = close and Find(low, "[/tr]", close + 1)
        if finish then
            if not best or trAt < best[2] then best = { "tr", trAt, finish + 4 } end
            break
        end
        search = trAt + 1
    end
    return best
end

-- parseSources(): every gear and enchant row. Returns the pieces, or nil and why.
-- As the website splits the text around tabs and complete rows, text left between them that
-- starts with "[tr" (a last row with no [/tr]) is read as a row too.
function Import.Read(text)
    text = tostring(text or "")
    local low = text:lower()
    if not Find(low, "[tr]") then return nil, L.WH_NOT_EXPORT end
    local pieces, section = {}, "g"

    local function Row(row)
        local rowLow = row:lower()
        if rowLow:sub(1, 3) ~= "[tr" then return end
        local cells, at = {}, 1
        while true do
            local a = Find(rowLow, "[td]", at)
            local b = a and Find(rowLow, "[/td]", a + 4)
            if not b then break end
            cells[#cells + 1] = Trim(row:sub(a + 4, b - 1))
            at = b + 5
        end
        if #cells < 3 then return end
        if cells[1]:lower() == "slot" then
            if cells[2]:lower():find("enchant", 1, true) then section = "e" end
            return
        end
        local nameLow = cells[2]:lower()
        local itemAt, _, itemId = nameLow:find("%[item=(%d+)%]")
        local spellAt, _, spellId = nameLow:find("%[spell=(%d+)%]")
        local idType, id
        if itemAt and (not spellAt or itemAt < spellAt) then idType, id = "item", itemId
        elseif spellAt then idType, id = "spell", spellId end
        if id then
            pieces[#pieces + 1] = { k = section, slot = cells[1], idType = idType, id = tonumber(id),
                src = Import.ParseSource(cells[3]), have = false }
        end
    end

    local from = 1
    while true do
        local token = NextToken(text, low, from)
        Row(text:sub(from, token and token[2] - 1 or #text))     -- what's left between tokens
        if not token then break end
        from = token[3] + 1
        if token[1] == "tab" then
            section = token[4]:lower():find("enchant", 1, true) and "e" or "g"
        else
            Row(text:sub(token[2], token[3]))
        end
    end
    if #pieces == 0 then return nil, L.WH_NO_ROWS end
    return pieces
end

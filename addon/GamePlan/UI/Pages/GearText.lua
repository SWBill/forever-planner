-- Game Plan -- UI/Pages/GearText.lua
-- How gear pieces and their sources read on the Gear and Character pages: the website's
-- moneyText, srcHTML, srcBrief and craft labels, as text with the game's own names and colours.

local _, ns = ...
local L, Master, Kit = ns.L, ns.Master, ns.Kit

local Text = {}
ns.GearText = Text

local SPELL_COLOR = "71d5ff"

-- moneyText(): "12g 5s", or "75 × Badge of Honor" for a currency.
function Text.Money(cost, names)
    if not cost then return "" end
    if cost.cur and cost.cur ~= 0 then return cost.amt .. " × " .. names.Text("currency", cost.cur) end
    local coin = rawget(_G, "GetCoinTextureString")
    if coin then
        local ok, text = pcall(coin, cost.copper)
        if ok and text then return text end
    end
    local copper = cost.copper
    local g, s, c = math.floor(copper / 10000), math.floor(copper % 10000 / 100), copper % 100
    local parts = {}
    if g > 0 then parts[#parts + 1] = g .. "g" end
    if s > 0 then parts[#parts + 1] = s .. "s" end
    if c > 0 then parts[#parts + 1] = c .. "c" end
    return #parts > 0 and table.concat(parts, " ") or "0c"
end

-- A piece's name in its quality colour (an item) or the spell colour (an enchant).
function Text.Name(idType, id, names)
    local name = names.Text(idType, id)
    if idType == "spell" then return Kit.Color(SPELL_COLOR, name) end
    local color = ns.Scan.Names.ItemColor(id)
    return color and Kit.Color(color, name) or name
end

-- Fills a tooltip with the game's own for this item or spell.
function Text.Tooltip(idType, id)
    return function(tooltip)
        if idType == "spell" then tooltip:SetSpellByID(id) else tooltip:SetItemByID(id) end
    end
end

local function Zone(src, names)
    return (src.zone and src.zone ~= 0) and Kit.Color("muted", " · " .. names.Zone(src.zone).name) or ""
end

local function Strip(raw)
    local text = tostring(raw or ""):gsub("%[/?[%a]+=?[^%]]*%]", ""):gsub("^%s+", ""):gsub("%s+$", "")
    return text ~= "" and text or L.SRC_UNKNOWN
end

-- bossHTML(): a drop's boss, by NPC or, where it has no known NPC ID, by name.
function Text.Boss(src, names)
    if src.npc and src.npc ~= 0 then return names.Text("npc", src.npc) end
    return src.boss or L.SRC_UNKNOWN_BOSS
end

-- srcHTML(): where a piece comes from, in full.
function Text.Where(src, names)
    local t = src.t
    if t == "drop" then return Text.Boss(src, names) .. Zone(src, names) end
    if t == "vendor" then return L.SRC_VENDOR:format(names.Text("npc", src.npc)) .. Zone(src, names) .. " · " .. Text.Money(src.cost, names) end
    if t == "craft" then
        return (Master.SKILLS[src.skill] or ("Skill " .. src.skill))
            .. ((src.spell or 0) ~= 0 and (" · " .. Text.Name("spell", src.spell, names)) or "")
    end
    if t == "zonedrop" then return L.SRC_ZONE_DROP:format(src.zone and src.zone ~= 0 and names.Zone(src.zone).name or "") end
    if t == "quest" then
        return (src.quest ~= 0 and L.SRC_QUEST:format(names.Text("quest", src.quest)) or L.SRC_QUEST_ANY) .. Zone(src, names)
            .. (src.cost and (" · " .. Text.Money(src.cost, names)) or "")
    end
    if t == "rep" then
        return names.Text("faction", src.faction) .. (src.standing ~= "" and (" · " .. src.standing) or "")
            .. (src.cost and (" · " .. Text.Money(src.cost, names)) or "")
    end
    if t == "token" then return L.SRC_TOKEN:format(Text.Name("item", src.item, names)) .. (src.cost and (" · " .. Text.Money(src.cost, names)) or "") end
    if t == "worlddrop" then return L.SRC_WORLD_DROP end
    return Strip(src.raw)
end

-- srcBrief(): the short form, under a stop that already says where.
function Text.Brief(src, names)
    local t = src.t
    if t == "drop" then return Text.Boss(src, names) end
    if t == "vendor" then return Text.Money(src.cost, names) end
    if t == "zonedrop" then return L.SRC_ZONE_DROP_SHORT end
    if t == "quest" then return src.quest ~= 0 and L.SRC_QUEST_SHORT:format(names.Text("quest", src.quest)) or L.SRC_QUEST_SHORT_ANY end
    if t == "rep" then return src.standing .. (src.cost and (" · " .. Text.Money(src.cost, names)) or "") end
    if t == "token" then return Text.Name("item", src.item, names) .. (src.cost and (" · " .. Text.Money(src.cost, names)) or "") end
    if t == "worlddrop" then return L.SRC_WORLD_DROP_SHORT end
    return Text.Where(src, names)
end

-- craftLabelHTML(): who can make a crafted piece.
function Text.Crafter(state, src)
    if src.t ~= "craft" then return "" end
    local status = ns.Gear.CraftStatus(state, src.spell, src.skill)
    local list = {}
    for _, char in ipairs(status.who) do list[#list + 1] = Kit.ClassName(char.cls, char.name) end
    if status.state == "known" then return Kit.Color("done", L.CRAFT_KNOWN:format(table.concat(list, ", "))) end
    if status.state == "could" then return Kit.Color("plan", L.CRAFT_COULD:format(table.concat(list, ", "))) end
    return Kit.Color("warn", L.CRAFT_NONE)
end

-- countText(): "3 items + 2 enchants".
function Text.Count(group)
    local parts = {}
    if group.items > 0 then parts[#parts + 1] = (group.items == 1 and L.N_ITEM or L.N_ITEMS):format(group.items) end
    if group.ench > 0 then parts[#parts + 1] = (group.ench == 1 and L.N_ENCHANT or L.N_ENCHANTS):format(group.ench) end
    return table.concat(parts, " + ")
end

-- A cost table ({ gold = copper, c3469 = 75 }) as one line, currencies first by id, then gold.
function Text.Costs(costs, names)
    local keys = {}
    for key in pairs(costs) do keys[#keys + 1] = key end
    table.sort(keys)
    local parts = {}
    for _, key in ipairs(keys) do
        if key == "gold" then parts[#parts + 1] = Text.Money({ copper = costs[key] }, names)
        else parts[#parts + 1] = costs[key] .. " × " .. names.Text("currency", tonumber(key:sub(2))) end
    end
    return table.concat(parts, " + ")
end

local SLOT_ORDER = {}
for i, slot in ipairs(Master.GEAR_SLOTS) do SLOT_ORDER[slot] = i end

-- Sorts pieces (or { p = piece } entries) by the website's slot order. A slot the website doesn't
-- list (Quiver, Ammo) comes first, as its indexOf gives -1.
function Text.BySlot(list, get)
    get = get or function(x) return x end
    ns.Util.StableSort(list, function(a, b)
        return (SLOT_ORDER[get(a).slot] or 0) < (SLOT_ORDER[get(b).slot] or 0)
    end)
    return list
end

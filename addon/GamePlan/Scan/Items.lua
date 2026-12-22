-- Game Plan -- Scan/Items.lua
-- What the logged-in character carries, wears and banks, as item ID -> counts. Reads only.
-- Copies that aren't soulbound are also counted on their own (`bagsFree`, `bankFree`): those are
-- the ones another character could be sent.
-- The bank can only be read while it's open, so bags and bank are read separately and each
-- read keeps the other's counts.

local _, ns = ...
local Plain = ns.Util.Plain

ns.Scan = ns.Scan or {}
local ItemsScan = {}
ns.Scan.Items = ItemsScan

-- Containers this client has; Forever's bank is character bank tabs.
local BAGS, BANK = {}, {}
for _, name in ipairs({ "Backpack", "Bag_1", "Bag_2", "Bag_3", "Bag_4", "ReagentBag", "Keyring" }) do
    if Enum.BagIndex[name] then BAGS[#BAGS + 1] = Enum.BagIndex[name] end
end
for i = 1, 9 do
    local tab = Enum.BagIndex["CharacterBankTab_" .. i]
    if tab then BANK[#BANK + 1] = tab end
end

-- Counts of each item in some containers: { [item ID] = count } and the same for copies that
-- aren't soulbound, or nil if any slot couldn't be read (a secret value), so a partial read never
-- replaces a good one.
-- Also nil if the containers have no slots at all: the game isn't showing them (before the bags
-- load, after the bank closes, during logout).
local function ReadContainers(containers, counts, free)
    local slots = 0
    for _, bag in ipairs(containers) do
        slots = slots + (C_Container.GetContainerNumSlots(bag) or 0)
    end
    if slots == 0 then return nil end
    for _, bag in ipairs(containers) do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            if info then
                local id, count = Plain(info.itemID), Plain(info.stackCount)
                if not (id and count) then return nil end
                counts[id] = (counts[id] or 0) + count
                if not info.isBound then free[id] = (free[id] or 0) + count end
            end
        end
    end
    return counts, free
end

-- Replaces one kind of count (bags, bank or equipped) in `items` with `counts`.
local function Store(items, place, counts)
    for id, entry in pairs(items) do
        entry[place] = nil
        if next(entry) == nil then items[id] = nil end
    end
    for id, count in pairs(counts) do
        local entry = items[id]
        if not entry then entry = {}; items[id] = entry end
        entry[place] = count
    end
end

-- Reads the bags and equipped gear into `items`, leaving its bank counts as they were. Returns
-- false if the game hid something, leaving `items` untouched.
function ItemsScan.Carried(items)
    local bags, free = ReadContainers(BAGS, {}, {})
    if not bags then return false end
    local equipped = {}
    for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
        local id = GetInventoryItemID("player", slot)
        if id ~= nil and not Plain(id) then return false end
        if id then equipped[id] = (equipped[id] or 0) + 1 end
    end
    Store(items, "bags", bags)
    Store(items, "bagsFree", free)
    Store(items, "equipped", equipped)
    return true
end

-- What's worn in each slot and its enchant: { [inventory slot] = { item, enchant } } (enchant 0 for
-- none), from the item links (item:ID:enchantID:...). Nil if the game hid one.
function ItemsScan.Worn()
    local worn = {}
    for slot = INVSLOT_FIRST_EQUIPPED, INVSLOT_LAST_EQUIPPED do
        local link = GetInventoryItemLink("player", slot)
        if link ~= nil and not Plain(link) then return nil end
        local item, enchant
        if link then item, enchant = link:match("item:(%d+):(%d*)") end
        if item then worn[slot] = { item = tonumber(item), enchant = tonumber(enchant) or 0 } end
    end
    return worn
end

-- Reads the bank into `items`, leaving its bag and equipped counts as they were.
function ItemsScan.Bank(items)
    local bank, free = ReadContainers(BANK, {}, {})
    if not bank then return false end
    Store(items, "bank", bank)
    Store(items, "bankFree", free)
    return true
end

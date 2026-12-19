-- Game Plan -- Scan/Recipes.lua
-- The recipes the logged-in character knows in the profession window that's open: the only time
-- the game lists them. Reads only.

local _, ns = ...
local Plain = ns.Util.Plain

ns.Scan = ns.Scan or {}
local RecipesScan = {}
ns.Scan.Recipes = RecipesScan

-- A window can show someone else's recipes: a linked profession, a guild list, an NPC crafter.
local function SomeoneElses()
    return C_TradeSkillUI.IsTradeSkillLinked() or C_TradeSkillUI.IsTradeSkillGuild() or C_TradeSkillUI.IsNPCCrafting()
end

-- profession name, { [recipe ID] = true } for the recipes learned; or nil if the window isn't
-- showing this character's own recipes, or hasn't filled in yet.
function RecipesScan.Read()
    if SomeoneElses() then return nil end
    local info = C_TradeSkillUI.GetBaseProfessionInfo()
    local profession = info and Plain(info.professionName)
    local ids = C_TradeSkillUI.GetAllRecipeIDs()
    if not profession or type(ids) ~= "table" or #ids == 0 then return nil end
    local known = {}
    for _, id in ipairs(ids) do
        local recipe = C_TradeSkillUI.GetRecipeInfo(id)
        if recipe and Plain(recipe.learned) then known[id] = true end
    end
    return profession, known
end

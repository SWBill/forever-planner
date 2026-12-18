-- Forever Legacy Planner -- UI/Pages/Placeholders.lua
-- The website's tabs and sub-tabs, in its order. Each page is a stand-in until it's built
-- (ADDON_DESIGN.md section 12); building a real page replaces its entry here.

local _, ns = ...
local L = ns.L
local UI, W = ns.UI, ns.W

local function Stub(label)
    return function(parent, width, sub)
        local title = label
        if sub then
            for _, spec in pairs(UI.pages) do
                for _, s in ipairs(spec.subs or {}) do
                    if s.key == sub and spec.label == label then title = s.label end
                end
            end
        end
        local p = W.Panel(parent, width, { title = title, note = string.format(L.NOT_BUILT, title) })
        p:SetPoint("TOPLEFT")
        return p:GetHeight()
    end
end

UI.Register("roster", { label = L.TAB_ROSTER, build = Stub(L.TAB_ROSTER) })
UI.Register("char", { label = L.TAB_CHAR, build = Stub(L.TAB_CHAR),
    subs = { { key = "details", label = L.SUB_DETAILS }, { key = "profs", label = L.SUB_PROFESSIONS }, { key = "legacy", label = L.SUB_LEGACY } } })
UI.Register("gear", { label = L.TAB_GEAR, build = Stub(L.TAB_GEAR),
    subs = { { key = "plan", label = L.SUB_GEARPLAN }, { key = "shop", label = L.SUB_SHOPPING } } })
UI.Register("profs", { label = L.TAB_PROFS, build = Stub(L.TAB_PROFS) })
UI.Register("legacy", { label = L.TAB_LEGACY, build = Stub(L.TAB_LEGACY),
    subs = { { key = "overview", label = L.SUB_OVERVIEW }, { key = "advisor", label = L.SUB_ADVISOR } } })
UI.Register("data", { label = L.TAB_DATA, build = Stub(L.TAB_DATA) })
UI.Register("sync", { label = L.TAB_SYNC, build = Stub(L.TAB_SYNC),
    shown = function() return ns.db.sync.unlocked end })

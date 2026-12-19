-- Game Plan -- UI/Layout.lua
-- Placing a page's frames top to bottom. Pages call this from their Layout step, which moves
-- and sizes frames that already exist (ADDON_DESIGN.md 3.3).

local _, ns = ...

local Layout = {}
ns.Layout = Layout

-- A column inside `parent`, starting at `left`, `top` (distance down from the top edge).
-- column:Add(region, height, gap, indent) shows a region at the current position and moves down
-- past it.
function Layout.Column(parent, left, top)
    local column = { y = top, first = true, parent = parent, left = left }
    function column:Add(region, height, gap, indent)
        if not self.first then self.y = self.y + (gap or 8) end
        self.first = false
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", parent, "TOPLEFT", left + (indent or 0), -self.y)
        region:Show()           -- whatever is placed is shown; a page hides what it leaves out
        self.y = self.y + height
        return region
    end
    function column:Skip(height) self.y = self.y + height end
    return column
end

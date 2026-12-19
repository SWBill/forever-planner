-- Game Plan -- UI/Layout.lua
-- Placing a page's frames top to bottom. Pages call this from their Layout step, which moves
-- and sizes frames that already exist (ADDON_DESIGN.md 3.3).

local _, ns = ...

local Layout = {}
ns.Layout = Layout

Layout.CARD_PAD = 12        -- space between a card's edge and what's inside it

-- A column inside `parent`, starting at `left`, `top` (distance down from the top edge).
-- column:Add(region, height, gap, indent) shows a region at the current position and moves down
-- past it. column:BeginCard(card, width) and column:EndCard(card) put a card around everything
-- added between them; BeginCard returns the width inside the card.
function Layout.Column(parent, left, top)
    local column = { y = top, first = true, parent = parent, left = left }
    function column:Add(region, height, gap, indent)
        if not self.first then self.y = self.y + (gap or 8) end
        self.first = false
        region:ClearAllPoints()
        region:SetPoint("TOPLEFT", parent, "TOPLEFT", self.left + (indent or 0), -self.y)
        region:Show()           -- whatever is placed is shown; a page hides what it leaves out
        self.y = self.y + height
        return region
    end
    function column:Skip(height) self.y = self.y + height end
    function column:BeginCard(card, width, gap)
        if not self.first then self.y = self.y + (gap or 12) end
        card.top, card.left, card.width = self.y, self.left, width
        self.y = self.y + card:HeaderHeight() + Layout.CARD_PAD
        self.left = self.left + Layout.CARD_PAD
        self.first = true
        return width - 2 * Layout.CARD_PAD
    end
    function column:EndCard(card)
        self.y = self.y + Layout.CARD_PAD
        self.left = card.left
        card:Place(card.left, card.top, card.width, self.y - card.top)
        self.first = false
    end
    return column
end

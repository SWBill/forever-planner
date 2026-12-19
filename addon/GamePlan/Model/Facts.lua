-- Game Plan -- Model/Facts.lua
-- What the game has told us about each character, kept apart from the plan (ADDON_DESIGN.md
-- 4.3). One snapshot per character, keyed by the game's character ID (GUID). Each fact also
-- records when it was last seen, for the "seen 3 days ago" marker.

local _, ns = ...

local Facts = {}
ns.Facts = Facts

-- The snapshot for a character, created empty the first time.
function Facts.For(guid)
    local all = ns.db.facts
    local facts = all[guid]
    if not facts then
        facts = { seen = {} }
        all[guid] = facts
    end
    return facts
end

function Facts.Peek(guid)
    return ns.db.facts[guid]
end

function Facts.Set(guid, field, value)
    local facts = Facts.For(guid)
    facts[field] = value
    facts.seen[field] = time()
end

function Facts.Forget(guid)
    ns.db.facts[guid] = nil
end

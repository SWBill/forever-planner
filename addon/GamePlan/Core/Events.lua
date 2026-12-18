-- Game Plan -- Core/Events.lua
-- The addon's one event frame. Modules listen through here under their own name, so a module
-- can stop listening to everything at once, and the frame only registers events someone wants.

local _, ns = ...

local frame = CreateFrame("Frame")

local registry = ns.Util.NewRegistry(
    function(event) frame:RegisterEvent(event) end,
    function(event) frame:UnregisterEvent(event) end)

frame:SetScript("OnEvent", function(_, event, ...)
    registry.Deliver(event, ...)
end)

ns.Events = {
    -- handler(event, ...) is called with the event's arguments
    On = registry.Add,              -- (owner, event, handler)
    Off = registry.Remove,          -- (owner, event)
    OffAll = registry.RemoveOwner,  -- (owner)
}

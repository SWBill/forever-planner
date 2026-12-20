-- Tests for Core/: events, the bus, saved data and slash commands.
-- Each function runs in a fresh Lua state with the addon loaded but not yet logged in.

local T = {}

local function eq(actual, expected, what)
    if actual ~= expected then
        error((what or "value") .. ": expected " .. tostring(expected) .. ", got " .. tostring(actual), 2)
    end
end

local function printedContains(text)
    for _, line in ipairs(STUB.printed) do
        if line:find(text, 1, true) then return true end
    end
    return false
end

-- Start-up and saved data -------------------------------------------------------------------------

function T.silent_on_login(ns)
    STUB.Login("GamePlan")
    eq(#STUB.printed, 0, "chat lines printed at login")
end

function T.saved_data_created_with_defaults(ns)
    STUB.Login("GamePlan")
    eq(type(GamePlanDB), "table", "GamePlanDB")
    eq(GamePlanDB.version, 2, "version")
    eq(GamePlanDB.sync.unlocked, false, "sync.unlocked")
    eq(ns.db, GamePlanDB, "ns.db")
end

function T.old_typed_locations_dropped(ns)
    GamePlanDB = { version = 1, locations = { npcs = { [777] = "A Vendor" }, list = {} }, sync = { unlocked = true } }
    STUB.Login("GamePlan")
    eq(GamePlanDB.version, 2, "upgraded")
    eq(GamePlanDB.locations, nil, "typed locations gone")
    eq(GamePlanDB.sync.unlocked, true, "the rest kept")
end

function T.existing_settings_kept_and_gaps_filled(ns)
    GamePlanDB = { version = 1, sync = { unlocked = true }, debug = nil, extra = "kept" }
    STUB.Login("GamePlan")
    eq(GamePlanDB.sync.unlocked, true, "player's setting")
    eq(GamePlanDB.debug, false, "filled default")
    eq(GamePlanDB.extra, "kept", "unknown key")
end

function T.newer_saved_data_not_marked_older(ns)
    GamePlanDB = { version = 99 }
    STUB.Login("GamePlan")
    eq(GamePlanDB.version, 99, "version")
end

function T.ready_fires_once_after_loading(ns)
    local count, dbAtReady = 0, nil
    ns.Bus.On("test", ns.MSG.READY, function() count = count + 1; dbAtReady = ns.db end)
    STUB.Fire("ADDON_LOADED", "SomeOtherAddon")
    eq(count, 0, "READY before our addon loaded")
    STUB.Login("GamePlan")
    STUB.Fire("ADDON_LOADED", "GamePlan")
    eq(count, 1, "READY count")
    eq(dbAtReady, GamePlanDB, "saved data ready when READY fires")
end

function T.stops_listening_for_addon_loaded(ns)
    STUB.Login("GamePlan")
    eq(STUB.Listening("ADDON_LOADED"), false, "still listening to ADDON_LOADED")
end

function T.one_frame_listens_to_events(ns)
    STUB.Login("GamePlan")
    ns.Events.On("a", "BAG_UPDATE", function() end)
    ns.Events.On("b", "PLAYER_MONEY", function() end)
    local listeners = {}
    for _, frames in pairs(STUB.events) do
        for frame in pairs(frames) do listeners[frame] = true end
    end
    local count = 0
    for _ in pairs(listeners) do count = count + 1 end
    eq(count, 1, "frames registered for events")
end

-- Events ------------------------------------------------------------------------------------------

function T.event_registered_only_while_wanted(ns)
    eq(STUB.Listening("BAG_UPDATE"), false, "before")
    ns.Events.On("a", "BAG_UPDATE", function() end)
    ns.Events.On("b", "BAG_UPDATE", function() end)
    eq(STUB.Listening("BAG_UPDATE"), true, "with two owners")
    ns.Events.Off("a", "BAG_UPDATE")
    eq(STUB.Listening("BAG_UPDATE"), true, "with one owner left")
    ns.Events.Off("b", "BAG_UPDATE")
    eq(STUB.Listening("BAG_UPDATE"), false, "with none")
end

function T.event_arguments_passed(ns)
    local got
    ns.Events.On("a", "BAG_UPDATE", function(event, bag) got = event .. ":" .. bag end)
    STUB.Fire("BAG_UPDATE", 3)
    eq(got, "BAG_UPDATE:3", "handler arguments")
end

function T.off_all_drops_every_event_of_an_owner(ns)
    ns.Events.On("window", "BAG_UPDATE", function() end)
    ns.Events.On("window", "PLAYER_MONEY", function() end)
    ns.Events.On("other", "PLAYER_MONEY", function() end)
    ns.Events.OffAll("window")
    eq(STUB.Listening("BAG_UPDATE"), false, "BAG_UPDATE")
    eq(STUB.Listening("PLAYER_MONEY"), true, "PLAYER_MONEY (other owner)")
end

function T.same_owner_replaces_its_handler(ns)
    local calls = 0
    ns.Events.On("a", "BAG_UPDATE", function() calls = calls + 10 end)
    ns.Events.On("a", "BAG_UPDATE", function() calls = calls + 1 end)
    STUB.Fire("BAG_UPDATE")
    eq(calls, 1, "calls")
end

function T.broken_handler_reported_and_others_still_run(ns)
    local ran = false
    ns.Events.On("broken", "BAG_UPDATE", function() error("boom") end)
    ns.Events.On("fine", "BAG_UPDATE", function() ran = true end)
    STUB.Fire("BAG_UPDATE")
    eq(ran, true, "second handler ran")
    eq(#STUB.errors, 1, "errors reported")
    eq(STUB.errors[1]:find("boom", 1, true) ~= nil, true, "error text kept")
    STUB.errors = {}
end

function T.removing_during_delivery(ns)
    local order = {}
    ns.Events.On("a", "BAG_UPDATE", function()
        order[#order + 1] = "a"
        ns.Events.Off("a", "BAG_UPDATE")
        ns.Events.Off("b", "BAG_UPDATE")
    end)
    ns.Events.On("b", "BAG_UPDATE", function() order[#order + 1] = "b" end)
    ns.Events.On("c", "BAG_UPDATE", function() order[#order + 1] = "c" end)
    STUB.Fire("BAG_UPDATE")
    eq(table.concat(order, ","), "a,c", "first delivery")
    order = {}
    STUB.Fire("BAG_UPDATE")
    eq(table.concat(order, ","), "c", "second delivery")
end

function T.adding_during_delivery_waits_for_next_time(ns)
    local order = {}
    ns.Events.On("a", "BAG_UPDATE", function()
        order[#order + 1] = "a"
        ns.Events.On("late", "BAG_UPDATE", function() order[#order + 1] = "late" end)
    end)
    STUB.Fire("BAG_UPDATE")
    eq(table.concat(order, ","), "a", "first delivery")
    order = {}
    STUB.Fire("BAG_UPDATE")
    eq(table.concat(order, ","), "a,late", "second delivery")
end

function T.last_owner_leaving_during_delivery_unregisters(ns)
    ns.Events.On("a", "BAG_UPDATE", function() ns.Events.Off("a", "BAG_UPDATE") end)
    STUB.Fire("BAG_UPDATE")
    eq(STUB.Listening("BAG_UPDATE"), false, "still registered")
end

-- Bus ---------------------------------------------------------------------------------------------

function T.bus_delivers_messages(ns)
    local got
    ns.Bus.On("a", ns.MSG.STATE_CHANGED, function(message, what) got = message .. ":" .. what end)
    ns.Bus.Fire(ns.MSG.STATE_CHANGED, "level")
    eq(got, "STATE_CHANGED:level", "handler arguments")
end

function T.bus_refuses_unknown_messages(ns)
    local ok = pcall(ns.Bus.Fire, "STATE_CHANGD")
    eq(ok, false, "misspelt message accepted by Fire")
    ok = pcall(ns.Bus.On, "a", "NOPE", function() end)
    eq(ok, false, "misspelt message accepted by On")
end

-- Slash commands ----------------------------------------------------------------------------------

function T.help_lists_only_public_commands(ns)
    STUB.Login("GamePlan")
    STUB.Slash("help")
    eq(printedContains("/gameplan mem"), true, "mem listed")
    eq(printedContains("link"), false, "link listed")
    eq(printedContains("debug"), false, "debug listed")
end

function T.bare_command_runs_the_default(ns)
    STUB.Login("GamePlan")
    local opened = false
    ns.Slash.SetDefault(function() opened = true end)
    STUB.Slash("")
    eq(opened, true, "default ran")
end

function T.commands_ignore_case_and_spaces(ns)
    STUB.Login("GamePlan")
    STUB.Slash("  MEM  ")
    eq(printedContains("Memory in use: 120 KB"), true, "memory line")
end

function T.unknown_command_explained(ns)
    STUB.Login("GamePlan")
    STUB.Slash("frobnicate")
    eq(printedContains("Unknown command"), true, "message")
end

function T.link_and_unlink_toggle_sync(ns)
    STUB.Login("GamePlan")
    local seen = {}
    ns.Bus.On("test", ns.MSG.SYNC_CHANGED, function(_, on) seen[#seen + 1] = tostring(on) end)
    STUB.Slash("link")
    eq(GamePlanDB.sync.unlocked, true, "after link")
    STUB.Slash("unlink")
    eq(GamePlanDB.sync.unlocked, false, "after unlink")
    eq(table.concat(seen, ","), "true,false", "SYNC_CHANGED")
end

function T.debug_toggle(ns)
    STUB.Login("GamePlan")
    ns.Debug("hidden")
    eq(printedContains("hidden"), false, "debug text while off")
    STUB.Slash("debug")
    ns.Debug("visible")
    eq(printedContains("visible"), true, "debug text while on")
end

-- Util helpers the logic ports lean on ------------------------------------------------------------

function T.stable_sort_keeps_ties_in_order(ns)
    local list = {}
    for i = 1, 200 do list[i] = { key = (i * 7919) % 13, pos = i } end
    ns.Util.StableSort(list, function(a, b) return a.key < b.key end)
    for i = 2, #list do
        local a, b = list[i - 1], list[i]
        if a.key > b.key or (a.key == b.key and a.pos > b.pos) then
            error("out of order at " .. i .. ": " .. a.key .. "/" .. a.pos .. " then " .. b.key .. "/" .. b.pos)
        end
    end
    eq(#ns.Util.StableSort({}, function() return false end), 0, "empty list")
end

function T.text_compare_matches_locale_compare(ns)
    local C = ns.Util.CompareText
    eq(C("anna", "Bob") < 0, true, "case ignored first")
    eq(C("anna", "Anna") < 0, true, "lower case before upper on a tie")
    eq(C("Un'Goro Crater", "Undercity") < 0, true, "apostrophe before letters")
    eq(C("NPC 10", "NPC 9") < 0, true, "digits compared as text")
    eq(C("Zed", "Zed"), 0, "equal")
end

return T

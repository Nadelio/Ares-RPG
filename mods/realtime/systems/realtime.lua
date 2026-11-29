local Registry = require("core.registry")

local RealtimeSystem = {}
function RealtimeSystem.init(Events, world, map, logger)
    -- overwrite ghost systems with empty tables 
    local gs = {}
    gs.init = function(Events, world, map, logger) end

    local gw = {}
    gw.init = function(Events, world, map, logger) end

    local pv = {}
    pv.init = function(Events, world, map, logger) end

    Registry.overwrite("systems", "ghost_sim", gs)
    Registry.overwrite("systems", "ghost_world", gw)
    Registry.overwrite("systems", "preview", pv)

    -- subscribe to tick event
    Events.on("tick", function(e)
        Events.emit("input", {
            entity = e.entity,
            actions = { turn_commit = true }
        })
    end, 100)
end

Registry.register("systems", "realtime", RealtimeSystem)

return RealtimeSystem
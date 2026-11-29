local Registry = require("core.registry")

local CoinSystem = {}

function CoinSystem.init(Events, world, map, logger)
    local StatSystem = Registry.resolve("systems", "stats")

    Events.on("coin_add", function(e)
        if not e.target or not e.target.stats then
            e.cancelled = true
            return
        end

        StatSystem.modifyBase(e.target.stats, "coins", e.value or 1)
    end)

    Events.on("coin_add", function(e)
        logger:add("coin_add", function(entry)
            return string.format(
                "[Action %d] %s picked up %d coins (%d coins)",
                entry.turn,
                entry.data.entity,
                entry.data.value,
                entry.data.total
            )
        end, {
            entity = e.target.name,
            value = e.value or 1,
            total = StatSystem.get(e.target.stats, "coins"),
        })
    end, -100)
end

Registry.register("systems", "coin_add", CoinSystem)

return CoinSystem
local Registry = require("core.registry")

local RegenerationStatusEffect = {}

function RegenerationStatusEffect.init(Events, world, map, logger)
    Events.on("status_turn", function(e)
        if e.effect.id == "regeneration" then
            Events.emit("heal", {
                target = e.target,
                amount = (e.effect.data.heal_amount or 1) * e.effect.stacks,
            })
            return
        end
        if e.effect.id == "poison" then
            Events.emit("damage", {
                target = e.target,
                source = e.source or e.effect.source_id,
                amount = (e.effect.data.damage_amount or 1) * e.effect.stacks,
                cause = "poison",
            })
        end
    end)
end

Registry.register("systems", "regeneration", RegenerationStatusEffect)

return RegenerationStatusEffect
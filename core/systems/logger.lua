local Registry = require("core.registry")

local LoggerSystem = {} 

local function name(value)
    if type(value) == "table" then
        return value.name or "Unknown"
    end
    return value and tostring(value) or "Unknown"
end

local function message(entry)
    return string.format("[Action %d] %s", entry.turn, entry.data.message)
end

function LoggerSystem.init(Events, world, map, logger)

    Events.on("move", function(e)
        if e.cancelled or not e.from or not e.to then return end

        logger:add("move", nil, {
            entity = name(e.entity),
            from = e.from,
            to = e.to
        })
    end, -100) 

    Events.on("interact", function(e)
        if e.cancelled or e.pending then return end

        logger:add("interact", nil, {
            actor = e.actor and e.actor.name or "Unknown",
            target = e.target and (e.target.name or "Unknown") or "Unknown",
            type = e.target and (e.target.type or "object") or "object"
        })
    end, -100) 

    Events.on("inventory_equip", function(e)
        if not e.inventory_changed then return end
        if e.item.consumable then
            logger:add("inventory_use", message, {
                message = string.format("USE %s by %s", name(e.item), name(e.entity))
            })
            return
        end
        logger:add("inventory_equip", nil, {
            actor = e.entity.name,
            target = LoggerSystem.safe_item(e.entity, e.index, e.item),
        })
    end, -100)
    Events.on("inventory_unequip", function(e)
        if not e.inventory_changed then return end
        logger:add("inventory_unequip", nil, {
            actor = e.entity.name,
            target = LoggerSystem.safe_item(e.entity, e.index, e.item),
        }) 
    end, -100)
    Events.on("inventory_pickup", function(e)
        if e.cancelled then
            return
        end

        logger:add("inventory_pickup", nil, {
            actor = e.actor.name,
            target = e.target.name,
        })
    end, -100)
    Events.on("inventory_drop", function(e)
        if not e.inventory_changed then return end
        logger:add("inventory_drop", nil, {
            actor = e.entity.name,
            target = LoggerSystem.safe_item(e.entity, e.index, e.item),
        })
    end, -100)

    Events.on("level_up", function(e)
        logger:add("level_up", nil, {
            entity = e.entity.name,
            levels = e.amount,
            new_level = e.new_level or e.entity.level,
        })
    end, -100) 

    Events.on("attack", function(e)
        if e.cancelled or not e.attacker or not e.target then
            return
        end

        logger:add("attack", nil, {
            attacker = name(e.attacker),
            target = name(e.target),
            damage = e.damage or 0
        })
    end, -100) 

    Events.on("interaction_resolved", function(e)
        if not e.interaction then return end
        logger:add("interaction_resolved", message, {
            message = string.format("INTERACT %s -> %s (%s)", name(e.actor), name(e.target),
                e.interaction.label or e.interaction.id or "object")
        })
    end, -100)

    Events.on("inventory_transfer", function(e)
        logger:add("inventory_transfer", message, {
            message = string.format("TRANSFER %s %s %s by %s",
                name(e.item), e.direction, name(e.container), name(e.entity))
        })
    end, -100)

    Events.on("inventory_add", function(e)
        if not e.inventory_changed then return end
        logger:add("inventory_add", message, {
            message = string.format("INVENTORY %s received %s", name(e.entity), name(e.item))
        })
    end, -100)

    Events.on("inventory_remove", function(e)
        if not e.inventory_changed then return end
        logger:add("inventory_remove", message, {
            message = string.format("INVENTORY %s removed %s", name(e.entity), name(e.item))
        })
    end, -100)

    Events.on("damage", function(e)
        if not e.applied_amount or e.applied_amount <= 0 then return end
        logger:add("damage", message, {
            message = string.format("DAMAGE %s (%g, %s)", name(e.target),
                e.applied_amount, e.cause or "damage")
        })
    end, -100)

    Events.on("heal", function(e)
        if not e.applied_amount or e.applied_amount == 0 then return end
        local action = e.applied_amount > 0 and "HEAL" or "DAMAGE"
        logger:add(e.applied_amount > 0 and "heal" or "damage", message, {
            message = string.format("%s %s (%g, %s)", action, name(e.target),
                math.abs(e.applied_amount), e.cause or (action == "HEAL" and "healing" or "damage"))
        })
    end, -100)

    Events.on("death", function(e)
        if not e.entity then return end
        logger:add("death", message, {
            message = string.format("DEATH %s (cause: %s, killer: %s)",
                name(e.entity), e.cause or "unknown", name(e.killer or e.attacker))
        })
    end, -100)

    Events.on("status_applied", function(e)
        if not e.target or not e.effect then return end
        logger:add("status_applied", message, {
            message = string.format("STATUS %s applied to %s (%d stacks, %d turns)",
                e.effect.id, name(e.target), e.effect.stacks, e.effect.duration)
        })
    end, -100)

    Events.on("status_removed", function(e)
        if not e.target or not e.effect then return end
        logger:add("status_removed", message, {
            message = string.format("STATUS %s expired on %s", e.effect.id, name(e.target))
        })
    end, -100)

    Events.on("experience_gain", function(e)
        if not e.entity or not e.amount or e.amount <= 0 or e.levels_gained == nil then return end
        logger:add("experience_gain", message, {
            message = string.format("EXPERIENCE %s gained %g (%s)",
                name(e.entity), e.amount, e.reason or "unknown")
        })
    end, -100)

    Events.on("class_assign", function(e)
        if not e.state then return end
        logger:add("class_assign", message, {
            message = string.format("CLASS %s became %s", name(e.entity), e.state.name)
        })
    end, -100)

    Events.on("class_choose_stat", function(e)
        if not e.stat_applied then return end
        logger:add("class_choose_stat", message, {
            message = string.format("STAT %s increased %s by %d",
                name(e.entity), e.stat, e.amount or 1)
        })
    end, -100)

    for _, event_type in ipairs({ "class_learn_skill", "class_learn_spell", "class_learn_mastery" }) do
        local log_type = event_type
        Events.on(log_type, function(e)
            if not e.ability then return end
            logger:add(log_type, message, {
                message = string.format("LEARN %s learned %s", name(e.entity), e.ability.name or e.ability.id)
            })
        end, -100)
    end

end

-- HELPERS
function LoggerSystem.safe_item(entity, index, item)
    if item then return item.name or "Unknown" end
    if not entity then return "Unknown" end
    if not entity.inventory then return "Unknown" end
    if not entity.inventory.items then return "Unknown" end
    if not index then return "Unknown" end

    local item = entity.inventory.items[index]
    if not item then return "Unknown" end

    return item.name or "Unknown"
end

Registry.register("systems", "logger", LoggerSystem)

return LoggerSystem 
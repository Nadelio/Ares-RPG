local Registry = require("core.registry")
local HealthSystem = {}

function HealthSystem.init(Events, world, map, logger)
    local StatSystem = Registry.resolve("systems", "stats")
    local LootTable = Registry.resolve("components", "loot_table")
    local Interactable = Registry.resolve("components", "interactable")

    local function apply_damage(entity, amount, attacker, cause)
        if not entity or not entity.stats or amount <= 0 then
            return
        end

        local previous_health = entity.stats.current.health or StatSystem.get(entity.stats, "health")
        entity.stats.current.health = math.max(0, previous_health - amount)
        local applied_amount = previous_health - entity.stats.current.health

        if entity.stats.current.health <= 0 and not entity.dead then
            entity.dead = true
            if entity.stats then
                entity.stats.current_state = 0
                entity.stats.current.movement = 0
            end
            Events.emit("death", {
                entity = entity,
                killer = attacker,
                attacker = attacker,
                damage = amount,
                cause = cause or "attack",
            })
        end

        return applied_amount
    end

    Events.on("attack", function(e)
        if e.cancelled then
            return
        end
        apply_damage(e.target, e.damage or 0, e.attacker, "attack")
    end, 100)

    Events.on("damage", function(e)
        if e.cancelled then
            return
        end
        e.applied_amount = apply_damage(e.target, e.amount or 0, e.source, e.cause)
    end, 100)

    Events.on("death", function(e)
        local entity = e.entity
        if not entity then
            return
        end

        entity.collides = false
        if entity.renderable then
            entity.renderable.glyph = "%"
        end

        if not entity.loot_table then
            entity.loot_table = LootTable.new({})
        end

        if entity.inventory then
            entity.loot_table.inventory = entity.inventory
        end

        if not entity.loot_generated then
            entity.loot_generated = true
            Events.emit("generate_loot_table", { container = entity })
        end

        entity.interactable = Interactable.new({
            interaction_label = "Search",
            interactions = {
                {
                    id = "loot",
                    label = "Search remains",
                    description = "Take items from this defeated entity.",
                    action = function(defender, interaction_event)
                        local actor = interaction_event.actor
                        if not actor or not actor.ui then
                            return
                        end

                        if actor.ui.chest_open and actor.ui.chest_target == defender then
                            actor.ui.inventory_open = actor.ui.inventory_open_before_chest or false
                            actor.ui.chest_open = false
                            actor.ui.chest_target = nil
                            actor.ui.chest_selected_slot = 1
                            actor.ui.inventory_focus = "player"
                            actor.ui.inventory_open_before_chest = false
                            return
                        end

                        actor.ui.inventory_open_before_chest = actor.ui.inventory_open
                        actor.ui.inventory_open = true
                        actor.ui.chest_open = true
                        actor.ui.chest_target = defender
                        actor.ui.inventory_focus = "chest"
                        actor.ui.chest_selected_slot = 1
                    end,
                },
            },
        })
    end, 90)

    Events.on("heal", function(e)

        local entity = e.target
        local amount = e.amount or 0

        if not entity or not entity.stats then
            return
        end

        if amount < 0 then
            e.applied_amount = -(apply_damage(entity, -amount, e.source or e.healer or e.actor, e.cause or "damage") or 0)
            return
        end

        local previous_health = entity.stats.current.health or 0
        entity.stats.current.health = math.min(
            StatSystem.get(entity.stats, "health"),
            previous_health + amount
        )
        e.applied_amount = entity.stats.current.health - previous_health

    end, 100)

end

function HealthSystem.is_alive(entity)
    return entity.stats and entity.stats.current.health > 0
end

Registry.register("systems", "health", HealthSystem)

return HealthSystem
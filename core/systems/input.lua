local Registry = require("core.registry")
local UI = require("core.systems.ui")
local UIActions = require("core.ui.game_actions")

local InputSystem = {}

local function is_action(event, action)
    return event.actions and event.actions[action] == true
end

function InputSystem.init(Events, world, map, logger)
    local InteractionSystem = Registry.resolve("systems", "interaction")
    local TurnBuffer = Registry.resolve("systems", "turn_buffer")
    local Combat = Registry.resolve("systems", "combat")
    local function context(player)
        return { player = player, events = Events, world = world, map = map, logger = logger }
    end
    Events.on("level_up", function(e)
        if e.entity and e.entity.ui then UIActions.open_level(context(e.entity)) end
    end, 80)

    Events.on("input", function(e)
        local player = e.entity
        if player.dead or (player.stats and player.stats.current_state == 0) then
            if is_action(e, "inventory_toggle") then
                player.ui.inventory_open = not player.ui.inventory_open
            end
            return
        end
        player.turn_buffer = player.turn_buffer or TurnBuffer.new()
        local ctx = e.context or context(player)
        local function preview()
            Events.emit("preview_request", { entity = player, buffer = player.turn_buffer:all() })
        end
        if UI.handle_input(ctx, e, G_settings) then
            UIActions.clamp_inventory(player)
            preview()
            return
        end
        if e.type and e.type ~= "keypressed" then return end

        if is_action(e, "level_up_toggle") and UIActions.open_level(ctx) then
            preview()
            return
        end

        local dx, dy
        if is_action(e, "move_up") then dx, dy = 0, -1
        elseif is_action(e, "move_down") then dx, dy = 0, 1
        elseif is_action(e, "move_left") then dx, dy = -1, 0
        elseif is_action(e, "move_right") then dx, dy = 1, 0 end

        if dx then
            if player.ui.chest_open then UIActions.close_chest(ctx) end
            player.turn_buffer:add({ type = "move", dx = dx, dy = dy })
        elseif is_action(e, "turn_undo") then
            player.turn_buffer:pop()
        elseif is_action(e, "inventory_toggle") then
            player.ui.inventory_open = not player.ui.inventory_open
        elseif is_action(e, "ui_up") or is_action(e, "ui_down")
            or is_action(e, "ui_left") or is_action(e, "ui_right") then
            local _, range = Combat.get_range(player)
            range = math.max(1, range)
            local tile = player.ui.selected_tile
            tile.x = math.max(2 - range, math.min(2 + range, tile.x))
            tile.y = math.max(2 - range, math.min(2 + range, tile.y))
            if is_action(e, "ui_up") then tile.y = math.max(2 - range, tile.y - 1)
            elseif is_action(e, "ui_down") then tile.y = math.min(2 + range, tile.y + 1)
            elseif is_action(e, "ui_left") then tile.x = math.max(2 - range, tile.x - 1)
            else tile.x = math.min(2 + range, tile.x + 1) end
        elseif is_action(e, "interact") then
            InteractionSystem.clear_selection(world, map)
            local target = InteractionSystem.get_target(world, map, player, player.ui.selected_tile)
            local interaction_event = { actor = player, target = target, map = map, events = Events }
            if target and InteractionSystem.can_interact(target, interaction_event) then
                InteractionSystem.select(target)
                player.turn_buffer:add({
                    type = "interact",
                    tile = { x = player.ui.selected_tile.x, y = player.ui.selected_tile.y },
                })
            end
        elseif is_action(e, "turn_commit") then
            Events.emit("turn_commit", { entity = player, actions = player.turn_buffer:all(), map = map })
            player.turn_buffer:clear()
            InteractionSystem.clear_selection(world, map)
        end

        UIActions.clamp_inventory(player)
        if is_action(e, "turn_clear") then
            player.turn_buffer:clear()
            InteractionSystem.clear_selection(world, map)
        end
        preview()
    end, 100)
end

Registry.register("systems", "input", InputSystem)

return InputSystem

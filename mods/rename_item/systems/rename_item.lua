local UI = require("core.systems.ui")
local Registry = require("core.registry")

local RenameItemSystem = {}
function RenameItemSystem.init(Events, world, map, logger)
    local Actions = require("core.ui.game_actions")

    local base_inventory_control = Actions.inventory_control
    -- do a direct overwrite of `inventory_control` function instead of creating a shadowed field
    rawset(Actions, "inventory_control", function(index, item, source)
        local control = base_inventory_control(index, item, source)

        control.on_activate = function(context)
            if context.player.ui.chest_open then
                Actions.transfer(context)
            else
                context.player.ui.item_actions_open = true
            end
        end

        return control
    end)
end

local function selected_item(context)
    local player = context.player
    return player.inventory.items[player.ui.selected_slot]
end

UI.register("item_actions", {
    order = 120,
    title = "Item Actions",
    width = 30,
    position = function(_, widget, widgets)
        return UI.left_of(widgets, "inventory", widget), UI.align_y_with(widgets, "inventory")
    end,
    modal = true,
    visible = function(context)
        return context.player.ui.item_actions_open and selected_item(context) ~= nil
    end,
    actions = {
        ui_cancel = function(context)
            context.player.ui.item_actions_open = false
        end,
    },
    children = {
        {
            type = "text", text = function(context)
                return selected_item(context).name
            end
        },
        {   
            type = "list", id = "actions",
            items = { "Rename", "Equip" },
            item = function(label)
                return {
                    id = label,
                    type = "button",
                    text = label,
                    on_activate = function(context)
                        local player = context.player
                        if label == "Rename" then
                            player.ui.rename_text = selected_item(context).name
                            player.ui.rename_open = true
                        else
                            context.events.emit("inventory_equip", {
                                entity = player,
                                index = player.ui.selected_slot,
                                item = selected_item(context),
                                map = context.map,
                            })
                        end
                        player.ui.item_actions_open = false
                    end,
                    on_hover = function(context)
                        context.player.ui.action_hint = label
                    end,
                }
            end
        },
    },
})

UI.register("rename_item", {
    order = 130,
    title = "Rename Item",
    position = function(_, widget, widgets)
        for _, built in ipairs(widgets) do
            if built.id == "item_actions" then
                return built.x, UI.below(widgets, "item_actions")
            end
        end
        -- item_actions widget closes when renaming starts, take its spot
        return UI.left_of(widgets, "inventory", widget), UI.align_y_with(widgets, "inventory")
    end,
    modal = true,
    visible = function(context)
        return context.player.ui.rename_open and selected_item(context) ~= nil
    end,
    actions = {
        ui_close = function(context) context.player.ui.rename_open = false end,
    },
    children = {
        { type = "input", id = "name", label = "Name: ", max_length = 40,
            value = function(context) return context.player.ui.rename_text end,
            on_change = function(context, control, event)
                context.player.ui.rename_text = event.value
            end,
            on_submit = function(context, control)
                selected_item(context).name = control.current_value
                context.player.ui.rename_open = false
            end },
    },
})

Registry.register("systems", "rename_item", RenameItemSystem)

return RenameItemSystem
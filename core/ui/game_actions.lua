local Registry = require("core.registry")
local Actions = {}

function Actions.clamp(index, count)
    return math.max(1, math.min(index or 1, math.max(1, count or 0)))
end

function Actions.clamp_inventory(player)
    player.ui.selected_slot = Actions.clamp(player.ui.selected_slot, #(player.inventory.items or {}))
    local chest = player.ui.chest_target
    local items = chest and chest.loot_table and chest.loot_table.inventory and chest.loot_table.inventory.items or {}
    player.ui.chest_selected_slot = Actions.clamp(player.ui.chest_selected_slot, #items)
end

function Actions.close_chest(context, keep_inventory_open)
    local ui = context.player.ui
    if keep_inventory_open == nil then
        ui.inventory_open = ui.inventory_open_before_chest or false
    else
        ui.inventory_open = keep_inventory_open
    end
    ui.chest_open, ui.chest_target = false, nil
    ui.chest_selected_slot, ui.inventory_focus = 1, "player"
    ui.inventory_open_before_chest = false
end

function Actions.transfer(context)
    local player = context.player
    local chest = player.ui.chest_target
    local chest_items = chest.loot_table.inventory.items
    if player.ui.inventory_focus == "chest" then
        local index = Actions.clamp(player.ui.chest_selected_slot, #chest_items)
        local item = chest_items[index]
        if not item then return end
        local Stats = Registry.resolve("systems", "stats")
        if player.stats.current.capacity + item.size > Stats.get(player.stats, "capacity") then return end
        table.remove(chest_items, index)
        table.insert(player.inventory.items, item)
        item.dropped, item.owner_id = false, player.id
        player.stats.current.capacity = player.stats.current.capacity + item.size
        context.events.emit("inventory_transfer", { entity = player, item = item, container = chest, direction = "from" })
    else
        local index = Actions.clamp(player.ui.selected_slot, #player.inventory.items)
        local item = player.inventory.items[index]
        if not item then return end
        if item.equipped then
            context.events.emit("inventory_unequip", { entity = player, index = index, item = item, map = context.map })
        end
        table.remove(player.inventory.items, index)
        table.insert(chest_items, item)
        item.owner_id = nil
        player.stats.current.capacity = player.stats.current.capacity - item.size
        context.events.emit("inventory_transfer", { entity = player, item = item, container = chest, direction = "to" })
    end
    Actions.clamp_inventory(player)
end

function Actions.equip(context)
    local player = context.player
    local item = player.inventory.items[player.ui.selected_slot]
    if item then
        context.events.emit(item.equipped and "inventory_unequip" or "inventory_equip",
            { entity = player, index = player.ui.selected_slot, item = item, map = context.map })
    end
end

function Actions.drop(context)
    local player = context.player
    local item = player.inventory.items[player.ui.selected_slot]
    if item then
        context.events.emit("inventory_drop",
            { entity = player, index = player.ui.selected_slot, item = item, map = context.map })
        Actions.clamp_inventory(player)
    end
end

function Actions.inventory_control(index, item, source)
    local field = source == "chest" and "chest_selected_slot" or "selected_slot"
    return {
        id = tostring(index),
        identity = item,
        type = "button",
        accept_action = "interact",
        selected = function(context) return context.player.ui[field] == index end,
        on_select = function(context)
            context.player.ui[field] = index
            context.player.ui.inventory_focus = source
        end,
        on_activate = function(context)
            if context.player.ui.chest_open then Actions.transfer(context) else Actions.equip(context) end
        end,
    }
end

function Actions.focus_inventory(context, source)
    local UI = require("core.systems.ui")
    local ui = context.player.ui
    ui.inventory_focus = source
    local index = source == "chest" and ui.chest_selected_slot or ui.selected_slot
    local widget_id = source == "chest" and "chest_inventory" or "inventory"
    UI.focus(context, widget_id, widget_id .. "/items/" .. index)
end

function Actions.close_interaction(context, choice)
    local player = context.player
    local ui = player.ui
    local target, event = ui.interaction_target, ui.interaction_event
    ui.interaction_open, ui.interaction_target, ui.interaction_event = false, nil, nil
    ui.interaction_options, ui.interaction_selected_index = {}, 1
    if choice then choice.action(target, event) end
    context.events.emit("interaction_resolved",
        { actor = player, target = target, interaction = choice, cancelled = not choice })
end

function Actions.level_tabs(context)
    return Registry.resolve("systems", "class").get_level_up_choices(context.player) or {}
end

local function has_choices(tabs)
    for _, tab in ipairs(tabs) do
        if tab.pending > 0 and #tab.entries > 0 then return true end
    end
    return false
end

function Actions.sync_level(context)
    local ui = context.player.ui
    local tabs = Actions.level_tabs(context)
    if #tabs == 0 then
        ui.level_up_tab, ui.level_up_selected_index = "stats", 1
        return tabs, nil
    end
    local active_index = 1
    for index, tab in ipairs(tabs) do
        if tab.id == ui.level_up_tab then active_index = index; break end
    end
    local active = tabs[active_index]
    if active.pending <= 0 or (#active.entries == 0 and #tabs > 1) then
        for index, tab in ipairs(tabs) do
            if tab.pending > 0 and #tab.entries > 0 then active_index = index; active = tab; break end
        end
    end
    ui.level_up_tab = active.id
    ui.level_up_selected_index = Actions.clamp(ui.level_up_selected_index, #active.entries)
    return tabs, active_index
end

function Actions.open_level(context)
    if not has_choices(Actions.level_tabs(context)) then return false end
    context.player.ui.level_up_open = true
    Actions.sync_level(context)
    return true
end

function Actions.close_level(context)
    context.player.ui.level_up_open = false
    context.player.ui.level_up_selected_index = 1
end

function Actions.cycle_level(context, direction)
    local tabs, index = Actions.sync_level(context)
    if #tabs == 0 then return end
    local ui = context.player.ui
    local tab = tabs[((index - 1 + direction) % #tabs) + 1]
    ui.level_up_tab = tab.id
    ui.level_up_selected_index = Actions.clamp(ui.level_up_selected_index, #tab.entries)
    require("core.systems.ui").focus(context, "level_up", "level_up/" .. tab.id .. "/" .. ui.level_up_selected_index)
end

function Actions.choose_level(context, choice)
    local payload = { entity = context.player }
    payload[choice.kind] = choice.id
    local result = context.events.emit(choice.event, payload)
    if result.cancelled then return end
    if not has_choices(Actions.level_tabs(context)) then Actions.close_level(context) else Actions.sync_level(context) end
end

return Actions

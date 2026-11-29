local Registry = require("core.registry")
local Events = require("core.events")

local UI = require("core.systems.ui")
local UIActions = require("core.ui.game_actions")

local Chest = {}

local function clamp_chest_slot(player, chest)
    local items = chest and chest.loot_table.inventory and chest.loot_table.inventory.items or {}
    local max_slot = math.max(1, #items)

    player.ui.chest_selected_slot = math.max(1, math.min(player.ui.chest_selected_slot or 1, max_slot))
end

local function isWall(map, x, y)
    if x < 1 or y < 1 then return false end

    local row = map.tiles[y]
    if not row then return false end

    local tile = row[x]
    if not tile then return false end

    return tile.type == "W"
end

function Chest.new(data)
    local Renderable = Registry.resolve("components", "renderable")
    local Position   = Registry.resolve("components", "position")
    local Interactable = Registry.resolve("components", "interactable")
    local LootTable = Registry.resolve("components", "loot_table")
    local Object = Registry.resolve("components", "object")
    local PlacementRules = Registry.resolve("components", "placement_rules")

    local CoinItem = Registry.resolve("prefabs", "coin")
    local Dagger = Registry.resolve("prefabs", "dagger")
    local Buckler = Registry.resolve("prefabs", "buckler")
    local LuckyCharm = Registry.resolve("prefabs", "lucky_charm")
    local HealthPotion = Registry.resolve("prefabs", "health_potion")
    local PoisonVial = Registry.resolve("prefabs", "poison_vial")

    local obj = Object.new({
        name = "Chest",
        type = "container",
        collides = true,
        position = Position.new({ x = (data.x or 0), y = (data.y or 0) }),

        renderable = Renderable.new({
            glyph = "C",
            sprite = {
                x = 2, y = 0,
                resolution = 16
            }
        }),
    })

    obj.placement_rules = PlacementRules.new({
        valid_placement = function(x, y, map)
            if map.tiles[y][x].type ~= "X" then
                return false
            end

            local walls = {
                TL = isWall(map, x - 1, y - 1),
                TC = isWall(map, x    , y - 1),
                TR = isWall(map, x + 1, y - 1),
                ML = isWall(map, x - 1, y    ),
                MC = isWall(map, x    , y    ),
                MR = isWall(map, x + 1, y    ),
                BL = isWall(map, x - 1, y + 1),
                BC = isWall(map, x    , y + 1),
                BR = isWall(map, x + 1, y + 1),
            }
            
            local corners = {
                TL = walls.TL and walls.TC and walls.ML,
                TR = walls.TR and walls.TC and walls.MR,
                BL = walls.BL and walls.BC and walls.ML,
                BR = walls.BR and walls.BC and walls.MR
            }

            if corners.TL or corners.TR or corners.BL or corners.BR then
                if math.random(0, 99) < 10 then
                    return true
                end
            end
            return false
        end
    })
    obj.loot_table = LootTable.new({
        valid_items = {
            CoinItem,
            Dagger,
            Buckler,
            LuckyCharm,
            HealthPotion,
            PoisonVial
        }
    })
    obj.interactable = Interactable.new({
        interact_func = function(entity, e)
            local actor = e.actor

            if not actor or not actor.ui then
                return
            end

            if entity.first_open then -- generate loot table on the first time the chest is opened
                Events.emit("generate_loot_table", {
                    container = entity
                })
                entity.first_open = false
            end

            if actor.ui.chest_open and actor.ui.chest_target == entity then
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
            actor.ui.chest_target = entity
            actor.ui.inventory_focus = "chest"
            clamp_chest_slot(actor, entity)
        end,
    })
    obj.first_open = true

    return obj 
end

-- create UI element
UI.register("chest_inventory", {
    order = 25,
    title = function(context)
        local ui = context.player.ui
        local title = ui.chest_target.name or "Chest"
        return ui.inventory_focus == "chest" and (title .. " *") or title
    end,
    width = 24,
    height = 7,
    consume_actions = { "ui_up", "ui_down", "interact" },
    active = function(context)
        return context.player.ui.inventory_focus == "chest"
    end,
    actions = {
        ui_left = function(context) UIActions.focus_inventory(context, "player") end,
        ui_right = function(context) UIActions.focus_inventory(context, "chest") end,
        ui_cancel = function(context) UIActions.close_chest(context) end,
        inventory_drop = function(context) UIActions.close_chest(context) end,
        inventory_toggle = function(context) UIActions.close_chest(context, false) end,
    },
    column = "right",
    position = function(_, _, widgets)
        return UI.right_column_start_x(), UI.align_y_with(widgets, "inventory", UI.below(widgets, "status"))
    end,
    visible = function(context)
        local player = context.player

        return player
            and player.ui
            and player.ui.chest_open
            and player.ui.chest_target
            and player.ui.chest_target.loot_table
            and player.ui.chest_target.loot_table.inventory
    end,
    children = function(context)
        local player = context.player
        local chest = player.ui.chest_target

        return UI.inventory_children(chest.loot_table.inventory.items, player.ui.chest_selected_slot, {
            active = player.ui.inventory_focus == "chest",
            control = function(index, item) return UIActions.inventory_control(index, item, "chest") end,
        })
    end
})

Registry.register("prefabs", "chest", Chest)

return Chest
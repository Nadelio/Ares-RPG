local Registry = require("core.registry")
local TableUtils = require("core.utils.table_utils")
local Item = {}

function Item.new(data)
    data = data or {}
    TableUtils.assert_data_only(data.triggers or {}, "item.triggers")

    local range = data.range
    local atk_speed = data.atk_speed
    local accuracy = data.accuracy
    if data.item_type == "weapon" then
        range = range or { 1, 1 }
        if atk_speed == nil then atk_speed = 0 end
        if accuracy == nil then accuracy = 100 end
    end
    if range ~= nil then
        assert(type(range) == "table" and type(range[1]) == "number"
            and type(range[2]) == "number" and range[1] >= 1
            and range[1] % 1 == 0 and range[2] >= range[1]
            and range[2] % 1 == 0, "Weapon range must be { min, max } positive integers")
        range = { range[1], range[2] }
    end
    if atk_speed ~= nil then
        assert(type(atk_speed) == "number" and atk_speed >= 0 and atk_speed % 1 == 0,
            "Weapon atk_speed must be a non-negative integer")
    end
    if accuracy ~= nil then
        assert(type(accuracy) == "number" and accuracy >= 0 and accuracy % 1 == 0,
            "Weapon accuracy must be a non-negative integer")
    end

    local Renderable = Registry.resolve("components", "renderable")
    local italics = false
    if data.rarity then
        if data.rarity == "cursed" then
            italics = true
        end
    else
        italics = true
    end
    
    return {
        name = data.name or "Unknown Item",
        description = data.description or "",
        rarity = data.rarity or "cursed",

        bonuses = data.bonuses or {},

        size = data.size or 1,

        consumable = data.consumable or false,
        item_type = data.item_type,
        item_subtype = data.item_subtype,
        range = range,
        atk_speed = atk_speed,
        accuracy = accuracy,
        equipment_slots = data.equipment_slots or {},
        assigned_slot = nil,
        tags = data.tags or {},
        advantage_tags = data.advantage_tags or {},
        disadvantage_tags = data.disadvantage_tags or {},
        resistance_tags = data.resistance_tags or {},
        vulnerability_tags = data.vulnerability_tags or {},

        equipped = false,
        dropped = false,
        owner_id = data.owner_id,

        triggers = data.triggers or {},

        renderable = data.renderable or Renderable.new({ glyph = "?",  italics = italics })
    }
end

Registry.register("components", "item", Item)

return Item
local Registry = require("core.registry")

local Stats = {}

local EntityStates = {
    DEAD = 0,
    ALIVE = 1,
}

Stats.definitions = {
    { key = "health", label = "HP", current = true, current_mode = "remaining" },
    { key = "capacity", label = "LOAD", current = true, current_mode = "usage" },
    { key = "movement", label = "MOVE" },
    { key = "attack", label = "ATK" },
    { key = "defense", label = "DEF" },
    { key = "luck", label = "LUCK" },
    { key = "level", label = "LVL" },
    { key = "coins", label = "MNY" }
}

Stats.equipment_slot_counts = {
    ring = 10,
    bracelet = 2,
    necklace = 1,
    chest = 1,
    arm = 1,
    shoe = 1,
    leg = 1,
    head = 1,
    face = 1,
    eye = 2,
    back = 1,
    main_hand = 1,
    off_hand = 1,
}

Stats.equipment_slot_names = {
    ring = "Ring",
    bracelet = "Bracelet",
    necklace = "Necklace",
    chest = "Chest",
    arm = "Arm",
    shoe = "Shoe",
    leg = "Leg",
    head = "Head",
    face = "Face",
    eye = "Eye",
    back = "Back",
    main_hand = "Main Hand",
    off_hand = "Off Hand",
}

local function add_slots(equipment_slots, family, count)
    if count == 1 then
        table.insert(equipment_slots, family)
    else
        for index = 1, count do
            table.insert(equipment_slots, family .. "_" .. index)
        end
    end
end

function Stats.resolve_equipment_slots(item)
    local slots = {}

    for _, slot in ipairs(item and item.equipment_slots or {}) do
        slot = tostring(slot):lower():gsub("-", "_")
        if slot == "braclet" then slot = "bracelet" end
        if slot == "eyes" then slot = "eye" end
        if slot == "shoes" then slot = "shoe" end
        if slot == "legs" then slot = "leg" end

        local count = Stats.equipment_slot_counts[slot]
        if count then
            add_slots(slots, slot, count)
        else
            table.insert(slots, slot)
        end
    end

    if #slots == 0 and item and item.item_type then
        local item_type = tostring(item.item_type):lower():gsub("-", "_")
        if item_type == "braclet" then item_type = "bracelet" end
        if item_type == "eyes" then item_type = "eye" end
        if item_type == "shoes" then item_type = "shoe" end
        if item_type == "legs" then item_type = "leg" end
        local count = Stats.equipment_slot_counts[item_type]

        if item_type == "weapon" then
            table.insert(slots, "main_hand")
        elseif item_type == "shield" then
            table.insert(slots, "off_hand")
        elseif count then
            add_slots(slots, item_type, count)
        end
    end

    return slots
end

function Stats.find_available_equipment_slot(stats, item)
    stats.equipment = stats.equipment or {}

    for _, slot in ipairs(Stats.resolve_equipment_slots(item)) do
        if not stats.equipment[slot] then
            return slot
        end
    end

    return nil
end

Stats.definition_map = {}

for _, definition in ipairs(Stats.definitions) do
    Stats.definition_map[definition.key] = definition
end

function Stats.get_definition(stat)
    return Stats.definition_map[stat]
end

function Stats.new(data)
    data = data or {}

    return {
        base = {
            health = data.health or 0,
            movement = data.movement or 0,
            luck = data.luck or 0,
            defense = data.defense or 0,
            attack = data.attack or data.unarmed_atk or 0,
            capacity = data.capacity or 1,
            level = data.level or 1,
            coins = data.coins or 0,
        },

        bonuses = {},

        current_state = EntityStates.ALIVE,

        current = {
            health = data.health or 0,
            capacity = data.capacity or 0,
            movement = data.movement or 0
        },

        equipped_items = {},
        equipment = {},

        class = data.class or "None",
        name = data.name or "Unknown"
    }
end

Registry.register("components", "stats", Stats)

return Stats
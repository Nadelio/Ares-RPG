local Registry = require("core.registry")

local Combat = {}

local current_turn = 0

function Combat.get_weapon(entity)
    local equipment = entity and entity.stats and entity.stats.equipment
    local weapon = equipment and equipment.main_hand
    if weapon and weapon.equipped and weapon.item_type == "weapon" then
        return weapon
    end
end

function Combat.get_range(entity)
    local weapon = Combat.get_weapon(entity)
    local range = weapon and weapon.range
    if range then return range[1], range[2] end
    return 1, 1
end

local function has_effect(entity, id)
    for _, effect in ipairs(entity.status_effects or {}) do
        if effect.id == id then
            return true
        end
    end
    return false
end

local function collect_enemy_tags(entity)
    local tags = {}
    if type(entity.enemy_tag) == "string" and entity.enemy_tag ~= "" then
        table.insert(tags, entity.enemy_tag)
    end
    if type(entity.enemy_tags) == "table" then
        for _, tag in ipairs(entity.enemy_tags) do
            table.insert(tags, tag)
        end
    end
    if type(entity.tags) == "table" then
        for _, tag in ipairs(entity.tags) do
            table.insert(tags, tag)
        end
    end
    return tags
end

local function contains_tag(tags, tag)
    for _, candidate in ipairs(tags) do
        if candidate == tag then
            return true
        end
    end
    return false
end

local function tag_has_any(tags, candidates)
    for _, candidate in ipairs(candidates or {}) do
        if contains_tag(tags, candidate) then
            return true
        end
    end
    return false
end

local function distance_between(attacker, defender)
    if not attacker or not attacker.position or not defender or not defender.position then
        return math.huge
    end

    return math.abs(attacker.position.x - defender.position.x)
        + math.abs(attacker.position.y - defender.position.y)
end

function Combat.can_attack(attacker, defender)
    if not attacker or not defender or attacker == defender then
        return false
    end

    if not attacker.stats or not defender.stats then
        return false
    end

    if attacker.dead or defender.dead then
        return false
    end

    if (attacker.stats.current.health or 0) <= 0 or (defender.stats.current.health or 0) <= 0 then
        return false
    end

    if (attacker.attack_ready_turn or 0) > current_turn then
        return false
    end
    local min_range, max_range = Combat.get_range(attacker)
    local distance = distance_between(attacker, defender)
    return distance >= min_range and distance <= max_range
end

function Combat.calculate_damage(attacker, defender)
    local StatSystem = Registry.resolve("systems", "stats")
    local ClassSystem = Registry.resolve("systems", "class")
    local attack = StatSystem.get(attacker.stats, "attack")
    local defense = StatSystem.get(defender.stats, "defense")
    local enemy_tags = collect_enemy_tags(defender)
    local damage_modifier = 0

    for _, tag in ipairs(enemy_tags) do
        if ClassSystem.has_advantage(attacker, tag) then
            damage_modifier = damage_modifier + 1
        elseif ClassSystem.has_disadvantage(attacker, tag) then
            damage_modifier = damage_modifier - 1
        end
    end

    for _, item in ipairs(attacker.stats.equipped_items or {}) do
        if tag_has_any(enemy_tags, item.advantage_tags) then
            damage_modifier = damage_modifier + 1
        elseif tag_has_any(enemy_tags, item.disadvantage_tags) then
            damage_modifier = damage_modifier - 1
        end
    end

    local attacker_tags = collect_enemy_tags(attacker)
    for _, item in ipairs(defender.stats.equipped_items or {}) do
        if tag_has_any(attacker_tags, item.resistance_tags) then
            damage_modifier = damage_modifier - 1
        elseif tag_has_any(attacker_tags, item.vulnerability_tags) then
            damage_modifier = damage_modifier + 1
        end
    end

    if has_effect(attacker, "weakened") then
        damage_modifier = damage_modifier - 1
    end
    if has_effect(attacker, "strengthened") then
        damage_modifier = damage_modifier + 1
    end

    return math.max(1, attack - defense + damage_modifier)
end

function Combat.init(Events, world, map, logger)
    local ItemEffectSystem = Registry.resolve("systems", "item_effects")
    current_turn = 0

    Events.on("turn_end", function()
        current_turn = current_turn + 1
    end, 150)

    Events.on("attack", function(e)
        if not Combat.can_attack(e.attacker, e.target) then
            e.cancelled = true
            return
        end

        local weapon = Combat.get_weapon(e.attacker)
        local accuracy = weapon and weapon.accuracy or 100
        local speed = weapon and weapon.atk_speed or 0
        local hits = math.floor(accuracy / 100)
        local remainder = accuracy % 100
        if remainder > 0 and math.random(100) <= remainder then
            hits = hits + 1
        end
        e.hit_count = hits
        e.damage_per_hit = Combat.calculate_damage(e.attacker, e.target)
        e.damage = e.damage_per_hit * hits
        if speed > 0 then
            e.attacker.attack_ready_turn = current_turn + speed + 1
        end
    end, 200)

    Events.on("attack", function(e)
        if e.cancelled or (e.damage or 0) <= 0 then
            return
        end

        for _ = 1, e.hit_count do
            for _, item in ipairs(e.attacker.stats.equipped_items or {}) do
                ItemEffectSystem.trigger(Events, item, "on_hit", {
                    item = item,
                    owner = e.attacker,
                    attacker = e.attacker,
                    target = e.target,
                    damage = e.damage_per_hit,
                    event = e,
                })
            end
        end
    end, 50)
end

Registry.register("systems", "combat", Combat)

return Combat
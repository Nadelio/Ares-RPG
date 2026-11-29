# Combat for Mods

Core combat resolves `attack` events from an attacker against a target. Both
entities must have stats, positive current health and positions. They must be
distinct, alive, in range, and off cooldown. Invalid attacks are cancelled.
Combat has no built-in line-of-sight check.

```lua
local result = Events.emit("attack", {
    attacker = attacker,
    target = target,
})
if not result.cancelled then
    print(result.hit_count, result.damage_per_hit, result.damage)
end
```

The core handler calculates the damage, an input `damage` value is not a way
to specify fixed damage. For direct damage, use the separate `damage` event
described in the [event reference](../references/events.md#damage).

## Weapon traits

Only an equipped `item_type = "weapon"` in `stats.equipment.main_hand`
determines these traits. Other equipped items can still supply bonuses and
combat tag modifiers. Without a main-hand weapon, attacks use the same
defaults as a new weapon:

| Field | Default | Meaning |
|---|---|---|
| `range` | `{ 1, 1 }` | Inclusive minimum and maximum Manhattan tile distance, both must be positive integers, with max >= min |
| `accuracy` | `100` | Non-negative integer percentage, every full 100 guarantees a hit, and the remainder is the chance of one extra hit |
| `atk_speed` | `0` | Non-negative integer number of full turns to wait after an attack |

For example, `accuracy = 250` gives two guaranteed hits and a 50% chance of
a third, `0` always misses. A miss still starts the cooldown. With
`atk_speed = 1`, the next full turn must pass before attacking again,
`0` imposes no cooldown. Cooldown belongs to the attacker, so changing weapons
does not bypass it.

For each hit, the attack uses the same calculated per-hit damage. Total
damage is `damage_per_hit * hit_count`. Weapon range is highlighted on the
map, and the selection cursor can reach its maximum distance. Normal
non-attack interactions still require an adjacent tile, including diagonals.

Mods can resolve the combat system for queries:

```lua
local Combat = Registry.resolve("systems", "combat")
local weapon = Combat.get_weapon(attacker) -- main-hand weapon, or nil
local min_range, max_range = Combat.get_range(attacker)
local allowed = Combat.can_attack(attacker, target)
local per_hit = Combat.calculate_damage(attacker, target)
```

`calculate_damage` does not validate range or cooldown, roll accuracy, or
apply damage, use `attack` for a complete attack.

## Damage and matchup tags

Per-hit damage starts with effective attack minus effective defense (base plus
bonuses), applies the modifiers below, and is clamped to at least 1:

* Each defender tag in the attacker's class `favored_enemy_tags` adds 1.
  Each tag in `disfavored_enemy_tags` subtracts 1. If a tag is in both,
  the favored match takes precedence.
* Each equipped attacker item adds 1 if any defender tag matches its
  `advantage_tags`, otherwise subtracts 1 if any matches its
  `disadvantage_tags`.
* Each equipped defender item subtracts 1 if any attacker tag matches its
  `resistance_tags`, otherwise adds 1 if any matches its
  `vulnerability_tags`.
* An attacker with the `weakened` status subtracts 1, `strengthened` adds 1.
  Their presence matters, not their stack count.

An entity's combat tags come from `enemy_tag`, `enemy_tags`, and `tags`.
These lists are combined without deduplication, so repeating a tag can repeat
a class modifier. Item `tags` are metadata and are not compared automatically.

```lua
local enemy = world:add({
    name = "Example Beast",
    position = Position.new({ x = 5, y = 5 }),
    stats = Stats.new({ health = 10, attack = 3, defense = 1 }),
    enemy_tags = { "beast" },
})
```

## Events, death, and effects

Attack processing runs in descending event priority: the core combat handler
validates and calculates at `200`, health applies total damage at `100`,
and equipped-item `on_hit` triggers run at `50`. A mod listening between
these priorities should account for those stages and cancellation. The
[event reference](../references/events.md#attack) lists the payload fields.

When health reaches zero, the health system marks the entity dead, prevents
movement and attacks, and emits `death`. The death handler makes the entity
non-colliding, changes its glyph to `%`, and replaces its interactions with
searching its remains. If the entity has an inventory, it becomes the
`loot_table.inventory` used by the search UI. The core death handler also
requests loot generation once.

> [!WARNING]
> The current loot generator chooses from `loot_table.valid_items` without
> checking whether it is empty. A death can therefore fail during loot
> generation if no valid item prefabs are configured.

Core supports `regeneration`, `poison`, `weakened`, and `strengthened`
statuses. For their data and item triggers, see
[Custom Status Effects](./custom_status_effects.md).

# Events

## Engine
### `tick`
This event is emitted every time the `update()` function is called by Love2D\
Parameters:
- `entity`, the entity that should be affected by the tick (by default this is the player)

### `shutdown`
This event is emitted whenever the game is shutting down\
Parameters: None

## InputSystem
### `input`
This event is emitted once per update for each queued keypressed event in Love2D\
Parameters:
- `key`, the raw key combo pressed (e.g. `"e"`, `"ctrl+z"`)
- `actions`, a set of input action names the keypress matched (e.g. `e.actions["interact"] == true`), as registered in `core.input_map` (see [Custom Inputs/Keybinds](../core/custom_inputs.md))
- `entity`, the entity that should be affected by keypress (by default this is the player)

## HealthSystem
### `death`
Emitted when attack or direct damage first reduces an entity's health to zero.
The entity is marked dead before the event, core then prepares searchable remains.\
Parameters:
- `entity`, the entity that died
- `killer` and `attacker`, the attack's attacker or the `damage` event's `source` when supplied
- `damage`, the amount that caused death
- `cause`, such as `"attack"` or `"poison"`

The built-in poison status passes a `source_id` number as its damage source,
so `killer`/`attacker` are not necessarily entity tables.

### `heal`
Request healing for an entity with stats. The result is capped at maximum
health, healing does not clear a death flag. A negative amount is treated as
damage.\
Parameters:
- `target`, the entity receiving healing
- `amount`, the amount of health the entity is healing, defaults to `0`

### `damage`
Apply direct damage without an attack roll, range check, or weapon cooldown.
The health handler ignores non-positive amounts and emits `death` if needed.\
Parameters:
- `target`, the entity taking damage
- `amount`, the damage amount
- `source`, the source passed through as the killer on death (optional)
- `cause`, a cause string (optional)

## CombatSystem
### `attack`
Request an attack. The combat handler at priority `200` cancels invalid
attacks or calculates the following fields. Health applies total damage at
`100`, then item `on_hit` triggers run at `50`. A valid miss is not cancelled.\
Inputs:
- `attacker`, the attacking entity
- `target`, the defending entity

Outputs for valid attacks:
- `hit_count`, number of hits produced by accuracy
- `damage_per_hit`, calculated damage for one hit, even on a miss
- `damage`, total damage (`hit_count * damage_per_hit`)

An input `damage` value is overwritten by core combat. See
[Combat for Mods](../core/combat.md) for range, cooldown, accuracy, and modifiers.

## InventorySystem
### `inventory_add`
This event is emitted whenever an item is inserted directly into an entity's inventory.
> [!WARNING]
> This event is volatile and may delete items if the entity exceeds its carrying capacity.
> Use `inventory_pickup` if you want safer inventory behavior.

Parameters:
- `entity`, the entity receiving the item
- `item`, the item being added

### `inventory_remove`
This event is emitted whenever an item is removed directly from an inventory.
> [!WARNING]
> This event permanently deletes the item.
> Use `inventory_drop` if you want the item to be placed back into the world.

Parameters:
- `entity`, the entity losing the item
- `index`, the inventory slot to remove
- `map`, the current game map (optional, used when unequipping items)

### `inventory_pickup`
This event is emitted whenever an entity picks up an item object from the world. If the entity exceeds its carrying capacity, an `inventory_drop` event is emitted automatically.\
Parameters:
- `actor`, the entity picking up the item
- `target`, the world object being picked up
- `map`, the current game map

### `inventory_drop`
This event is emitted whenever an entity drops an item into the world. The item is removed from the inventory and converted into an interactable world object.\
Parameters:
- `entity`, the entity dropping the item
- `index`, the inventory slot to drop
- `map`, the current game map

### `inventory_equip`
Attempt to equip an item from an inventory. If no eligible slot is free, the
event is cancelled with `reason = "No available equipment slot"`. A
consumable instead runs its `on_equip` trigger and is removed.\
Parameters:
- `entity`, the entity equipping the item
- `index`, the inventory slot containing the item
- `map`, the current game map (optional, currently reserved for carry-capacity checks)

### `inventory_unequip`
Unequip an item, remove its bonuses, and release its equipment slot.\
Parameters:
- `entity`, the entity unequipping the item
- `index`, the inventory slot containing the item
- `map`, the current game map (optional, currently reserved for carry-capacity checks)

See [Creating Custom Items](../core/custom_items.md#equipment-slots) for slot
families, selection, and trigger contexts.

## StatusSystem
### `status_apply`
Apply or refresh status data. Parameters are `target`, optional `source`, and
`effect`. Missing targets/effects and dead targets cause cancellation. On
success, `effect` is replaced with the stored status and `status_applied` is
emitted.

### `status_applied`, `status_turn`, `status_removed`
Lifecycle notifications carry `target` and `effect`, `status_applied` also
carries `source` when supplied. `status_turn` runs during `turn_end` before
duration is decremented, `status_removed` follows expiration. See
[Custom Status Effects](../core/custom_status_effects.md).

## MovementSystem
> [!NOTE]
> Systems may cancel movement by setting `cancelled = true` before the `MovementSystem` executes.
### `move`
This event is emitted whenever an entity attempts to move.
Movement rules are validated before the entity position is updated.
If movement is blocked, the event is cancelled.\
Parameters:
- `entity`, the entity attempting to move
- `dx`, the horizontal movement amount
- `dy`, the vertical movement amount
- `cancelled`, whether movement has been cancelled (optional)

## InteractionSystem
### `interact`
Attempt an interaction with a target. Non-attack interactions require an
adjacent tile, eligible attacks may use weapon range. Multiple valid choices
may open an interaction menu and set `pending`.\
Parameters:
- `actor`, the entity that is interacting
- `target`, the interactable the `actor` is interacting with

## TurnSystem
### `turn_commit`
This event is emitted whenever the player commits their turn (by default, this is done via the `enter` key)\
Parameters:
- `entity`, the entity whose turn it is (this should pretty much always be the player)
- `actions`, the array of actions for the turn
- `map`, the current game map

## PreviewSystem
### `preview_request`
This event is emitted whenever the game wants to recompute the turn preview and entity ghost(s)\
Parameters:
- `entity`, the entity whose turn it is (this should be the player most often)
- `actions`, the array of actions for the turn

## LevelSystem
### `experience_gain`
This event is emitted whenever an entity gains experience from movement, interaction, healing, taking damage, kills, or any custom system that awards XP\
Parameters:
- `entity`, the entity receiving the experience
- `amount`, the numeric amount of XP being awarded
- `reason`, an optional reason string such as `move`, `interact`, `heal`, `damage_taken`, or `kill`

### `level_up`
This event is emitted whenever an entity levels up\
Parameters:
- `entity`, the entity that leveled up
- `amount`, the amount of levels the entity gained
- `previous_level`, the entity level before the gain
- `new_level`, the entity level after the gain
- `reason`, the source reason for the XP gain that triggered the level-up

## ClassSystem
### `class_assign`
This event is emitted whenever an entity selects a class definition\
Parameters:
- `entity`, the entity receiving the class
- `class`, the class id or display name to resolve

### `class_choose_stat`
This event is emitted whenever one or more pending class stat choices are chosen\
Parameters:
- `entity`, the entity spending the choice
- `stat`, one of the class's allowed `level_up_stats`
- `amount`, optional positive integer amount to spend, defaults to `1`

### `class_learn_skill`
This event is emitted whenever an entity selects a pending skill choice and/or learns a class skill\
Parameters:
- `entity`, the entity learning the skill
- `skill`, the class skill id

### `class_learn_spell`
This event is emitted whenever an entity consumes one pending skill choice and/or learns a class spell\
Parameters:
- `entity`, the entity learning the spell
- `spell`, the class spell id

### `class_learn_mastery`
This event is emitted whenever an entity consumes one pending mastery choice and/or learns a class mastery skill\
Parameters:
- `entity`, the entity learning the mastery
- `mastery`, the class mastery id
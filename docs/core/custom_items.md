# Creating Custom Items

Items contain data, systems apply their bonuses and emit their triggers. Register
an item prefab in your mod's `prefabs/` directory:

```lua
-- prefabs/long_spear.lua
local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("long_spear", {
    name = "Long Spear",
    description = "A weapon with a longer reach.",
    rarity = "uncommon",
    glyph = ")",
    size = 1,
    item_type = "weapon",
    item_subtype = "spear",
    range = { 2, 3 },
    accuracy = 150,
    atk_speed = 1,
    bonuses = { attack = 2 },
    tags = { "piercing" },
    advantage_tags = { "beast" },
})
```

The registration name must match the Lua filename. Resolve the prefab and
instantiate it with `Registry.resolve("prefabs", "long_spear").new({})`.
The optional table passed to `new` overrides template fields.

| Field | Default | Purpose |
|---|---|---|
| `name`, `description` | `"Unknown Item"`, `""` | Display text |
| `rarity` | `"cursed"` | Rarity key such as `"common"` or `"uncommon"` |
| `size` | `1` | Carrying capacity used |
| `bonuses` | `{}` | Stat bonuses while equipped |
| `consumable` | `false` | Use and remove the item rather than equip it |
| `item_type`, `item_subtype` | `nil` | Slot category and optional descriptive subtype |
| `equipment_slots` | `{}` | Alternative eligible slots, overriding `item_type` slot selection |
| `tags` | `{}` | Item metadata for mods, core combat does not match these tags |
| `advantage_tags`, `disadvantage_tags` | `{}` | Opponent entity tags affecting outgoing damage |
| `resistance_tags`, `vulnerability_tags` | `{}` | Attacker entity tags affecting incoming damage |
| `triggers` | `{}` | Declarative event descriptors |

`glyph` is a convenience supported by `ItemPrefab.define`. When using
`Item.new` directly, supply a `renderable` instead. For weapon `range`,
`accuracy`, and `atk_speed`, see [Combat](./combat.md#weapon-traits).

## Equipment slots

For ordinary equipment, `item_type = "weapon"` selects `main_hand`, and
`"shield"` selects `off_hand`. A slot family can also be used as an
`item_type`:

| Slot family | Capacity | Concrete keys in `stats.equipment` |
|---|---:|---|
| `ring` | 10 | `ring_1` through `ring_10` |
| `bracelet` | 2 | `bracelet_1`, `bracelet_2` |
| `eye` | 2 | `eye_1`, `eye_2` |
| `necklace`, `chest`, `arm`, `shoe`, `leg`, `head`, `face`, `back` | 1 each | Same as family |
| `main_hand`, `off_hand` | 1 each | Same as family |

`equipment_slots` is an ordered list of alternatives, not a list of slots
occupied simultaneously. A family such as `"ring"` expands into its numbered
slots, a concrete key such as `"ring_3"` selects just that slot. For example:

```lua
equipment_slots = { "main_hand", "off_hand" }
```

The first free slot is assigned to `item.assigned_slot` and
`entity.stats.equipment[slot]`. Custom slot names are accepted as distinct
keys. Use the built-in keys above when an item should compete for those slots.
Equipment with neither a supported `item_type` nor `equipment_slots` cannot
be equipped. Consumables bypass slots and are removed after their `on_equip`
trigger. The player's backpack is initialized separately and does not occupy a
listed slot.

Use the inventory events instead of changing equipment tables directly:

```lua
local result = Events.emit("inventory_equip", {
    entity = player,
    index = inventory_index,
    map = map,
})
if result.cancelled then
    print(result.reason) -- "No available equipment slot"
end
```

Unequipping, dropping, or removing equipped items frees the slot and removes
their bonuses. An occupied slot is not automatically replaced. `index` refers
to the inventory list, not the equipment slot.

## Item triggers

`triggers` contains lists of data-only descriptors: each has an `event`, an
optional `data` payload, and optional `bindings` from the trigger context.
Functions, userdata, threads, and cyclic tables are not allowed in trigger
data. The available trigger contexts are:

| Trigger | Context fields |
|---|---|
| `on_equip`, `on_unequip` | `item`, `owner`, `entity`, `event` |
| `on_interact` | `item`, `owner`, `actor`, `target` (world item object), `event` |
| `on_hit` | `item`, `owner`, `attacker`, `target`, `damage`, `event` |

For `on_hit`, `damage` is the calculated damage **per hit** and `event` is the
original attack event. Triggers run once per hit for each equipped item when
the attack's total damage is positive, after health damage is applied. They
may therefore run after a fatal hit. `status_apply` rejects dead targets.
The [status effect guide](./custom_status_effects.md#applying-status-effects-from-items)
shows a complete descriptor.

See also [Combat](./combat.md), [Inventory events](../references/events.md#inventorysystem),
and [Using core prefabs](../integrating_with_core.md#using-core-prefabs).
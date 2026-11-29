local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("poison_vial", {
    name = "Poison Vial",
    description = "A volatile dose that poisons its target.",
    rarity = "uncommon",
    glyph = "!",
    consumable = true,
    bonuses = {},
    triggers = {
        on_equip = {
            {
                event = "status_apply",
                data = {
                    effect = {
                        id = "poison",
                        name = "Poison",
                        duration = 3,
                        stacks = 1,
                        max_stacks = 3,
                        data = { damage_amount = 1 }
                    }
                },
                bindings = {
                    source = "owner",
                    target = "entity",
                }
            }
        }
    }
})

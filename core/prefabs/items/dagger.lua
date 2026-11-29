local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("dagger", {
    name = "Dagger",
    description = "A short blade that is easy to tuck away.",
    rarity = "common",
    glyph = ")",
    item_type = "weapon",
    item_subtype = "dagger",
    bonuses = { attack = 1 },
    tags = { "weapon", "blade" },
    advantage_tags = { "brute" },
    disadvantage_tags = { "construct", "machine" },
})

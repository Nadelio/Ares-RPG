local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("lucky_charm", {
    name = "Lucky Charm",
    description = "A trinket that seems to bend fortune slightly.",
    rarity = "uncommon",
    glyph = "*",
    item_type = "necklace",
    item_subtype = "charm",
    bonuses = { luck = 1 },
})

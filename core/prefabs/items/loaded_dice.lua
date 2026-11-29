local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("loaded_dice", {
    name = "Loaded Dice",
    description = "Weighted just enough to offend a fair table.",
    rarity = "rare",
    glyph = "*",
    item_type = "ring",
    item_subtype = "dice",
    bonuses = { luck = 2 },
})

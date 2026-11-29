local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("buckler", {
    name = "Buckler",
    description = "A small shield fit for one hand.",
    rarity = "common",
    glyph = "(",
    item_type = "shield",
    item_subtype = "buckler",
    bonuses = { defense = 1 },
    tags = { "armor", "shield" },
    resistance_tags = { "humanoid" },
    vulnerability_tags = { "brute" },
})

local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("travelers_coat", {
    name = "Traveler's Coat",
    description = "Light armor meant for long roads.",
    rarity = "common",
    glyph = "[",
    item_type = "chest",
    item_subtype = "coat",
    bonuses = { defense = 1 },
})

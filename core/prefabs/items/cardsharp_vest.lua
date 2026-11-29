local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("cardsharp_vest", {
    name = "Cardsharp Vest",
    description = "More pockets than protection, but still some protection.",
    rarity = "common",
    glyph = "[",
    item_type = "chest",
    item_subtype = "vest",
    bonuses = { defense = 1 },
})

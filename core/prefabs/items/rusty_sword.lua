local ItemPrefab = require("core.utils.item_prefab")

return ItemPrefab.define("rusty_sword", {
    name = "Rusty Sword",
    description = "A dependable blade for a new wanderer.",
    rarity = "common",
    glyph = ")",
    item_type = "weapon",
    item_subtype = "sword",
    bonuses = { attack = 2 },
    tags = { "weapon", "blade" },
    advantage_tags = { "undead" },
    disadvantage_tags = { "automaton" },
})

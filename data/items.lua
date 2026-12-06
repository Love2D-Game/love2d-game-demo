local Items = {
    healing_potion = {
        name = "Healing Potion",
        description = "Restores up to 30 HP.",
        type = "consumable",
        effect = {
            kind = "restore_hp",
            amount = 30,
        },
    },

    spirit_pill = {
        name = "Spirit Pill",
        description = "Restores up to 25 Qi.",
        type = "consumable",
        effect = {
            kind = "restore_qi",
            amount = 50,
        },
    },
    sect_key = {
        name = "Sect Key",
        description = "A key that lets you into the sect temple.",
        type = "key",
    },
}

return Items

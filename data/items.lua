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
        description = "Restores up to 20 Qi.",
        type = "consumable",
        effect = {
            kind = "restore_qi",
            amount = 20,
        },
    },

    
}

return Items

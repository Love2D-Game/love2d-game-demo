
-- systems/battle_data.lua
-- Stats and definitions for the JRPG battle system

local Data = {}

function Data.newPlayer()
    return {
        name = "Hero",

        level = 1,
        exp = 0,
        expNext = 100,

        maxHP = 100,
        hp = 100,

        maxMP = 40,
        mp = 40,

        attack = 25,
        defense = 10,
        magic = 5,
        speed = 15,

        defending = false
    }
end

function Data.newEnemies()
    return {
        {
            name = "sect leader",
            maxHP = 150,
            hp = 150,

            attack = 40,
            defense = 30,
            magic = 40,
            speed = 15,

            exp = 30,

            alive = true,
            defending = false
        }
    }
end

Data.skills = {
    {
        name = "Fire",
        cost = 10,
        power = 20
    },

    {
        name = "Heal",
        cost = 10,
        power = 15
    },

    {
        name = "Power Strike",
        cost = 20,
        power = 40
    }
}

Data.menuOptions = {
    "Attack",
    "Skill",
    "Item",
    "Defend"
}

return Data
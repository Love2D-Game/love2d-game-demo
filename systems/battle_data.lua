
-- systems/battle_data.lua
-- Stats and definitions for the JRPG battle system

local Data = {}

function Data.newPlayer()
    return {
        name = "Hero",

        level = 1,
        exp = 0,
        expNext = 100,

        maxHP = 120,
        hp = 120,

        maxMP = 40,
        mp = 40,

        attack = 25,
        defense = 10,
        magic = 20,
        speed = 15,

        gold = 0,
        defending = false
    }
end

function Data.newEnemies()
    return {
        {
            name = "Slime",
            maxHP = 70,
            hp = 70,

            attack = 18,
            defense = 5,
            magic = 5,
            speed = 8,

            exp = 30,
            gold = 10,

            alive = true,
            defending = false
        },

        {
            name = "Goblin",
            maxHP = 100,
            hp = 100,

            attack = 22,
            defense = 8,
            magic = 5,
            speed = 12,

            exp = 50,
            gold = 20,

            alive = true,
            defending = false
        }
    }
end

Data.skills = {
    {
        name = "Fire",
        cost = 8,
        power = 35
    },

    {
        name = "Heal",
        cost = 10,
        power = 35
    },

    {
        name = "Power Strike",
        cost = 5,
        power = 50
    }
}

Data.menuOptions = {
    "Attack",
    "Skill",
    "Item",
    "Defend"
}

return Data
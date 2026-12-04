
-- systems/battle.lua
-- Turn-based battle logic

local Data = require('systems.battle_data')
local Items = require("data.items")
local Inventory = require("systems.inventory")

local Battle = {}

local function addLog(battle, message)
    table.insert(battle.battleLog, message)

    -- Keep only the latest six messages
    if #battle.battleLog > 6 then
        table.remove(battle.battleLog, 1)
    end
end

local function randomDamage(base)
    local variance = math.random(85, 115) / 100
    return math.max(1, math.floor(base * variance))
end

local function physicalDamage(attacker, defender)
    local base = math.max(
        1,
        attacker.attack - defender.defense * 0.5
    )

    return randomDamage(base)
end

local function magicDamage(attacker, defender, power)
    local base = math.max(
        1,
        attacker.magic + power - defender.defense * 0.25
    )

    return randomDamage(base)
end

-- Defending reduces incoming damage by half
local function applyDamage(target, amount, defending)
    if defending then
        amount = math.max(1, math.floor(amount * 0.5))
    end

    target.hp = math.max(0, target.hp - amount)
    return amount
end

local function enemiesAlive(battle)
    for _, enemy in ipairs(battle.enemies) do
        if enemy.alive then
            return true
        end
    end

    return false
end

local function selectedTarget(battle)
    local enemy = battle.enemies[battle.selectedEnemy]

    if not enemy or not enemy.alive then
        addLog(battle, "Choose a living enemy.")
        return nil
    end

    return enemy
end

local function gainEXP(battle, amount)
    local player = battle.player
    local vitals = battle.vitals

    player.exp = player.exp + amount
    addLog(battle, "You gained " .. amount .. " EXP!")

    while player.exp >= player.expNext do
        player.exp = player.exp - player.expNext
        player.level = player.level + 1
        player.expNext = math.floor(player.expNext * 1.25)

        vitals.maxHp = vitals.maxHp + 20
        vitals.maxQi = vitals.maxQi + 5
        player.attack = player.attack + 4
        player.defense = player.defense + 2
        player.magic = player.magic + 3
        player.speed = player.speed + 1

        vitals.hp = vitals.maxHp
        vitals.qi = vitals.maxQi

        addLog(
            battle,
            "LEVEL UP! You are now Lv. "
                .. player.level .. "!"
        )
    end
end

local function victory(battle)
    battle.state = "victory"

    local totalEXP = 0

    for _, enemy in ipairs(battle.enemies) do
        totalEXP = totalEXP + enemy.exp
    end

    gainEXP(battle, totalEXP)

    addLog(battle, "Battle won!")
end

local function defeat(battle)
    battle.state = "defeat"
    addLog(battle, "You were defeated...")
end

local function defeatEnemy(battle, enemy)
    if enemy.hp <= 0 then
        enemy.hp = 0
        enemy.alive = false

        addLog(
            battle,
            enemy.name .. " was defeated!"
        )
    end
end

local function playerAttack(battle)
    local enemy = selectedTarget(battle)
    if not enemy then return false end

    local damage = physicalDamage(battle.player, enemy)

    if math.random() < 0.10 then
        damage = damage * 2
        addLog(battle, "CRITICAL HIT!")
    end

    damage = applyDamage(enemy, damage, enemy.defending)

    addLog(
        battle,
        battle.player.name .. " attacked "
            .. enemy.name .. " for "
            .. damage .. " damage!"
    )

    defeatEnemy(battle, enemy)
    return true
end

local function useSkill(battle)
    local skill = battle.skills[battle.selectedSkill]
    local player = battle.player
    local vitals = battle.vitals

    if vitals.qi < skill.cost then
        addLog(battle, "Not enough Qi!")
        return false
    end

    -- Healing does not require an enemy target
    if skill.name == "Heal" then
        vitals.qi = vitals.qi - skill.cost

        local amount = randomDamage(
            skill.power + player.magic
        )

        local previousHP = vitals.hp

        vitals.hp = math.min(
            vitals.hp + amount,
            vitals.maxHp
        )

        local healed = vitals.hp - previousHP

        addLog(
            battle,
            "You healed for " .. healed .. " HP!"
        )

        return true
    end

    local enemy = selectedTarget(battle)
    if not enemy then return false end

    vitals.qi = vitals.qi - skill.cost

    local damage = magicDamage(
        player,
        enemy,
        skill.power
    )

    damage = applyDamage(enemy, damage, enemy.defending)

    addLog(
        battle,
        "You used " .. skill.name
            .. " on " .. enemy.name
            .. " for " .. damage .. " damage!"
    )

    defeatEnemy(battle, enemy)
    return true
end

local function defend(battle)
    battle.player.defending = true

    addLog(
        battle,
        battle.player.name .. " is defending!"
    )
end

local function enemyTurn(battle, enemy)
    if not enemy.alive then return end

    -- An enemy's defense lasts until its next turn
    enemy.defending = false

    if math.random() < 0.20 then
        enemy.defending = true

        addLog(
            battle,
            enemy.name .. " is defending!"
        )

        return
    end

    local damage = physicalDamage(
        enemy,
        battle.player
    )

    damage = applyDamage(battle.vitals, damage, battle.player.defending)

    addLog(
        battle,
        enemy.name .. " attacked you for "
            .. damage .. " damage!"
    )

    if battle.vitals.hp <= 0 then
        defeat(battle)
    end
end

-- After a player action, enemies act by speed.
local function enemyPhase(battle)
    local order = {}

    for _, enemy in ipairs(battle.enemies) do
        if enemy.alive then
            table.insert(order, enemy)
        end
    end

    table.sort(order, function(a, b)
        return a.speed > b.speed
    end)

    for _, enemy in ipairs(order) do
        if battle.state ~= "battle" then
            break
        end

        enemyTurn(battle, enemy)
    end

    -- Player defense ends after enemy attacks
    battle.player.defending = false
end

local function finishPlayerTurn(battle)
    if not enemiesAlive(battle) then
        victory(battle)
    else
        enemyPhase(battle)
    end
end

local function performAction(battle)
    if battle.menuState == "main" then

        if battle.selectedMenu == 1 then
            if not playerAttack(battle) then
                return
            end

        elseif battle.selectedMenu == 2 then
            battle.menuState = "skills"
            return

        elseif battle.selectedMenu == 3 then
            battle.items = {}

            for itemId, quantity in pairs(battle.vitals.inventory) do
                local item = Items[itemId]

                if item and item.type == "consumable" and quantity > 0 then
                    table.insert(battle.items, {
                        id = itemId,
                        name = item.name,
                        quantity = quantity,
                    })
                end
            end

            table.sort(battle.items, function(a, b)
                return a.name < b.name
            end)

            if #battle.items == 0 then
                addLog(battle, "You don't have any consumable items!")
            else
                battle.menuState = "items"
                battle.selectedItem = 1
            end
            return

        elseif battle.selectedMenu == 4 then
            defend(battle)
        end

        finishPlayerTurn(battle)

    elseif battle.menuState == "skills" then
        if useSkill(battle) then
            battle.menuState = "main"
            finishPlayerTurn(battle)
        end
    end
end

local function saveAttempt(battle)
    local vitals = battle.vitals
    battle.attemptHp = vitals.hp
    battle.attemptQi = vitals.qi
    battle.attemptInventory = {}
    for itemId, quantity in pairs(vitals.inventory) do
        battle.attemptInventory[itemId] = quantity
    end
end

-- Start a brand-new battle
function Battle.new(player)
    local battle = {
        player = Data.newPlayer(),
        vitals = player,
        enemies = Data.newEnemies(),
        skills = Data.skills,
        menuOptions = Data.menuOptions,

        state = "battle",
        menuState = "main",

        selectedMenu = 1,
        selectedEnemy = 1,
        selectedSkill = 1,

        battleLog = {}
    }

    saveAttempt(battle)
    addLog(battle, "A battle begins!")
    return battle
end

-- Replay the encounter, keeping earned levels
function Battle.restart(battle)
    local vitals = battle.vitals
    if battle.state == "defeat" then
        vitals.hp = battle.attemptHp
        vitals.qi = battle.attemptQi
        for itemId in pairs(vitals.inventory) do
            vitals.inventory[itemId] = nil
        end
        for itemId, quantity in pairs(battle.attemptInventory) do
            vitals.inventory[itemId] = quantity
        end
    else
        saveAttempt(battle)
    end

    battle.player.exp = 0
    battle.player.defending = false

    battle.enemies = Data.newEnemies()

    battle.state = "battle"
    battle.menuState = "main"

    battle.selectedMenu = 1
    battle.selectedEnemy = 1
    battle.selectedSkill = 1

    battle.battleLog = {}
    addLog(battle, "A new battle begins!")
end

function Battle.keypressed(battle, key)

    -- Victory/defeat screen controls
    if battle.state ~= "battle" then
        if key == "return" then
            Battle.restart(battle)
        elseif key == "escape" then
            return "exit"
        end

        return
    end

    -- Main battle menu
    if battle.menuState == "main" then

        if key == "up" then
            battle.selectedMenu =
                battle.selectedMenu - 1

            if battle.selectedMenu < 1 then
                battle.selectedMenu = #battle.menuOptions
            end

        elseif key == "down" then
            battle.selectedMenu =
                battle.selectedMenu + 1

            if battle.selectedMenu > #battle.menuOptions then
                battle.selectedMenu = 1
            end

        elseif key == "left" then
            battle.selectedEnemy = math.max(
                1,
                battle.selectedEnemy - 1
            )

        elseif key == "right" then
            battle.selectedEnemy = math.min(
                #battle.enemies,
                battle.selectedEnemy + 1
            )

        elseif key == "return" or key == "z" then
            performAction(battle)

        elseif key == "escape" then
            return "exit"
        end

    elseif battle.menuState == "items" then
        if key == "up" then
            battle.selectedItem = (battle.selectedItem - 2) % #battle.items + 1
        elseif key == "down" then
            battle.selectedItem = battle.selectedItem % #battle.items + 1
        elseif key == "escape" or key == "x" then
            battle.menuState = "main"
        elseif key == "return" or key == "z" then
            local item = battle.items[battle.selectedItem]
            local used, message = Inventory.use(battle.vitals, item.id)
            addLog(battle, message)
            if used then
                battle.menuState = "main"
                finishPlayerTurn(battle)
            end
        end

    -- Skill selection menu
    elseif battle.menuState == "skills" then

        if key == "up" then
            battle.selectedSkill =
                battle.selectedSkill - 1

            if battle.selectedSkill < 1 then
                battle.selectedSkill = #battle.skills
            end

        elseif key == "down" then
            battle.selectedSkill =
                battle.selectedSkill + 1

            if battle.selectedSkill > #battle.skills then
                battle.selectedSkill = 1
            end

        elseif key == "escape" or key == "x" then
            battle.menuState = "main"

        elseif key == "return" or key == "z" then
            performAction(battle)
        end
    end
end

return Battle

-- main.lua
-- Simple JRPG Turn-Based Battle System
-- LÖVE2D

--------------------------------------------------
-- CONFIGURATION
--------------------------------------------------

local SCREEN_WIDTH = 1000
local SCREEN_HEIGHT = 700

local state = "battle"

local font
local smallFont

--------------------------------------------------
-- PLAYER
--------------------------------------------------

local player = {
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

--------------------------------------------------
-- SKILLS
--------------------------------------------------

local skills = {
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

--------------------------------------------------
-- ENEMIES
--------------------------------------------------

local enemies = {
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

        alive = true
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

        alive = true
    }
}

--------------------------------------------------
-- BATTLE STATE
--------------------------------------------------

local turnOrder = {}
local currentTurn = 1

local selectedEnemy = 1
local selectedSkill = 1

local menuOptions = {
    "Attack",
    "Skill",
    "Item",
    "Defend"
}

local selectedMenu = 1

local menuState = "main"

local battleLog = {}

local messageTimer = 0

--------------------------------------------------
-- UTILITY FUNCTIONS
--------------------------------------------------

local function addLog(message)

    table.insert(battleLog, message)

    -- Keep only the last 6 messages
    if #battleLog > 6 then
        table.remove(battleLog, 1)
    end

end


local function randomDamage(base)

    local variance = math.random(85, 115) / 100

    return math.floor(base * variance)

end


local function calculatePhysicalDamage(attacker, defender)

    local damage =
        attacker.attack
        - defender.defense * 0.5

    damage = math.max(damage, 1)

    return randomDamage(damage)

end


local function calculateMagicDamage(attacker, defender, power)

    local damage =
        attacker.magic
        + power
        - defender.defense * 0.25

    damage = math.max(damage, 1)

    return randomDamage(damage)

end


local function criticalHit()

    return math.random() < 0.10
end


local function getAliveEnemies()

    local result = {}

    for i, enemy in ipairs(enemies) do

        if enemy.alive then
            table.insert(result, enemy)
        end

    end

    return result

end


local function enemiesAlive()

    for _, enemy in ipairs(enemies) do

        if enemy.alive then
            return true
        end

    end

    return false

end


--------------------------------------------------
-- TURN ORDER
--------------------------------------------------

local function createTurnOrder()

    turnOrder = {}

    table.insert(turnOrder, player)

    for _, enemy in ipairs(enemies) do

        if enemy.alive then
            table.insert(turnOrder, enemy)
        end

    end

    table.sort(turnOrder, function(a, b)

        return a.speed > b.speed

    end)

end


--------------------------------------------------
-- LEVEL SYSTEM
--------------------------------------------------

local function gainEXP(amount)

    player.exp = player.exp + amount

    addLog("You gained " .. amount .. " EXP!")

    while player.exp >= player.expNext do

        player.exp = player.exp - player.expNext

        player.level = player.level + 1

        player.expNext =
            math.floor(player.expNext * 1.25)

        player.maxHP =
            player.maxHP + 20

        player.maxMP =
            player.maxMP + 5

        player.attack =
            player.attack + 4

        player.defense =
            player.defense + 2

        player.magic =
            player.magic + 3

        player.speed =
            player.speed + 1

        player.hp = player.maxHP
        player.mp = player.maxMP

        addLog("LEVEL UP! You are now Lv. " .. player.level .. "!")

    end

end


--------------------------------------------------
-- VICTORY
--------------------------------------------------

local function victory()

    state = "victory"

    local totalEXP = 0
    local totalGold = 0

    for _, enemy in ipairs(enemies) do

        totalEXP =
            totalEXP + enemy.exp

        totalGold =
            totalGold + enemy.gold

    end

    player.gold =
        player.gold + totalGold

    gainEXP(totalEXP)

    addLog("Battle won!")
    addLog("You received " .. totalGold .. " gold.")

end


--------------------------------------------------
-- DEFEAT
--------------------------------------------------

local function defeat()

    state = "defeat"

    addLog("You were defeated...")

end


--------------------------------------------------
-- PLAYER ATTACK
--------------------------------------------------

local function playerAttack()

    local enemy = enemies[selectedEnemy]

    if not enemy or not enemy.alive then
        return
    end

    local damage =
        calculatePhysicalDamage(player, enemy)

    local critical = criticalHit()

    if critical then

        damage = damage * 2

        addLog("CRITICAL HIT!")

    end

    enemy.hp =
        enemy.hp - damage

    addLog(
        player.name ..
        " attacked " ..
        enemy.name ..
        " for " ..
        damage ..
        " damage!"
    )

    if enemy.hp <= 0 then

        enemy.hp = 0
        enemy.alive = false

        addLog(enemy.name .. " was defeated!")

    end

end


--------------------------------------------------
-- SKILLS
--------------------------------------------------

local function useSkill()

    local skill = skills[selectedSkill]

    if player.mp < skill.cost then

        addLog("Not enough MP!")

        return false

    end

    player.mp =
        player.mp - skill.cost

    ------------------------------------------------
    -- HEAL
    ------------------------------------------------

    if skill.name == "Heal" then

        local amount =
            skill.power + player.magic

        amount =
            randomDamage(amount)

        player.hp =
            math.min(
                player.hp + amount,
                player.maxHP
            )

        addLog(
            "You healed for " ..
            amount ..
            " HP!"
        )

        return true

    end

    ------------------------------------------------
    -- DAMAGE SKILL
    ------------------------------------------------

    local enemy = enemies[selectedEnemy]

    if not enemy or not enemy.alive then
        return false
    end

    local damage =
        calculateMagicDamage(
            player,
            enemy,
            skill.power
        )

    enemy.hp =
        enemy.hp - damage

    addLog(
        "You used " ..
        skill.name ..
        " on " ..
        enemy.name ..
        " for " ..
        damage ..
        " damage!"
    )

    if enemy.hp <= 0 then

        enemy.hp = 0
        enemy.alive = false

        addLog(
            enemy.name ..
            " was defeated!"
        )

    end

    return true

end


--------------------------------------------------
-- DEFEND
--------------------------------------------------

local function defend()

    player.defending = true

    addLog(
        player.name ..
        " is defending!"
    )

end


--------------------------------------------------
-- ENEMY TURN
--------------------------------------------------

local function enemyTurn(enemy)

    if not enemy.alive then
        return
    end

    ------------------------------------------------
    -- 20% chance to defend
    ------------------------------------------------

    if math.random() < 0.2 then

        addLog(
            enemy.name ..
            " is defending!"
        )

        enemy.defending = true

        return

    end

    local damage =
        calculatePhysicalDamage(
            enemy,
            player
        )

    if player.defending then

        damage =
            math.floor(damage * 0.5)

    end

    player.hp =
        player.hp - damage

    addLog(
        enemy.name ..
        " attacked you for " ..
        damage ..
        " damage!"
    )

    if player.hp <= 0 then

        player.hp = 0

        defeat()

    end

end


--------------------------------------------------
-- TURN PROCESSING
--------------------------------------------------

local function nextTurn()

    player.defending = false

    ------------------------------------------------
    -- Remove dead enemies from turn order
    ------------------------------------------------

    createTurnOrder()

    ------------------------------------------------
    -- Find next alive actor
    ------------------------------------------------

    while true do

        if currentTurn > #turnOrder then

            currentTurn = 1

        end

        local actor =
            turnOrder[currentTurn]

        currentTurn =
            currentTurn + 1

        if actor == player then

            menuState = "main"

            return

        elseif actor and actor.alive then

            enemyTurn(actor)

            if state == "battle" then
                nextTurn()
            end

            return

        end

    end

end


--------------------------------------------------
-- PLAYER ACTION
--------------------------------------------------

local function performAction()

    if menuState == "main" then

        if selectedMenu == 1 then

            playerAttack()

        elseif selectedMenu == 2 then

            menuState = "skills"

            return

        elseif selectedMenu == 3 then

            addLog("You don't have any items!")

        elseif selectedMenu == 4 then

            defend()

        end

        ------------------------------------------------
        -- Check victory
        ------------------------------------------------

        if not enemiesAlive() then

            victory()

            return

        end

        nextTurn()

    elseif menuState == "skills" then

        if useSkill() then

            if not enemiesAlive() then

                victory()

                return

            end

            nextTurn()

        end

    end

end


--------------------------------------------------
-- LOVE LOAD
--------------------------------------------------

function love.load()

    love.window.setMode(
        SCREEN_WIDTH,
        SCREEN_HEIGHT
    )

    love.window.setTitle(
        "JRPG Battle System"
    )

    font =
        love.graphics.newFont(24)

    smallFont =
        love.graphics.newFont(18)

    math.randomseed(os.time())

    addLog("A battle begins!")

    createTurnOrder()

end


--------------------------------------------------
-- DRAW HELPERS
--------------------------------------------------

local function drawHPBar(
    x,
    y,
    width,
    height,
    hp,
    maxHP
)

    love.graphics.setColor(
        0.15,
        0.15,
        0.15
    )

    love.graphics.rectangle(
        "fill",
        x,
        y,
        width,
        height
    )

    local percent =
        math.max(
            hp / maxHP,
            0
        )

    love.graphics.setColor(
        0.2,
        0.8,
        0.2
    )

    love.graphics.rectangle(
        "fill",
        x,
        y,
        width * percent,
        height
    )

    love.graphics.setColor(1, 1, 1)

end


--------------------------------------------------
-- DRAW PLAYER
--------------------------------------------------

local function drawPlayer()

    love.graphics.setColor(
        0.2,
        0.4,
        1
    )

    love.graphics.rectangle(
        "fill",
        100,
        180,
        180,
        180
    )

    love.graphics.setColor(1, 1, 1)

    love.graphics.setFont(font)

    love.graphics.printf(
        player.name,
        100,
        370,
        180,
        "center"
    )

    love.graphics.setFont(smallFont)

    love.graphics.print(
        "Lv. " ..
        player.level,
        100,
        410
    )

    love.graphics.print(
        "HP",
        100,
        440
    )

    drawHPBar(
        140,
        440,
        180,
        20,
        player.hp,
        player.maxHP
    )

    love.graphics.print(
        player.hp ..
        " / " ..
        player.maxHP,
        140,
        465
    )

    love.graphics.print(
        "MP",
        100,
        500
    )

    drawHPBar(
        140,
        500,
        180,
        20,
        player.mp,
        player.maxMP
    )

    love.graphics.print(
        player.mp ..
        " / " ..
        player.maxMP,
        140,
        525
    )

end


--------------------------------------------------
-- DRAW ENEMIES
--------------------------------------------------

local function drawEnemies()

    local positions = {
        {
            x = 600,
            y = 150
        },

        {
            x = 780,
            y = 250
        }
    }

    for i, enemy in ipairs(enemies) do

        local pos =
            positions[i]

        if enemy.alive then

            if i == selectedEnemy then

                love.graphics.setColor(
                    1,
                    1,
                    0
                )

                love.graphics.rectangle(
                    "line",
                    pos.x - 10,
                    pos.y - 10,
                    120,
                    120
                )

            end

            love.graphics.setColor(
                0.8,
                0.2,
                0.2
            )

            love.graphics.rectangle(
                "fill",
                pos.x,
                pos.y,
                100,
                100
            )

            love.graphics.setColor(
                1,
                1,
                1
            )

            love.graphics.setFont(smallFont)

            love.graphics.printf(
                enemy.name,
                pos.x - 20,
                pos.y + 110,
                140,
                "center"
            )

            drawHPBar(
                pos.x,
                pos.y - 25,
                100,
                12,
                enemy.hp,
                enemy.maxHP
            )

        end

    end

end


--------------------------------------------------
-- DRAW MENU
--------------------------------------------------

local function drawMenu()

    local x = 50
    local y = 580

    love.graphics.setFont(font)

    if menuState == "main" then

        for i, option in ipairs(menuOptions) do

            if i == selectedMenu then

                love.graphics.setColor(
                    1,
                    1,
                    0
                )

                love.graphics.print(
                    "> " .. option,
                    x,
                    y + (i - 1) * 30
                )

            else

                love.graphics.setColor(
                    1,
                    1,
                    1
                )

                love.graphics.print(
                    option,
                    x + 25,
                    y + (i - 1) * 30
                )

            end

        end

    elseif menuState == "skills" then

        love.graphics.print(
            "Skills",
            x,
            y
        )

        for i, skill in ipairs(skills) do

            local text =
                skill.name ..
                "  MP: " ..
                skill.cost

            if i == selectedSkill then

                love.graphics.setColor(
                    1,
                    1,
                    0
                )

                love.graphics.print(
                    "> " .. text,
                    x,
                    y + i * 30
                )

            else

                love.graphics.setColor(
                    1,
                    1,
                    1
                )

                love.graphics.print(
                    text,
                    x + 25,
                    y + i * 30
                )

            end

        end

    end

    love.graphics.setColor(1, 1, 1)

end


--------------------------------------------------
-- DRAW BATTLE LOG
--------------------------------------------------

local function drawBattleLog()

    love.graphics.setColor(
        0,
        0,
        0,
        0.75
    )

    love.graphics.rectangle(
        "fill",
        400,
        500,
        550,
        160
    )

    love.graphics.setColor(
        1,
        1,
        1
    )

    love.graphics.setFont(
        smallFont
    )

    for i, message in ipairs(battleLog) do

        love.graphics.print(
            message,
            420,
            510 + (i - 1) * 23
        )

    end

end


--------------------------------------------------
-- DRAW VICTORY
--------------------------------------------------

local function drawVictory()

    love.graphics.setFont(
        font
    )

    love.graphics.printf(
        "VICTORY!",
        0,
        200,
        SCREEN_WIDTH,
        "center"
    )

    love.graphics.setFont(
        smallFont
    )

    love.graphics.printf(
        "Level: " ..
        player.level,
        0,
        250,
        SCREEN_WIDTH,
        "center"
    )

    love.graphics.printf(
        "Gold: " ..
        player.gold,
        0,
        280,
        SCREEN_WIDTH,
        "center"
    )

    love.graphics.printf(
        "Press ENTER to play again",
        0,
        350,
        SCREEN_WIDTH,
        "center"
    )

end


--------------------------------------------------
-- DRAW DEFEAT
--------------------------------------------------

local function drawDefeat()

    love.graphics.setFont(
        font
    )

    love.graphics.printf(
        "DEFEAT",
        0,
        200,
        SCREEN_WIDTH,
        "center"
    )

    love.graphics.setFont(
        smallFont
    )

    love.graphics.printf(
        "Press ENTER to restart",
        0,
        300,
        SCREEN_WIDTH,
        "center"
    )

end


--------------------------------------------------
-- LOVE DRAW
--------------------------------------------------

function love.draw()

    love.graphics.clear(
        0.08,
        0.08,
        0.12
    )

    if state == "battle" then

        drawPlayer()

        drawEnemies()

        drawMenu()

        drawBattleLog()

    elseif state == "victory" then

        drawVictory()

    elseif state == "defeat" then

        drawDefeat()

    end

end


--------------------------------------------------
-- KEYBOARD INPUT
--------------------------------------------------

function love.keypressed(key)

    ------------------------------------------------
    -- RESTART
    ------------------------------------------------

    if key == "return"
        and state ~= "battle" then

        -- Reset player

        player.hp =
            player.maxHP

        player.mp =
            player.maxMP

        player.exp = 0

        -- Reset enemies

        for _, enemy in ipairs(enemies) do

            enemy.hp =
                enemy.maxHP

            enemy.alive = true

        end

        state = "battle"

        menuState = "main"

        selectedMenu = 1

        selectedEnemy = 1

        battleLog = {}

        createTurnOrder()

        addLog(
            "A new battle begins!"
        )

        return

    end


    if state ~= "battle" then
        return
    end


    ------------------------------------------------
    -- MAIN MENU
    ------------------------------------------------

    if menuState == "main" then

        if key == "up" then

            selectedMenu =
                selectedMenu - 1

            if selectedMenu < 1 then
                selectedMenu =
                    #menuOptions
            end

        elseif key == "down" then

            selectedMenu =
                selectedMenu + 1

            if selectedMenu >
                #menuOptions then

                selectedMenu = 1

            end

        elseif key == "left" then

            if selectedEnemy > 1 then

                selectedEnemy =
                    selectedEnemy - 1

            end

        elseif key == "right" then

            if selectedEnemy <
                #enemies then

                selectedEnemy =
                    selectedEnemy + 1

            end

        elseif key == "return"
            or key == "z" then

            performAction()

        end


    ------------------------------------------------
    -- SKILL MENU
    ------------------------------------------------

    elseif menuState == "skills" then

        if key == "up" then

            selectedSkill =
                selectedSkill - 1

            if selectedSkill < 1 then

                selectedSkill =
                    #skills

            end

        elseif key == "down" then

            selectedSkill =
                selectedSkill + 1

            if selectedSkill >
                #skills then

                selectedSkill = 1

            end

        elseif key == "escape"
            or key == "x" then

            menuState = "main"

        elseif key == "return"
            or key == "z" then

            performAction()

        end

    end

end
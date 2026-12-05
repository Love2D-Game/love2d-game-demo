-- states/battle.lua
-- Draw the JRPG battle screen

local BattleScreen = {}

-- Original battle layout dimensions
local WIDTH = 1000
local HEIGHT = 700

local font
local smallFont
local heroIdle
local enemyIdle

local function loadIdle(anim8, path, size)
    local image = love.graphics.newImage(path)
    image:setFilter("nearest", "nearest")
    local width, height = image:getDimensions()
    local frameWidth = width / 4
    local grid = anim8.newGrid(frameWidth, height, width, height)
    local scale = size / height
    return {
        image = image,
        animation = anim8.newAnimation(grid("1-4", 1), {0.2, 0.16, 0.2, 0.16}),
        scale = scale,
        offsetX = (size - frameWidth * scale) / 2,
    }
end

function BattleScreen.init(anim8)
    font = love.graphics.newFont(24)
    smallFont = love.graphics.newFont(18)
    heroIdle = loadIdle(anim8, "sprites/hero-battle-idle(AI).png", 180)
    enemyIdle = loadIdle(anim8, "sprites/grunt(AI).png", 100)
end

function BattleScreen.start()
    heroIdle.animation:gotoFrame(1)
    enemyIdle.animation:gotoFrame(1)
end

function BattleScreen.update(dt)
    heroIdle.animation:update(dt)
    enemyIdle.animation:update(dt)
end

local function drawIdle(idle, x, y)
    idle.animation:draw(idle.image, x + idle.offsetX, y, 0, idle.scale)
end

local function drawHPBar(x, y, w, h, value, maximum)
    local percent = math.max(
        0,
        math.min(1, value / maximum)
    )

    love.graphics.setColor(0.15, 0.15, 0.15)
    love.graphics.rectangle("fill", x, y, w, h)

    love.graphics.setColor(0.2, 0.8, 0.2)
    love.graphics.rectangle(
        "fill",
        x, y, w * percent, h
    )

    love.graphics.setColor(1, 1, 1)
end

local function drawPlayer(player, vitals)
    love.graphics.setColor(1, 1, 1)
    drawIdle(heroIdle, 100, 180)
    love.graphics.setFont(font)

    love.graphics.printf(
        player.name,
        100, 370, 180, "center"
    )

    love.graphics.setFont(smallFont)

    love.graphics.print(
        "Lv. " .. player.level,
        100, 410
    )

    love.graphics.print("HP", 100, 440)

    drawHPBar(
        140, 440, 180, 20,
        vitals.hp, vitals.maxHp
    )

    love.graphics.print(
        vitals.hp .. " / " .. vitals.maxHp,
        140, 465
    )

    love.graphics.print("Qi", 100, 500)

    drawHPBar(
        140, 500, 180, 20,
        vitals.qi, vitals.maxQi
    )

    love.graphics.print(
        vitals.qi .. " / " .. vitals.maxQi,
        140, 525
    )
end

local function drawEnemies(battle)
    local positions = {
        {x = 600, y = 150},
        {x = 780, y = 250}
    }

    for i, enemy in ipairs(battle.enemies) do
        local pos = positions[i]

        if enemy.alive and pos then

            -- Yellow border shows target selection
            if i == battle.selectedEnemy then
                love.graphics.setColor(1, 1, 0)

                love.graphics.rectangle(
                    "line",
                    pos.x - 10,
                    pos.y - 10,
                    120, 120
                )
            end

            love.graphics.setColor(1, 1, 1)
            drawIdle(enemyIdle, pos.x, pos.y)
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
                100, 12,
                enemy.hp,
                enemy.maxHP
            )
        end
    end
end

local function drawMenu(battle)
    local x = 50
    local y = 580

    love.graphics.setFont(font)

    if battle.menuState == "main" then
        for i, option in ipairs(battle.menuOptions) do
            local selected = i == battle.selectedMenu

            if selected then
                love.graphics.setColor(1, 1, 0)
            else
                love.graphics.setColor(1, 1, 1)
            end

            local label = selected
                and ("> " .. option)
                or ("  " .. option)

            love.graphics.print(
                label,
                x,
                y + (i - 1) * 30
            )
        end

    elseif battle.menuState == "items" then
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Items", x, y)

        for i, item in ipairs(battle.items) do
            local prefix = "  "
            if i == battle.selectedItem then
                love.graphics.setColor(1, 1, 0)
                prefix = "> "
            else
                love.graphics.setColor(1, 1, 1)
            end
            love.graphics.print(("%s%s ×%d"):format(prefix, item.name, item.quantity), x, y + i * 30)
        end

        love.graphics.setColor(1, 1, 1)
        love.graphics.setFont(smallFont)
        love.graphics.print("Esc / X: Back", x, y + (#battle.items + 1) * 30)

    elseif battle.menuState == "skills" then
        love.graphics.setColor(1, 1, 1)
        love.graphics.print("Skills", x, y)

        for i, skill in ipairs(battle.skills) do
            local selected = i == battle.selectedSkill

            if selected then
                love.graphics.setColor(1, 1, 0)
            else
                love.graphics.setColor(1, 1, 1)
            end

            local label = skill.name
                .. "  Qi: " .. skill.cost

            if selected then
                label = "> " .. label
            else
                label = "  " .. label
            end

            love.graphics.print(
                label,
                x,
                y + i * 30
            )
        end
    end

    love.graphics.setColor(1, 1, 1)
end

local function drawBattleLog(battle)
    love.graphics.setColor(0, 0, 0, 0.75)

    love.graphics.rectangle(
        "fill",
        400, 500,
        550, 160,
        10, 10
    )

    love.graphics.setFont(smallFont)
    love.graphics.setColor(1, 1, 1)

    for i, message in ipairs(battle.battleLog) do
        love.graphics.print(
            message,
            420,
            510 + (i - 1) * 23
        )
    end
end

local function drawVictory(battle)
    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(font)

    love.graphics.printf(
        "VICTORY!",
        0, 200, WIDTH, "center"
    )

    love.graphics.setFont(smallFont)

    love.graphics.printf(
        "Level: " .. battle.player.level,
        0, 250, WIDTH, "center"
    )

    love.graphics.printf(
        "Press ESC to return to exploration",
        0, 390, WIDTH, "center"
    )
end

local function drawDefeat()
    deathMessage = [[
        You sprint between the bookshelves, desperately trying to escape the familiar villager.
        As you flail around in panic, the footsteps behind you grow louder.

        Before you can reach the exit, the villager catches you by the collar.
        "Nyehehe... you really thought you could escape me?"

        With one terrifying drop kick, your body flew towards the ceiling, breaking it cleanly.
        The force of the kick was so strong that you kept traveling up in the air.
        When you landed on grass, a cow was startled and led their herd to trample over you.

        Cause of Death: Caught by the village chief, who turned out to be the all-powerful sect leader. Actual death was due to a cow and their family. Wow mian. Didn't know someone can fail like that.

        Author's Note: So... just a hint... try to survive the library chase and get... a special stone. AHEM.
    ]]

    deathStoryActive = true
    gameOverActive = false

    narrator:close()
    interactionMessage = nil
    nearbyNPC = nil
    nearbyObject = nil
end

function BattleScreen.showDefeat()
    drawDefeat()
end

function BattleScreen.draw(battle)
    local screenW, screenH = love.graphics.getDimensions()

    love.graphics.push("all")
    love.graphics.origin()

    love.graphics.clear(0.08, 0.08, 0.12)

    -- Fit the original battle layout to the
    -- current game window without resizing it
    local scale = math.min(
        screenW / WIDTH,
        screenH / HEIGHT
    )

    love.graphics.translate(
        (screenW - WIDTH * scale) / 2,
        (screenH - HEIGHT * scale) / 2
    )

    love.graphics.scale(scale)

    if battle.state == "battle" then
        drawPlayer(battle.player, battle.vitals)
        drawEnemies(battle)
        drawMenu(battle)
        drawBattleLog(battle)

    elseif battle.state == "victory" then
        drawVictory(battle)
    end

    love.graphics.pop()
end

return BattleScreen
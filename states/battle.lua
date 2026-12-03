-- states/battle.lua
-- Draw the JRPG battle screen

local BattleScreen = {}

-- Original battle layout dimensions
local WIDTH = 1000
local HEIGHT = 700

local font
local smallFont

local enemyImage
local playerImage

function BattleScreen.init()
    font = love.graphics.newFont(24)
    smallFont = love.graphics.newFont(18)

    enemyImage = love.graphics.newImage("sprites/sect-leader.png")
    playerImage = love.graphics.newImage("sprites/main-character-battle.png")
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

local function drawPlayer(player)
-- Change these numbers to resize the player
local playerWidth = 125
local playerHeight = 200

-- Player center position
local playerX = 190
local playerY = 270

-- Calculate image scaling
local scaleX = playerWidth / playerImage:getWidth()
local scaleY = playerHeight / playerImage:getHeight()

-- Draw player PNG
love.graphics.setColor(1, 1, 1)

love.graphics.draw(
    playerImage,
    playerX,
    playerY,
    0,
    scaleX,
    scaleY,
    playerImage:getWidth() / 2,
    playerImage:getHeight() / 2
)

-- Player name
love.graphics.setFont(font)

love.graphics.printf(
    player.name,
    playerX - 90,
    playerY + playerHeight / 2 + 10,
    180,
    "center"
)

love.graphics.setFont(smallFont)

love.graphics.print(
    "Lv. " .. player.level,
    100,
    410
)

love.graphics.print("HP", 100, 440)

drawHPBar(
    140,
    440,
    180,
    20,
    player.hp,
    player.maxHP
)

love.graphics.print(
    player.hp .. " / " .. player.maxHP,
    140,
    465
)

love.graphics.print("MP", 100, 500)

drawHPBar(
    140,
    500,
    180,
    20,
    player.mp,
    player.maxMP
)

love.graphics.print(
    player.mp .. " / " .. player.maxMP,
    140,
    525
)
end

local function drawEnemies(battle)
    local positions = {
    {x = 650, y = 300},
    {x = 830, y = 350}
    }

    local enemyWidth = 250
    local enemyHeight = 315

    for i, enemy in ipairs(battle.enemies) do
        local pos = positions[i]

        if enemy.alive and pos then

            -- Calculate the scale needed for the PNG
            local scaleX = enemyWidth / enemyImage:getWidth()
            local scaleY = enemyHeight / enemyImage:getHeight()

            -- Yellow target box
            if i == battle.selectedEnemy then
                love.graphics.setColor(1, 1, 0)

                love.graphics.rectangle(
                    "line",
                    pos.x - enemyWidth / 2 - 10,
                    pos.y - enemyHeight / 2 - 10,
                    enemyWidth + 10,
                    enemyHeight + 10
                )
            end

            -- Draw enemy centered on pos.x / pos.y
            love.graphics.setColor(1, 1, 1)

            love.graphics.draw(
                enemyImage,
                pos.x,
                pos.y,
                0,
                scaleX,
                scaleY,
                enemyImage:getWidth() / 2,
                enemyImage:getHeight() / 2
            )

            -- Enemy name
            love.graphics.setFont(smallFont)

            love.graphics.printf(
                enemy.name,
                pos.x - 70,
                pos.y + enemyHeight / 2 + 10,
                140,
                "center"
            )

            -- HP bar
            drawHPBar(
                pos.x - 50,
                pos.y - enemyHeight / 2 - 25,
                100,
                12,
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
                .. "  MP: " .. skill.cost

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
        "Press ENTER to play again",
        0, 350, WIDTH, "center"
    )

    love.graphics.printf(
        "Press ESC to return to exploration",
        0, 390, WIDTH, "center"
    )
end

local function drawDefeat()
    love.graphics.setColor(1, 1, 1)
    love.graphics.setFont(font)

    love.graphics.printf(
        "DEFEAT",
        0, 200, WIDTH, "center"
    )

    love.graphics.setFont(smallFont)

    love.graphics.printf(
        "Press ENTER to retry",
        0, 300, WIDTH, "center"
    )

    love.graphics.printf(
        "Press ESC to return to exploration",
        0, 340, WIDTH, "center"
    )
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
        drawPlayer(battle.player)
        drawEnemies(battle)
        drawMenu(battle)
        drawBattleLog(battle)

    elseif battle.state == "victory" then
        drawVictory(battle)

    elseif battle.state == "defeat" then
        drawDefeat()
    end

    love.graphics.pop()
end

return BattleScreen
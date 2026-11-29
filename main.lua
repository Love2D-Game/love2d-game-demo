-- switch back to main village.lua after new_village.lua gets cave integrated with it
local villageMapPath = 'maps/village_map/new_village.lua'

-- load state files
local Menu = require('states.menu')
local GameOver = require('states.gameover')
local Intro = require('states.intro')

-- load systems files
local Player = require('systems.player')
local Collision = require('systems.collision')
local Map = require('systems.map')
local Interactions = require('systems.interactions')
local UI = require('systems.ui_style')

function love.load()
    camera = require 'libraries/camera'
    anim8 = require 'libraries/anim8'
    NPC = require 'libraries/npc'
    narrator = require 'libraries/narrator'
    Interactables = require 'libraries/interactables'

    -- start in the village map
    currentMapPath = villageMapPath

    -- load map, interactables, and village collisions
    gameMap, interactables = Map.load(
        currentMapPath,
        villageMapPath
    )

    -- test if village interactables are loaded
    print("Interactables loaded:", #interactables)

    interactionMessage = nil
    interactionMessageTimer = 0

    cam = camera()

    love.graphics.setDefaultFilter("nearest", "nearest")

    UI.init()

    -- create player and load animations
    player = Player.load(anim8)

    myNPC = NPC.new('sprites/villager.png', 856, 332, 80, 0, 19, 32, 3)

    -- narrator init
    narrator:init()

    -- create villager character
    characterVillager = narrator:newCharacter("Villager", "sprites/villager-avatar.png")

    -- listen for villager's dialogue choices
    narrator.onChoiceSelected = function(choiceText, scriptName)
        if scriptName == "VillageIntro"
            and choiceText:find(
                "Explore the village surroundings",
                1,
                true
            ) then

            deathRequested = true
        end
    end

    -- connect the villager to your Ink story
    narrator:bindNPC(myNPC, characterVillager, "VillageIntro")

    -- distance I can interact at
    interactRange = 80

    -- nearbyNPC
    nearbyNPC = nil

    -- screen states
    menuActive = true
    introActive = true
    gameOverActive = false
    -- deals with the first wooden sword death by wandering village carelessly
    deathRequested = false
    deathMessage = nil
    deathStoryActive = false

    -- fonts for the opening cutscene
    introTitleFont = love.graphics.newFont(24)
    introBodyFont = love.graphics.newFont(16)
    introPromptFont = love.graphics.newFont(14)

    -- pass fonts into state files for use in drawing text
    Menu.init(introTitleFont, introBodyFont, introPromptFont)
    GameOver.init(introTitleFont, introPromptFont)
    Intro.init(introTitleFont, introBodyFont, introPromptFont)
end

function findNearestNPC()
    if currentMapPath ~= villageMapPath then return nil end
    local closest, closestDist = nil, interactRange
    for _, npc in ipairs(narrator._boundNPCs) do
        local dx = npc.x - player.x
        local dy = npc.y - player.y
        local dist = math.sqrt(dx*dx + dy*dy)
        if dist <= closestDist then
            closest = npc
            closestDist = dist
        end
    end
    return closest
end

function interactWithObject(object)
    -- check for special interactions first
    local specialMessage = Interactions.handle(object)

    if specialMessage then
        interactionMessage = specialMessage
        -- reset the timer so the message will display for a few seconds
        interactionMessageTimer = 3
        return
    end

    -- otherwise, let map.lua handle the interaction
    local result = Map.interact(
        object,
        player,
        villageMapPath
    )

    -- if object sends us to another map
    if result.map then

        gameMap = result.map
        currentMapPath = result.path
        interactables = result.interactables

        -- clear nearby interactions from previous map
        nearbyNPC = nil
        nearbyObject = nil
        interactionMessage = nil

        return
    end

    -- otherwise display the object's message
    interactionMessage = result.message
    interactionMessageTimer = 3
end

function love.update(dt)
    -- pause game when main menu is active
    if menuActive then
        return
    end

    -- don't update gameplay during the opening cutscene
    if introActive or gameOverActive or deathStoryActive then
        return
    end

    -- handle death caused by villager's dialogue choice
    if deathRequested then
        deathRequested = false

        -- explain why this death happened
        deathMessage = [[
    It was nighttime. You slipped on wet mud from the recent rain and fell headfirst onto a sharp, up-standing wooden training sword someone carelessly left outside.

    ENDING 1: THE WORLD'S MOST PATHETIC DEATH

    The ascended immortals in heaven witnessed everything and laughed for a full hour at your misfortune.

    Your glorious cultivation journey ended before it even began.

    AUTHOR'S NOTE:
    The moral of the story is that surviving a cultivation world is very, very difficult.
        ]]

        -- show death story first and not game over
        deathStoryActive = true
        gameOverActive = true

        narrator:close()

        nearbyNPC = nil
        nearbyObject = nil
        interactionMessage = nil

        return
    end

    local dialogOpen = narrator:isOpen()
    interactionMessageTimer = math.max(0, interactionMessageTimer - dt)
    if interactionMessageTimer == 0 then
        interactionMessage = nil
    end

    if not dialogOpen then
        Player.update(player, dt, function(x, y)
            return Collision.isBlocked(
                gameMap,
                currentMapPath,
                villageMapPath,
                x,
                y
            )
        end)
    end

    -- Player coordinates mark the sprite's top-left; follow its visual center.
    local frameWidth, frameHeight = player.anim:getDimensions()
    cam:lookAt(player.x + frameWidth * 2.5 / 2, player.y + frameHeight * 2.5 / 2)

    -- clamp the camera so it doesn't scroll off screen
    local w,h = love.graphics.getDimensions()
    -- get width of map in pixels
    local mapW = gameMap.width * gameMap.tilewidth
    local mapH = gameMap.height * gameMap.tileheight
    -- keep the camera on the screen
    cam.x = math.max(w/2, math.min(cam.x, mapW - w/2))
    cam.y = math.max(h/2, math.min(cam.y, mapH - h/2))

    if currentMapPath == villageMapPath then myNPC:update(dt) end

    if dialogOpen then
        nearbyNPC = nil
        nearbyObject = nil
    else
        nearbyNPC = findNearestNPC()
        nearbyObject = not nearbyNPC and Interactables.nearest(
            interactables,
            player.x,
            player.y
        ) or nil
    end
    narrator:update(dt)
end

function drawInteractionPrompt(npc)
    UI.drawPrompt("E: Talk", {
        x = npc.x - 20,
        y = npc.y,
        width = 40,
        height = 0
    })
end

function love.keypressed(key)
    -- main menu controls
    if menuActive then
        local action = Menu.keypressed(key)

        if action == "start" then
            menuActive = false
        elseif action == "quit" then
            love.event.quit()
        end

        return
    end

    -- opening cutscene controls
    if introActive then
        local action = Intro.keypressed(key)

        if action == "finished" then
            introActive = false
        end

        return
    end

    -- death story controls
    if deathStoryActive then
        if key == "space" or key == "return" then
            deathStoryActive = false
            gameOverActive = true
        end
    end

    if gameOverActive then
        local action = GameOver.keypressed(key)

        if action == "menu" then
            -- reset game and return to main menu
            love.load()
            introActive = false

        elseif action == "quit" then
            love.event.quit()
        end

        return
    end

    if key == "escape" then
        love.event.quit()
    end

    if narrator:isOpen() then
        if key == "space" or key == "return" then
            narrator:onAction()
        elseif key == "up" then
            narrator:prevOption()
        elseif key == "down" then
            narrator:nextOption()
        end        
    else
        if key == "e" then
            local npc = findNearestNPC()
            local object = Interactables.nearest(interactables, player.x, player.y)
            if npc then
                narrator:startScript(npc)
            elseif object then
                interactWithObject(object)
            end
        end
    end
end

function love.draw()
    -- draw main menu if active
    if menuActive then
        Menu.draw()
        return
    end

    -- draw opening cutscene
    if introActive then
        Intro.draw()
        return
    end

    -- show death explanation before Game Over
    if deathStoryActive then
        local w, h = love.graphics.getDimensions()

        love.graphics.clear(0.15, 0.02, 0.04)
        love.graphics.setColor(1, 1, 1)

        -- title
        love.graphics.setFont(introTitleFont)
        love.graphics.printf(
            "YOUR CULTIVATION JOURNEY ENDS",
            30,
            h * 0.15,
            w - 60,
            "center"
        )

        -- death story
        love.graphics.setFont(introBodyFont)

        local message = deathMessage or "You died."

        message = message:gsub("\n[ \t]+", "\n")
        message = message:gsub("^%s+", "")
        message = message:gsub("%s+$", "")

        love.graphics.printf(
            message,
            50,
            h * 0.28,
            w - 100,
            "left"
        )

        -- continue instructions
        love.graphics.setFont(introPromptFont)
        love.graphics.printf(
            "Press SPACE or ENTER to continue",
            0,
            h - 60,
            w,
            "center"
        )

        return
    end

    -- draw game over
    if gameOverActive then
        GameOver.draw()
        return
    end

    -- village/other gameplay maps
    cam:attach()
        local function drawTiles(layers)
            for _, layer in ipairs(layers) do
                if layer.visible ~= false then
                    if layer.type == "group" then
                        drawTiles(layer.layers)
                    elseif layer.type == "tilelayer" or layer.type == "imagelayer" then
                        gameMap:drawLayer(layer)
                    end
                end
            end
        end

        drawTiles(gameMap.layers)
        Player.draw(player)
        
        if currentMapPath == villageMapPath then
            myNPC:draw()
        end

        if nearbyNPC then
            drawInteractionPrompt(nearbyNPC)
        elseif nearbyObject then
            local promptText =
                (nearbyObject.properties or {}).prompt
                or ("E: " .. nearbyObject.name)

            UI.drawPrompt(promptText, nearbyObject)
        end

    cam:detach()

    -- draw scores, health
    love.graphics.print("x = " .. math.floor(player.x) .. " y = " .. math.floor(player.y), 10, 10)
    UI.drawMessage(interactionMessage)

    narrator:draw()
end
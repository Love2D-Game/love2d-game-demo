-- switch back to main village.lua after new_village.lua gets cave integrated with it
local villageMapPath = 'maps/village_map/new_village.lua'

-- load state files
local Menu = require('states.menu')
local GameOver = require('states.gameover')
local Intro = require('states.intro')
local InventoryHUD = require("states.inventory_hud")

-- load systems files
local Player = require('systems.player')
local Collision = require('systems.collision')
local Map = require('systems.map')
local Inventory = require("systems.inventory")

local collectedPickups = {}

function love.load()
    camera = require 'libraries/camera'
    anim8 = require 'libraries/anim8'
    NPC = require 'libraries/npc'
    narrator = require 'libraries/narrator'
    Interactables = require 'libraries/interactables'

    collectedPickups = {}

    -- start in the village map
    currentMapPath = villageMapPath

    -- load map, interactables, and village collisions
    gameMap, interactables = Map.load(
        currentMapPath,
        villageMapPath
    )

    interactionMessage = nil
    interactionMessageTimer = 0

    cam = camera()

    love.graphics.setDefaultFilter("nearest", "nearest")

    -- create player and load animations
    player = Player.load(anim8)

    myNPC = NPC.new('sprites/villager.png', 856, 332, 80, 0, 19, 32, 3)

    -- narrator init
    narrator:init()

    -- create villager character
    characterVillager = narrator:newCharacter("Villager", "sprites/villager-avatar.png")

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

    -- fonts for the opening cutscene
    introTitleFont = love.graphics.newFont(24)
    introBodyFont = love.graphics.newFont(16)
    introPromptFont = love.graphics.newFont(14)

    -- pass fonts into state files for use in drawing text
    Menu.init(introTitleFont, introBodyFont, introPromptFont)
    GameOver.init(introTitleFont, introPromptFont)
    Intro.init(introTitleFont, introBodyFont, introPromptFont)
    InventoryHUD.init(introTitleFont, introBodyFont)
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
    local result = Map.interact(
        object,
        player,
        villageMapPath
    )

    local properties = object.properties or {}
    local itemId = properties.itemId

    if itemId then
        local pickupKey = currentMapPath .. ":" .. object.id
        local quantity = properties.quantity or 1

        if collectedPickups[pickupKey] then
            interactionMessage = "You already picked this up."
        else
            local added, message = Inventory.add(player, itemId, quantity)

            if added then
                collectedPickups[pickupKey] = true
                interactionMessage = ("Picked up %s ×%d."):format(object.name, quantity)
            else
                interactionMessage = message
            end
        end

    interactionMessageTimer = 3
    return
end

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
    if introActive or gameOverActive then
        return
    end

    if player.hp <= 0 then
        gameOverActive = true
        return
    end

    local dialogOpen = narrator:isOpen()
    interactionMessageTimer = math.max(0, interactionMessageTimer - dt)
    if interactionMessageTimer == 0 then
        interactionMessage = nil
    end

    if not dialogOpen and not InventoryHUD.isOpen then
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

    if dialogOpen or InventoryHUD.isOpen then
        nearbyNPC = nil
        nearbyObject = nil
    else
        nearbyNPC = findNearestNPC()
        nearbyObject = not nearbyNPC and Interactables.nearest(interactables, player.x, player.y) or nil
    end
    narrator:update(dt)
end

function drawInteractionPrompt(npc)
    love.graphics.setColor(1,1,1)
    love.graphics.print("Press E", npc.x - 25, npc.y - 25)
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

    -- route key press to inventory controls
    if InventoryHUD.isOpen then
        InventoryHUD.keypressed(key, player)
        return
    end

    -- opens inventory HUD if not already open and narrator is not open
    if key == "i" and not narrator:isOpen() then
        InventoryHUD.open(player)
        return
    end

    -- this is temporary death trigger
    if key == "1" and not introActive and not gameOverActive then
        gameOverActive = true
        return
    end

    if key == "2" then
        player.hp = math.max(0, player.hp - 10)
        return
    elseif key == "3" then
        player.qi = math.max(0, player.qi - 10)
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


function drawStatBar(label, current, maximum, x, y, color)
    local width, height = 140, 16
    local fraction = math.max(0, math.min(1, current / maximum))

    -- draw the full background
    love.graphics.setColor(0.12, 0.12, 0.15)
    love.graphics.rectangle("fill", x, y, width, height)

    -- fill only the portion the player has left
    love.graphics.setColor(color)
    love.graphics.rectangle("fill", x, y, width * fraction, height)

    -- center the label over the bar.
    love.graphics.setColor(1, 1, 1)
    love.graphics.printf(
        ("%s %d / %d"):format(label, current, maximum),
        x, y, width, "center"
    )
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
            love.graphics.setColor(1, 1, 1)
            love.graphics.print((nearbyObject.properties or {}).prompt or ("E: " .. nearbyObject.name),
                nearbyObject.x, nearbyObject.y - 25)
        end

    cam:detach()

    local coordinates = "x = " .. math.floor(player.x) .. " y = " .. math.floor(player.y)
    love.graphics.setColor(1, 1, 1)
    love.graphics.printf(coordinates, 10, 10, love.graphics.getWidth() - 20, "right")
    if interactionMessage then
        local width = love.graphics.getWidth()
        love.graphics.setColor(0, 0, 0, 0.85)
        love.graphics.rectangle("fill", 5, 30, width - 10, 105)
        love.graphics.setColor(1, 1, 1)
        love.graphics.printf(interactionMessage, 15, 40, width - 30)
    end

    drawStatBar("HP", player.hp, player.maxHp, 10, 10, {0.72, 0.18, 0.24})
    drawStatBar("Qi", player.qi, player.maxQi, 160, 10, {0.18, 0.45, 0.72})

    narrator:draw()
    InventoryHUD.draw(player, not narrator:isOpen())
end

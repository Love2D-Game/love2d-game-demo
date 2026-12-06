-- switch back to main village.lua after new_village.lua gets cave integrated with it
local villageMapPath = 'maps/village_map/new_village.lua'

-- load state files
local Menu = require('states.menu')
local GameOver = require('states.gameover')
local Intro = require('states.intro')
local InventoryHUD = require("states.inventory_hud")
local BattleScreen = require('states.battle')

-- load systems files
local Player = require('systems.player')
local Collision = require('systems.collision')
local Map = require('systems.map')
local Inventory = require("systems.inventory")
local Items = require("data.items")
local Interactions = require('systems.interactions')
local UI = require('systems.ui_style')
local LibraryChase = require('systems.library_chase')
local Battle = require('systems.battle')
local QiPoolAnimation = require('systems.qi_pool_animation')

local collectedPickups = {}
local interactionMessageTimer
local pickupConfirmation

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

    QiPoolAnimation.load(gameMap, villageMapPath)

    -- test if village interactables are loaded
    print("Interactables loaded:", #interactables)

    interactionMessage = nil
    interactionMessageTimer = nil
    pickupConfirmation = nil

    cam = camera()

    love.graphics.setDefaultFilter("nearest", "nearest")

    UI.init()
    BattleScreen.init(anim8)
    battleActive = false
    battleSession = nil

    -- create player and load animations
    player = Player.load(anim8)

    myNPC = NPC.new('sprites/villager.png', 844, 368, 80, 0, 19, 32, 3)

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
    InventoryHUD.init(introTitleFont, introBodyFont)

    -- library and cultivation progression
    hasMagicalStone = false
    timeTravelled = false
    ascendedActive = false

    LibraryChase.stop()
end

-- recognize library by its map file path (chatgpt helped with this)
local function isLibraryMap(path)
    return path
        and path:lower():find("library", 1, true) ~= nil
end

-- return to village map after library chase if player got stone
local function returnToVillage(message)
    LibraryChase.stop()

    gameMap, interactables = Map.load(
        villageMapPath,
        villageMapPath
    )

    -- reload the animation upon returning to village map
    QiPoolAnimation.load(gameMap, villageMapPath)

    currentMapPath = villageMapPath

    -- current starting position from Player.load()
    player.x = 720
    player.y = 1200

    nearbyNPC = nil
    nearbyObject = nil

    interactionMessage = message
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
    interactionMessageTimer = nil
    pickupConfirmation = nil

    -- collect magical stone at end of library
    if object.name == "MagicalStone"
        and isLibraryMap(currentMapPath) then

        hasMagicalStone = true
        timeTravelled = true

        -- change text later, for now it's this text
        returnToVillage(
            "The magical stone begins to glow. "
            .. "Time twists around you, and the library "
            .. "disappears. You awaken in the village "
            .. "once more, carrying the power to change "
            .. "your fate. The spiritual qi pool is "
            .. "finally within your reach."
        )

        return
    end

    -- spiritual qi pool progression (can now use it after taking stone)
    if object.name == "QiPool"
        and currentMapPath == villageMapPath then

        if hasMagicalStone and timeTravelled then
            ascendedActive = true
            interactionMessage = nil
            nearbyObject = nil
        else
            interactionMessage =
                "The spiritual qi pool glows with "
                .. "immense power, but an invisible "
                .. "barrier prevents you from entering. "
                .. "You sense that a mysterious artifact "
                .. "is needed to unlock its power."
                .. "\n\nPerhaps you should head south "
                .. "and explore beyond the village."
        end

        return
    end

    -- check for special interactions first
    local specialMessage = Interactions.handle(object)

    if specialMessage then
        interactionMessage = specialMessage
        return
    end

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
                local confirmation = ("Picked up %s ×%d."):format(Items[itemId].name, quantity)
                if properties.dialogue and properties.dialogue ~= "" then
                    interactionMessage = properties.dialogue
                    pickupConfirmation = confirmation
                    return
                end
                interactionMessage = confirmation
            else
                interactionMessage = message
            end
        end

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

        if currentMapPath == villageMapPath then
            QiPoolAnimation.load(gameMap, villageMapPath)
        end

        -- clear nearby interactions from previous map
        nearbyNPC = nil
        nearbyObject = nil
        interactionMessage = nil

        -- start library ambush upon entering!
        if isLibraryMap(currentMapPath) then
            LibraryChase.start(gameMap)
        else
            LibraryChase.stop()
        end

        return
    end

    -- otherwise display the object's message
    interactionMessage = result.message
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

    if battleActive then
        if battleSession.state == "defeat" then
            battleActive = false

            BattleScreen.showDefeat()

            battleSession = nil
            return
        end

        if battleSession.state == "battle" then
            BattleScreen.update(dt)
        end

        return
    end

    -- pause for ending success
    if ascendedActive then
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

    if player.hp <= 0 then
        gameOverActive = true
        return
    end

    -- animate spiritual qi pool
    if currentMapPath == villageMapPath then
        QiPoolAnimation.update(dt)
    end

    if interactionMessageTimer then
        interactionMessageTimer = interactionMessageTimer - dt
        if interactionMessageTimer <= 0 then
            interactionMessage = nil
            interactionMessageTimer = nil
        end
    end

    local dialogOpen = narrator:isOpen()
    local messageOpen = interactionMessage ~= nil

    if not dialogOpen and not messageOpen and not InventoryHUD.isOpen then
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

    -- library ambush and chase
    if isLibraryMap(currentMapPath)
        and not dialogOpen
        and not messageOpen
        and not InventoryHUD.isOpen then

        local caught = LibraryChase.update(
            dt,
            player,
            function(x, y)
                return Collision.isBlocked(
                    gameMap,
                    currentMapPath,
                    villageMapPath,
                    x,
                    y
                )
            end
        )
--i didnt want to completly get rid of the death message so I made it a comment incase we wanted to
--use it agian cuese its a good death screen
--[[
            deathMessage = 
        You sprint between the bookshelves, desperately trying to escape the familiar villager.
        As you flail around in panic, the footsteps behind you grow louder.

        Before you can reach the exit, the villager catches you by the collar.
        "Nyehehe... you really thought you could escape me?"

        With one terrifying drop kick, your body flew towards the ceiling, breaking it cleanly.
        The force of the kick was so strong that you kept traveling up in the air.
        When you landed on grass, a cow was startled and led their herd to trample over you.

        Cause of Death: Caught by the village chief, who turned out to be the all-powerful sect leader. Actual death was due to a cow and their family. Wow mian. Didn't know someone can fail like that. 😲

        Author's Note: So... just a hint... try to survive the library chase and get... a special stone. AHEM.
 ]]

        if caught then
            -- stop library chase
            LibraryChase.stop()
            battleSession = Battle.new(player)
            BattleScreen.start()
            battleActive = true
            -- Clear any active interactions
            narrator:close()
            interactionMessage = nil
            nearbyNPC = nil
            nearbyObject = nil

            return
        end

    end

    -- player coordinates mark the sprite's top-left; follow its visual center.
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

    if dialogOpen or messageOpen or InventoryHUD.isOpen then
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

    -- immortality ending controls (winning)
    if ascendedActive then
        if key == "space" or key == "return" then
            love.load()
            introActive = false
        end

        return
    end

    if deathStoryActive then
        if key == "space" or key == "return" or key == "kpenter" then
            love.load()
            introActive = false
            menuActive = true
        end
        return
    end

-- Battle controls
if battleActive then

    if Battle.keypressed(battleSession, key) == "exit" then
        battleActive = false
        battleSession = nil
    end

    return
end

    -- death story controls
    -- Battle controls take priority while battling
    
    if deathStoryActive then

        if key == "space"
        or key == "return"
        or key == "kpenter" then

            love.load()

            introActive = false
            menuActive = true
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

    if key == "i" and not narrator:isOpen() and not interactionMessage then
        InventoryHUD.open(player)
        return
    end

    if key == "escape" then
        love.event.quit()
    end

    -- advance or close interaction messages with space/enter
    if interactionMessage then
        if key == "space" or key == "return" then
            interactionMessage = pickupConfirmation
            pickupConfirmation = nil
            interactionMessageTimer = nil
        end
        return
    end

    -- Temporary shortcut for testing battle from exploration.
    if key == "b" and not narrator:isOpen() then
        battleSession = Battle.new(player)
        BattleScreen.start()
        battleActive = true
        return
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

    -- immortality good ending
    if ascendedActive then
        local w, h = love.graphics.getDimensions()

        -- drawing done by chatgpt code
        love.graphics.clear(0.06, 0.10, 0.16)

        love.graphics.setColor(0.95, 0.83, 0.55)
        love.graphics.setFont(introTitleFont)

        love.graphics.printf(
            "ASCENSION",
            30,
            h * 0.18,
            w - 60,
            "center"
        )

        love.graphics.setColor(1, 1, 1)
        love.graphics.setFont(introBodyFont)

        local endingText =
            "The magical stone dissolves into the "
            .. "spiritual qi pool.\n\n"
            .. "An overwhelming surge of spiritual "
            .. "energy flows through your body. "
            .. "The heavens tremble as your mortal "
            .. "limitations fall away.\n\n"
            .. "After countless hardships, you have "
            .. "finally achieved immortality."

        love.graphics.printf(
            endingText,
            55,
            h * 0.35,
            w - 110,
            "center"
        )

        love.graphics.setColor(0.95, 0.83, 0.55)
        love.graphics.setFont(introPromptFont)

        love.graphics.printf(
            "Press SPACE or ENTER to return to menu",
            0,
            h - 65,
            w,
            "center"
        )

        love.graphics.setColor(1, 1, 1)

        return
    end

    if battleActive then
        BattleScreen.draw(battleSession)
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

        -- draw animated qi pool on village map
        if currentMapPath == villageMapPath then
            QiPoolAnimation.draw()
        end

        -- draw hostile villager while in library
        if isLibraryMap(currentMapPath) then
            LibraryChase.draw()
        end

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

    local coordinates = "x = " .. math.floor(player.x) .. " y = " .. math.floor(player.y)
    love.graphics.setColor(1, 1, 1)
    love.graphics.printf(coordinates, 10, 10, love.graphics.getWidth() - 20, "right")
    UI.drawMessage(interactionMessage)

    drawStatBar("HP", player.hp, player.maxHp, 10, 10, {0.72, 0.18, 0.24})
    drawStatBar("Qi", player.qi, player.maxQi, 160, 10, {0.18, 0.45, 0.72})

    narrator:draw()
    InventoryHUD.draw(player, not narrator:isOpen())
end

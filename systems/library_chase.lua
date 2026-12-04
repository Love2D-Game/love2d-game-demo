-- chasing
local NPC = require('libraries.npc')

local LibraryChase = {}

local enemy = nil
local active = false
local currentMap = nil

-- chase settings
local CHASE_SPEED = 220         -- NYEHEHE make the NPC fast aaah
local GRID_SIZE = 16
local REPATH_TIME = 0.4
local CATCH_DISTANCE = 28

-- NPC sprite is drawn centered at enemy.x, enemy.y
-- its feet are approximately 36 pixels below that center
local ENEMY_FOOT_OFFSET = 36

local path = {}
local pathIndex = 1
local repathTimer = 0
local lastTargetCell = nil
local walkableCache = {}

-- find named object in Tiled, including grouped layers
local function findObject(layers, name)
    for _, layer in ipairs(layers) do
        if layer.type == "group" then
            local found = findObject(layer.layers, name)
            if found then return found end

        elseif layer.type == "objectgroup" then
            for _, object in ipairs(layer.objects) do
                if object.name == name then
                    return object
                end
            end
        end
    end

    return nil
end

-- convert a foot position to a grid cell.
local function toCell(x, y)
    return math.floor(x / GRID_SIZE) + 1,
           math.floor(y / GRID_SIZE) + 1
end

-- convert grid cell to its center in world coordinates
local function toWorld(col, row)
    return (col - 0.5) * GRID_SIZE,
           (row - 0.5) * GRID_SIZE
end

-- convert grid coordinates to a unique integer
local function cellId(col, row, cols)
    return (row - 1) * cols + col
end

-- convert a cell ID back to grid coordinates
local function idToCell(id, cols)
    local col = ((id - 1) % cols) + 1
    local row = math.floor((id - 1) / cols) + 1
    return col, row
end

-- check whether a grid cell can fit the NPC's feet hitbox
-- isBlocked expects player-style top-left coordinates
local function canWalk(col, row, cols, rows, isBlocked)
    if col < 1 or row < 1 or col > cols or row > rows then
        return false
    end

    local id = cellId(col, row, cols)

    if walkableCache[id] ~= nil then
        return walkableCache[id]
    end

    local footX, footY = toWorld(col, row)

    local allowed = not isBlocked(
        footX - 24,
        footY - 61
    )

    walkableCache[id] = allowed

    return allowed
end

-- find nearest walkable cell to a position
local function nearestWalkable(x, y, cols, rows, isBlocked)
    local baseCol, baseRow = toCell(x, y)

    local bestCol, bestRow, bestDist = nil, nil, nil

    for radius = 0, 4 do
        for row = baseRow - radius, baseRow + radius do
            for col = baseCol - radius, baseCol + radius do
                if canWalk(col, row, cols, rows, isBlocked) then
                    local cx, cy = toWorld(col, row)
                    local dist = (cx - x)^2 + (cy - y)^2

                    if not bestDist or dist < bestDist then
                        bestCol = col
                        bestRow = row
                        bestDist = dist
                    end
                end
            end
        end

        if bestCol then
            return bestCol, bestRow
        end
    end

    return nil, nil
end

-- BFS for the shortest walkable grid route
local function findPath(startX, startY, endX, endY, isBlocked)
    local mapW = currentMap.width * currentMap.tilewidth
    local mapH = currentMap.height * currentMap.tileheight

    local cols = math.ceil(mapW / GRID_SIZE)
    local rows = math.ceil(mapH / GRID_SIZE)

    local sc, sr = nearestWalkable(
        startX, startY, cols, rows, isBlocked
    )

    local ec, er = nearestWalkable(
        endX, endY, cols, rows, isBlocked
    )

    if not sc or not ec then
        return {}
    end

    local startId = cellId(sc, sr, cols)
    local endId = cellId(ec, er, cols)

    local queue = {startId}
    local head = 1

    local visited = {[startId] = true}
    local parent = {}

    local directions = {
        {1, 0},
        {-1, 0},
        {0, 1},
        {0, -1}
    }

    while head <= #queue do
        local current = queue[head]
        head = head + 1

        if current == endId then
            break
        end

        local col, row = idToCell(current, cols)

        for _, dir in ipairs(directions) do
            local nc = col + dir[1]
            local nr = row + dir[2]

            if canWalk(nc, nr, cols, rows, isBlocked) then
                local nextId = cellId(nc, nr, cols)

                if not visited[nextId] then
                    visited[nextId] = true
                    parent[nextId] = current
                    queue[#queue + 1] = nextId
                end
            end
        end
    end

    -- no connected route exists
    if not visited[endId] then
        return {}
    end

    -- reconstruct route from end to start
    local reversed = {}
    local current = endId

    while current do
        local col, row = idToCell(current, cols)
        local x, y = toWorld(col, row)

        reversed[#reversed + 1] = {x = x, y = y}
        current = parent[current]
    end

    local result = {}

    for i = #reversed, 1, -1 do
        result[#result + 1] = reversed[i]
    end

    return result
end

function LibraryChase.start(map)
    LibraryChase.stop()

    local spawn = findObject(
        map.layers,
        "LibraryAmbushSpawn"
    )

    if not spawn then
        print("Library chase: LibraryAmbushSpawn not found")
        return
    end

    currentMap = map

    enemy = NPC.new(
        'sprites/villager.png',
        spawn.x,
        spawn.y,
        0,
        0,
        19,
        32,
        3
    )

    enemy.chaseSpeed = CHASE_SPEED

    active = true
    repathTimer = 0

    print("Library chase started")
end

function LibraryChase.stop()
    enemy = nil
    active = false
    currentMap = nil

    path = {}
    pathIndex = 1
    repathTimer = 0
    lastTargetCell = nil
    walkableCache = {}
end

function LibraryChase.update(dt, player, isBlocked)
    if not active or not enemy or not currentMap then
        return false
    end

    -- player's feet (matching systems/collision.lua)
    local targetX = player.x + 24
    local targetY = player.y + 61

    -- villager's feet
    local footX = enemy.x
    local footY = enemy.y + ENEMY_FOOT_OFFSET

    local dx = targetX - footX
    local dy = targetY - footY

    local distance = math.sqrt(dx * dx + dy * dy)

    -- CATCH THE PLAYERRRR
    if distance <= CATCH_DISTANCE then
        return true
    end

    -- recalculate when player changes cells or refresh timer expires
    repathTimer = repathTimer - dt

    local targetCol, targetRow = toCell(targetX, targetY)
    local targetCell = targetCol .. "," .. targetRow

    if repathTimer <= 0 or targetCell ~= lastTargetCell then
        path = findPath(
            footX,
            footY,
            targetX,
            targetY,
            isBlocked
        )

        pathIndex = 1
        repathTimer = REPATH_TIME
        lastTargetCell = targetCell
    end

    -- follow computed route
    local waypoint = path[pathIndex]

    if waypoint then
        local wx = waypoint.x - footX
        local wy = waypoint.y - footY

        local waypointDist = math.sqrt(wx * wx + wy * wy)

        -- Advance when we reach a waypoint.
        if waypointDist <= 5 then
            pathIndex = pathIndex + 1
            waypoint = path[pathIndex]

            if waypoint then
                wx = waypoint.x - footX
                wy = waypoint.y - footY
                waypointDist = math.sqrt(wx * wx + wy * wy)
            end
        end

        if waypoint and waypointDist > 0 then
            local movement = math.min(
                enemy.chaseSpeed * dt,
                waypointDist
            )

            local moveX = wx / waypointDist * movement
            local moveY = wy / waypointDist * movement

            -- Convert enemy center to the player-style
            -- coordinates expected by Collision.isBlocked.
            local function enemyBlocked(x, y)
                return isBlocked(
                    x - 24,
                    y + ENEMY_FOOT_OFFSET - 61
                )
            end

            -- Separate X and Y checks so the enemy
            -- can slide along walls.
            if not enemyBlocked(enemy.x + moveX, enemy.y) then
                enemy.x = enemy.x + moveX
            end

            if not enemyBlocked(enemy.x, enemy.y + moveY) then
                enemy.y = enemy.y + moveY
            end

            -- Face the direction of movement.
            if math.abs(moveX) > math.abs(moveY) then
                enemy.anim = moveX > 0
                    and enemy.animations.right
                    or enemy.animations.left
            else
                enemy.anim = moveY > 0
                    and enemy.animations.down
                    or enemy.animations.up
            end

            enemy.anim:update(dt)
        end
    end

    return false
end

function LibraryChase.draw()
    if active and enemy then
        enemy:draw()
    end
end

return LibraryChase
-- animation code by chatgpt
local QiPoolAnimation = {}

local frames = {}
local currentFrame = 1
local timer = 0
local frameDuration = 0.25

local poolX = 0
local poolY = 0
local poolFound = false

local function filename(path)
    if type(path) ~= "string" then
        return ""
    end

    local cleaned = path:gsub("\\", "/")
    return cleaned:match("[^/]+$") or ""
end

function QiPoolAnimation.load(map, mapPath)
    currentFrame = 1
    timer = 0
    poolFound = false

    -- load all 3 PNG frames
    frames = {}

    for i = 0, 2 do
        local path =
            "maps/village_map/magic_pool/magic_pool"
            .. i .. ".png"

        local image = love.graphics.newImage(path)
        image:setFilter("nearest", "nearest")

        frames[i + 1] = image
    end

    -- all frames should have matching dimensions
    local width, height = frames[1]:getDimensions()

    for i = 2, 3 do
        assert(
            frames[i]:getWidth() == width
            and frames[i]:getHeight() == height,
            "Magic pool animation frames must be the same size"
        )
    end

    -- read existing Tiled Lua export to find which tile came from magic_pool0.png
    local loadMap = assert(love.filesystem.load(mapPath))
    local rawMap = loadMap()

    local poolGids = {}

    for _, tileset in ipairs(rawMap.tilesets or {}) do

        -- magic_pool0.png is a tileset image
        if filename(tileset.image) == "magic_pool0.png" then
            local count = tonumber(tileset.tilecount) or 1

            for id = 0, count - 1 do
                poolGids[tileset.firstgid + id] = true
            end
        end

        -- magic_pool0.png is a tile inside collection of images
        for _, tile in ipairs(tileset.tiles or {}) do
            if filename(tile.image) == "magic_pool0.png" then
                poolGids[tileset.firstgid + tile.id] = true
            end
        end
    end

    local minX = math.huge
    local minY = math.huge
    local foundCount = 0

    -- find pool's actual position in STI map
    for gid in pairs(poolGids) do
        local tile = map.tiles[gid]

        for _, instance in ipairs(map.tileInstances[gid] or {}) do
            if tile and instance.batch then

                local x = instance.x + (instance.layer.x or 0)
                local y = instance.y + (instance.layer.y or 0)

                minX = math.min(minX, x)
                minY = math.min(minY, y)

                -- hide original static tile
                instance.batch:set(
                    instance.id,
                    tile.quad,
                    instance.x,
                    instance.y,
                    instance.r or 0,
                    0,
                    0
                )

                foundCount = foundCount + 1
            end
        end
    end

    if foundCount > 0 then
        poolX = minX
        poolY = minY
        poolFound = true

        print("Qi pool found at:", poolX, poolY)
        print("Qi pool tiles hidden:", foundCount)
    else
        print("WARNING: Could not find magic_pool0 tile in map")
    end
end

function QiPoolAnimation.update(dt)
    if not poolFound then return end

    timer = timer + dt

    while timer >= frameDuration do
        timer = timer - frameDuration
        currentFrame = currentFrame % #frames + 1
    end
end

function QiPoolAnimation.draw()
    if not poolFound then return end

    love.graphics.setColor(1, 1, 1, 1)
    love.graphics.draw(
        frames[currentFrame],
        poolX,
        poolY
    )
end

return QiPoolAnimation
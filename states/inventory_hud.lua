local Items = require("data.items")
local Inventory = require("systems.inventory")
local HUD = {}

local itemIds, selected, message
local titleFont, bodyFont
HUD.isOpen = false

-- refresh the list of items in the inventory when used or open
local function refresh(player)
    itemIds = {}
    for id, quantity in pairs(player.inventory) do
        if Items[id] and quantity > 0 then
            itemIds[#itemIds + 1] = id
        end
    end
    table.sort(itemIds)
    selected = math.max(1, math.min(selected, #itemIds))
end

-- initializes the inventory HUD with fonts
function HUD.init(title, body)
    titleFont, bodyFont = title, body
    HUD.isOpen = false
end

-- opens the inventory HUD and refreshes the list of items
function HUD.open(player)
    selected, message = 1, nil
    refresh(player)
    HUD.isOpen = true
end

-- scrolls through the items
function HUD.keypressed(key, player)
    if key == "escape" or key == "i" then
        HUD.isOpen = false
    elseif key == "up" then
        selected = math.max(1, selected - 1)
    elseif key == "down" then
        selected = math.min(math.max(1, #itemIds), selected + 1)
    elseif (key == "return" or key == "kpenter") and itemIds[selected] then
        local _, result = Inventory.use(player, itemIds[selected])
        message = result
        refresh(player)
    end
end

function HUD.draw(player, canOpen)
    local g = love.graphics
    local width, height = g.getDimensions()
    g.push("all")
    g.setFont(bodyFont)

    if not HUD.isOpen then
        if canOpen then
            g.setColor(0.08, 0.10, 0.13, 0.93)
            g.rectangle("fill", 10, height - 42, 120, 32, 5)
            g.setColor(0.94, 0.92, 0.85)
            g.print("I   Inventory", 20, height - 36)
        end
        g.pop()
        return
    end

    local panelWidth = math.min(440, width - 24)
    local rows = math.max(1, math.min(6, math.floor((height - 210) / 32)))
    local panelHeight = 180 + rows * 32
    local x = math.floor((width - panelWidth) / 2)
    local y = math.floor((height - panelHeight) / 2)
    local left, innerWidth = x + 18, panelWidth - 36

    g.setColor(0, 0, 0, 0.55)
    g.rectangle("fill", 0, 0, width, height)
    g.setColor(0.09, 0.12, 0.15)
    g.rectangle("fill", x, y, panelWidth, panelHeight, 8)
    g.setColor(0.42, 0.36, 0.23)
    g.rectangle("line", x, y, panelWidth, panelHeight, 8)
    g.setColor(0.95, 0.89, 0.72)
    g.setFont(titleFont)
    g.print("Inventory", left, y + 13)
    g.setFont(bodyFont)

    local first = math.max(1, selected - rows + 1)
    for index = first, math.min(#itemIds, first + rows - 1) do
        local id = itemIds[index]
        local rowY = y + 52 + (index - first) * 32
        if index == selected then
            g.setColor(0.30, 0.25, 0.16)
            g.rectangle("fill", left, rowY, innerWidth, 28, 4)
        end
        g.setColor(0.96, 0.94, 0.88)
        g.print(Items[id].name, left + 8, rowY + 4)
        g.printf("×" .. Inventory.count(player, id), left, rowY + 4, innerWidth - 8, "right")
    end

    local item = Items[itemIds[selected]]
    g.setColor(0.78, 0.80, 0.82)
    if item then
        g.printf(item.description, left, y + 60 + rows * 32, innerWidth)
    else
        g.print("Your inventory is empty.", left, y + 57)
    end
    if message then
        g.setColor(0.97, 0.82, 0.52)
        g.printf(message, left, y + panelHeight - 62, innerWidth)
    end
    g.setColor(0.78, 0.80, 0.82)
    g.print(item and "↑ ↓ Select    Enter Use    I / Esc Close" or "I / Esc Close",
        left, y + panelHeight - 31)
    g.pop()
end

return HUD

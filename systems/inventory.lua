local Items = require("data.items")

local Inventory = {}

local restoredStats = {
    restore_hp = { current = "hp", maximum = "maxHp", label = "HP" },
    restore_qi = { current = "qi", maximum = "maxQi", label = "Qi" },
}

function Inventory.count(player, itemId)
    return player.inventory[itemId] or 0
end

function Inventory.add(player, itemId, quantity)
    quantity = quantity or 1

    if not Items[itemId] then
        return false, "Unknown item."
    end

    if type(quantity) ~= "number" or quantity < 1 or quantity % 1 ~= 0 then
        return false, "Quantity must be a positive whole number."
    end

    player.inventory[itemId] = Inventory.count(player, itemId) + quantity
    return true
end

function Inventory.use(player, itemId)
    local item = Items[itemId]
    local count = Inventory.count(player, itemId)

    if not item or count == 0 then
        return false, "You don't have that item."
    end

    local stat = item.effect and restoredStats[item.effect.kind]
    if not stat then
        return false, "You can't use that item here."
    end

    local missing = player[stat.maximum] - player[stat.current]
    if missing <= 0 then
        return false, stat.label .. " is already full."
    end

    local restored = math.min(item.effect.amount, missing)
    player[stat.current] = player[stat.current] + restored

    if item.type == "consumable" then
        player.inventory[itemId] = count > 1 and count - 1 or nil
    end

    return true, ("Restored %s %s."):format(restored, stat.label)
end

return Inventory
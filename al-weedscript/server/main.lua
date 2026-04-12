local ESX = exports['es_extended']:getSharedObject()

local activeDeliveries = {}

-- ================================================
-- HELPERS
-- ================================================
local function GetXPlayer(source)
    return ESX.GetPlayerFromId(source)
end

local function HasJob(xPlayer, minGrade)
    local j = xPlayer.getJob()
    return j.name == Config.Job and j.grade >= (minGrade or 0)
end

-- Check if an item name is a raw weed that needs rolling first
local function IsRawWeed(itemName)
    for _, v in ipairs(Config.RawWeedItems) do
        if v == itemName then return true end
    end
    return false
end

-- Check if an item name is a rollable/smokable joint
local function IsSmokable(itemName)
    for _, v in ipairs(Config.SmokableItems) do
        if v == itemName then return true end
    end
    return false
end

-- ================================================
-- CALLBACKS
-- ================================================

lib.callback.register('al-weedscript:GetMaxGrade', function(source)
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return 0 end
    return xPlayer.getJob().grade
end)

lib.callback.register('al-weedscript:CanManage', function(source)
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return false end
    return HasJob(xPlayer, 3)
end)

lib.callback.register('al-weedscript:GetAllEmployees', function(source)
    local employees = {}
    for _, playerId in ipairs(ESX.GetPlayers()) do
        local target = ESX.GetPlayerFromId(playerId)
        if target then
            local j = target.getJob()
            if j.name == Config.Job then
                employees[tostring(playerId)] = {
                    empSource = playerId,
                    name      = target.getName(),
                    grade     = { level = j.grade, name = j.grade_label },
                }
            end
        end
    end
    return employees
end)

lib.callback.register('al-weedscript:GetSocietyMoney', function(source)
    return MySQL.scalar.await('SELECT money FROM weed_society LIMIT 1') or 0
end)

lib.callback.register('al-weedscript:GetBoxes', function(source)
    return MySQL.scalar.await('SELECT boxes FROM weed_storage LIMIT 1') or 0
end)

lib.callback.register('al-weedscript:GetJobGrades', function(source)
    return MySQL.query.await(
        'SELECT grade, name, label FROM job_grades WHERE job_name = ? ORDER BY grade ASC',
        { Config.Job }
    ) or {}
end)

lib.callback.register('al-weedscript:GetStash', function(source)
    exports.ox_inventory:RegisterStash('weed_owner_stash', 'Weed Storage', 50, 100000, false, { [Config.Job] = 3 })
    return true
end)

lib.callback.register('al-weedscript:BuyItem', function(source, data)
    if type(data) ~= 'table' or not data.name then return false end
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return false end

    local itemCfg = nil
    for _, v in pairs(Config.Items) do
        if v.name == data.name then itemCfg = v break end
    end
    if not itemCfg then return false end

    local amount    = math.max(1, math.floor(tonumber(data.amount) or 1))
    local totalCost = itemCfg.price * amount

    if xPlayer.getMoney() < totalCost then
        TriggerClientEvent('al-weedscript:Notify', source, 'Not enough money!', 'error')
        return false
    end

    local boxes = MySQL.scalar.await('SELECT boxes FROM weed_storage LIMIT 1') or 0
    if boxes < amount then
        TriggerClientEvent('al-weedscript:Notify', source, 'Not enough stock in the store!', 'error')
        return false
    end

    xPlayer.removeMoney(totalCost)
    xPlayer.addInventoryItem(itemCfg.name, amount)
    MySQL.update.await('UPDATE weed_storage SET boxes = boxes - ? WHERE boxes >= ?', { amount, amount })
    MySQL.update.await('UPDATE weed_society SET money = money + ?', { totalCost })
    TriggerClientEvent('al-weedscript:Notify', source,
        ('Purchased %s x%d for $%d'):format(itemCfg.label, amount, totalCost), 'success')
    return true
end)

lib.callback.register('al-weedscript:MoneyTransaction', function(source, data)
    if type(data) ~= 'table' then return false end
    local xPlayer = GetXPlayer(source)
    if not xPlayer or not HasJob(xPlayer, 3) then
        TriggerClientEvent('al-weedscript:Notify', source, 'No permission.', 'error')
        return false
    end
    local amount = math.floor(tonumber(data.amount) or 0)
    if amount <= 0 then return false end

    if data.action == 'deposit' then
        if xPlayer.getMoney() < amount then
            TriggerClientEvent('al-weedscript:Notify', source, 'Not enough money!', 'error')
            return false
        end
        xPlayer.removeMoney(amount)
        MySQL.update.await('UPDATE weed_society SET money = money + ?', { amount })
        TriggerClientEvent('al-weedscript:Notify', source, ('Deposited $%d to the shop.'):format(amount), 'success')
        return true
    elseif data.action == 'withdraw' then
        local balance = MySQL.scalar.await('SELECT money FROM weed_society LIMIT 1') or 0
        if balance < amount then
            TriggerClientEvent('al-weedscript:Notify', source, 'Not enough funds in shop!', 'error')
            return false
        end
        MySQL.update.await('UPDATE weed_society SET money = money - ? WHERE money >= ?', { amount, amount })
        xPlayer.addMoney(amount)
        TriggerClientEvent('al-weedscript:Notify', source, ('Withdrew $%d from the shop.'):format(amount), 'success')
        return true
    end
    return false
end)

lib.callback.register('al-weedscript:EmployeeTransaction', function(source, data)
    if type(data) ~= 'table' then return false end
    local xPlayer = GetXPlayer(source)
    if not xPlayer or not HasJob(xPlayer, 3) then
        TriggerClientEvent('al-weedscript:Notify', source, 'No permission.', 'error')
        return false
    end

    if data.action == 'hire' then
        TriggerClientEvent('al-weedscript:Notify', source, 'Use /hireweed <serverid> to hire a nearby player.', 'inform')
        return true
    elseif data.action == 'fire' then
        if not data.empSource then return false end
        local target = ESX.GetPlayerFromId(data.empSource)
        if not target then TriggerClientEvent('al-weedscript:Notify', source, 'Player not online.', 'error') return false end
        target.setJob('unemployed', 0)
        TriggerClientEvent('al-weedscript:Notify', source, 'Employee fired!', 'success')
        TriggerClientEvent('al-weedscript:Notify', data.empSource, 'You have been fired!', 'error')
        return true
    elseif data.action == 'promote' then
        if not data.empSource or not data.newGrade then return false end
        local target = ESX.GetPlayerFromId(data.empSource)
        if not target then return false end
        target.setJob(Config.Job, math.min(tonumber(data.newGrade), 2))
        TriggerClientEvent('al-weedscript:Notify', source, 'Employee promoted!', 'success')
        TriggerClientEvent('al-weedscript:Notify', data.empSource, 'You have been promoted!', 'success')
        return true
    elseif data.action == 'demote' then
        if not data.empSource or not data.newGrade then return false end
        local target = ESX.GetPlayerFromId(data.empSource)
        if not target then return false end
        target.setJob(Config.Job, math.max(tonumber(data.newGrade), 0))
        TriggerClientEvent('al-weedscript:Notify', source, 'Employee demoted!', 'success')
        TriggerClientEvent('al-weedscript:Notify', data.empSource, 'You have been demoted!', 'error')
        return true
    end
    return false
end)

lib.callback.register('al-weedscript:StartDelivery', function(source, plate)
    if not plate or plate == '' then return false end
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return false end
    if not HasJob(xPlayer, 0) then
        TriggerClientEvent('al-weedscript:Notify', source, 'You are not a weed employee!', 'error')
        return false
    end
    local boxes = MySQL.scalar.await('SELECT boxes FROM weed_storage LIMIT 1') or 0
    if boxes < 100 then
        TriggerClientEvent('al-weedscript:Notify', source, 'Not enough leaves in storage (need 100)!', 'error')
        return false
    end
    MySQL.update.await('UPDATE weed_storage SET boxes = boxes - 100 WHERE boxes >= 100')
    activeDeliveries[plate] = { source = source, startTime = os.time() }
    return true
end)

lib.callback.register('al-weedscript:server:getItem', function(source, plate)
    if not plate then return false end
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return false end
    local delivery = activeDeliveries[plate]
    if not delivery or delivery.source ~= source then
        TriggerClientEvent('al-weedscript:Notify', source, 'No active delivery for this vehicle!', 'error')
        return false
    end
    local reward = math.random(500, 1500)
    xPlayer.addMoney(reward)
    MySQL.update.await('UPDATE weed_society SET money = money + ?', { math.floor(reward * 0.2) })
    activeDeliveries[plate] = nil
    TriggerClientEvent('al-weedscript:Notify', source,
        ('Delivery complete! Earned $%d. Return the vehicle.'):format(reward), 'success')
    return true
end)

-- ================================================
-- EVENTS
-- ================================================

RegisterNetEvent('al-weedscript:server:FinishDelivery', function()
    local source = source
    TriggerClientEvent('al-weedscript:Notify', source, 'Vehicle returned. Great work!', 'success')
end)

-- ================================================
-- SMOKING EVENTS
-- ================================================

-- Called when a joint/blunt is fully smoked — server already removed the item
-- when use was triggered, so nothing extra needed here except logging if desired
RegisterNetEvent('al-weedscript:FinishedJoint', function(itemName)
    -- item was already removed on first use trigger; nothing to do
end)

-- Pass joint to a nearby player
RegisterNetEvent('al-weedscript:PassJoint', function(targetServerId, hitsRemaining, itemName)
    local source = source
    if not targetServerId or not hitsRemaining then return end
    -- Send the joint to the target player's client
    TriggerClientEvent('al-weedscript:ReceiveJoint', targetServerId, itemName, hitsRemaining)
    TriggerClientEvent('al-weedscript:Notify', targetServerId,
        ('Someone passed you a joint! %d hits remaining.'):format(hitsRemaining), 'success')
end)

-- ================================================
-- HIRE COMMAND
-- ================================================
RegisterCommand('hireweed', function(source, args)
    local xPlayer = GetXPlayer(source)
    if not xPlayer or not HasJob(xPlayer, 3) then
        TriggerClientEvent('al-weedscript:Notify', source, 'No permission.', 'error')
        return
    end
    local targetId = tonumber(args[1])
    if not targetId then
        TriggerClientEvent('al-weedscript:Notify', source, 'Usage: /hireweed <serverid>', 'error')
        return
    end
    local target = ESX.GetPlayerFromId(targetId)
    if not target then
        TriggerClientEvent('al-weedscript:Notify', source, 'Player not found.', 'error')
        return
    end
    target.setJob(Config.Job, 0)
    TriggerClientEvent('al-weedscript:Notify', source, ('Hired %s!'):format(target.getName()), 'success')
    TriggerClientEvent('al-weedscript:Notify', targetId, ('You have been hired at the %s shop!'):format(Config.Job), 'success')
end, false)

-- ================================================
-- USABLE ITEMS
-- ================================================

-- Raw weed bags — MUST be rolled first, cannot be smoked directly
for _, itemName in ipairs(Config.RawWeedItems) do
    local name = itemName
    ESX.RegisterUsableItem(name, function(source)
        local xPlayer = GetXPlayer(source)
        if not xPlayer then return end
        -- Check if the player has rolling paper AND lighter
        local paper  = xPlayer.getInventoryItem('rollingpaper')
        local ltr    = xPlayer.getInventoryItem('lighter')
        if paper and paper.count >= 1 and ltr and ltr.count >= 1 then
            -- Auto-roll: consume paper + lighter, remove the weed, give a joint
            xPlayer.removeInventoryItem(name, 1)
            xPlayer.removeInventoryItem('rollingpaper', 1)
            xPlayer.removeInventoryItem('lighter', 1)
            -- Give joint in inventory then immediately start the smoking session
            -- (we don't add to inventory — the joint is being lit right now)
            local hits = math.random(Config.HitsMin, Config.HitsMax)
            TriggerClientEvent('al-weedscript:StartSmoking', source, name, hits)
            TriggerClientEvent('al-weedscript:Notify', source, ('Rolled and lit a joint! %d hits.'):format(hits), 'success')
        else
            -- Missing paper or lighter — tell them what they need
            local missing = {}
            if not paper or paper.count < 1 then missing[#missing+1] = 'Rolling Paper' end
            if not ltr   or ltr.count   < 1 then missing[#missing+1] = 'Lighter'       end
            TriggerClientEvent('al-weedscript:Notify', source,
                ('You need %s to roll a joint.'):format(table.concat(missing, ' and ')), 'error')
        end
    end)
end

-- Pre-rolled joints (item 'joint') — can be smoked directly
ESX.RegisterUsableItem('joint', function(source)
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return end
    -- Remove the joint from inventory and start the smoking session
    xPlayer.removeInventoryItem('joint', 1)
    local hits = math.random(Config.HitsMin, Config.HitsMax)
    TriggerClientEvent('al-weedscript:StartSmoking', source, 'joint', hits)
end)

-- Lighter alone — craft a joint into inventory (old crafting path kept)
ESX.RegisterUsableItem('lighter', function(source)
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return end
    local paper = xPlayer.getInventoryItem('rollingpaper')
    local weed  = xPlayer.getInventoryItem('bagged_weed')
    if paper and paper.count >= 1 and weed and weed.count >= 1 then
        xPlayer.removeInventoryItem('rollingpaper', 1)
        xPlayer.removeInventoryItem('bagged_weed', 1)
        xPlayer.addInventoryItem('joint', 1)
        TriggerClientEvent('al-weedscript:Notify', source, 'You rolled a joint! Use it to smoke.', 'success')
    else
        TriggerClientEvent('al-weedscript:Notify', source,
            'You need rolling paper and bagged weed to roll a joint.', 'error')
    end
end)

ESX.RegisterUsableItem('rollingpaper', function(source)
    TriggerClientEvent('al-weedscript:Notify', source,
        'Use your lighter with rolling paper and weed to roll a joint.', 'inform')
end)

-- Edibles
ESX.RegisterUsableItem('weed_edible', function(source)
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return end
    xPlayer.removeInventoryItem('weed_edible', 1)
    TriggerClientEvent('al-weedscript:UseEdible', source)
end)

ESX.RegisterUsableItem('gummy_edible', function(source)
    local xPlayer = GetXPlayer(source)
    if not xPlayer then return end
    xPlayer.removeInventoryItem('gummy_edible', 1)
    TriggerClientEvent('al-weedscript:UseEdible', source)
end)
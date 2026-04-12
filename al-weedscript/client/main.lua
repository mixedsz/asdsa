local ESX = exports['es_extended']:getSharedObject()

-- ================================================
-- STATE
-- ================================================
local carryPackage  = nil
local onDuty        = false
local entities      = {}
local targets       = {}
local route         = nil
local vehicle = {
    entity = nil,
    id     = nil,
    plate  = nil
}
local completed      = false
local markerRunning  = false
local maxGrade       = 0
local weedLeaves     = 0
local pickupZoneId   = nil

-- ================================================
-- NOTIFY
-- ================================================
function Notify(text, ntype)
    lib.notify({
        title       = 'Weed Store!',
        description = text,
        type        = ntype or 'error',
        position    = 'top',
        duration    = 5000,
    })
end

-- ================================================
-- BLIP HELPERS
-- ================================================
function createRouteBlip(coords)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, 1)
    SetBlipColour(blip, 11)
    SetBlipRoute(blip, true)
    return blip
end

local function removeRouteBlip()
    if route ~= nil then
        RemoveBlip(route)
        route = nil
    end
end

-- ================================================
-- MARKER THREAD  (one at a time)
-- ================================================
function StartMarker(coords)
    markerRunning = false
    Wait(100)
    markerRunning = true
    CreateThread(function()
        while markerRunning do
            DrawMarker(
                2,
                coords.x, coords.y, coords.z + 2.5,
                0.0, 0.0, 0.0,
                180.0, 0.0, 0.0,
                0.5, 0.5, 0.5,
                255, 255, 0, 100,
                false, false, 2, true, nil, nil, false
            )
            Wait(0)
        end
    end)
end

function StopMarker()
    markerRunning = false
end

-- ================================================
-- REMOVE PICKUP ZONE
-- ================================================
local function RemovePickupZone()
    if pickupZoneId ~= nil then
        exports['ox_target']:removeZone(pickupZoneId)
        pickupZoneId = nil
    end
end

-- ================================================
-- STARTUP
-- ================================================
function StartScript()
    for _, zoneId in pairs(targets) do
        exports['ox_target']:removeZone(zoneId)
    end
    for _, ent in pairs(entities) do
        if DoesEntityExist(ent) then DeleteEntity(ent) end
    end
    RemovePickupZone()
    StopMarker()
    targets    = {}
    entities   = {}
    weedLeaves = 0

    maxGrade = lib.callback.await('al-weedscript:GetMaxGrade')

    local extraOptions = {
        ['DutyLocation'] = {
            icon     = 'fas fa-clipboard-list',
            label    = 'Box Amount',
            distance = 2.5,
            onSelect = function()
                Notify('Weed Leaves in storage: ' .. weedLeaves, 'success')
            end,
        },
        ['OutsideDelivery'] = {
            icon        = 'fas fa-car',
            label       = 'Return Vehicle',
            distance    = 2.5,
            onSelect    = function() ReturnVehicle() end,
            canInteract = function()
                return completed or (vehicle.entity ~= nil and not DoesEntityExist(vehicle.entity))
            end,
        },
    }

    for k, v in pairs(Config.Targets) do
        local targetoptions = {
            {
                icon     = 'fas fa-box-open',
                label    = v.label,
                distance = 2.5,
                onSelect = function() TriggerTarget(k) end,
            }
        }

        if extraOptions[k] then
            table.insert(targetoptions, extraOptions[k])
        end

        if not v.model then
            local zoneId = exports['ox_target']:addBoxZone({
                coords   = vector3(v.coords.x, v.coords.y, v.coords.z),
                size     = vec3(2.5, 2.5, 2.5),
                rotation = v.coords.w,
                debug    = false,
                options  = targetoptions,
            })
            targets[k] = zoneId
        else
            lib.requestModel(v.model)
            local ped = CreatePed(
                4,
                GetHashKey(v.model),
                v.coords.x, v.coords.y, v.coords.z,
                v.coords.w,
                false, false
            )
            PlaceObjectOnGroundProperly(ped)
            SetEntityHeading(ped, v.coords.w)
            SetPedCanBeTargetted(ped, false)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            FreezeEntityPosition(ped, true)

            entities[k] = ped
            exports['ox_target']:addLocalEntity(ped, targetoptions)
        end
    end
end

-- ================================================
-- CLEANUP
-- ================================================
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    StopMarker()
    RemovePickupZone()
    if RecycleBlips then
        for _, v in pairs(RecycleBlips) do RemoveBlip(v) end
    end
    for _, zoneId in pairs(targets) do
        exports['ox_target']:removeZone(zoneId)
    end
    for _, ent in pairs(entities) do
        if DoesEntityExist(ent) then DeleteEntity(ent) end
    end
end)

-- ================================================
-- DUTY TOGGLE
-- ================================================
function ToggleDuty()
    onDuty = not onDuty
    if onDuty then
        Notify('You have clocked in', 'success')
        GetRandomPackage()
    else
        Notify('You have clocked out', 'error')
        RemovePickupZone()
        if carryPackage then
            DetachEntity(carryPackage, true, true)
            DeleteObject(carryPackage)
            carryPackage = nil
            ClearPedTasksImmediately(PlayerPedId())
        end
        if vehicle.entity ~= nil then ReturnVehicle() end
        StopMarker()
    end
end

-- ================================================
-- PACKAGE PICKUP
-- Uses a sphere zone centred on the weed plant cluster so
-- the entire prop group (prop_weed_01 etc.) is targetable,
-- not just a tiny box at the centre point.
-- ================================================
function GetRandomPackage()
    RemovePickupZone()
    StopMarker()
    Wait(200)

    local loc = Config.Pickup.locations[math.random(1, #Config.Pickup.locations)]
    local pv3 = vector3(loc.x, loc.y, loc.z)
    local radius = Config.Pickup.zoneRadius or 3.0

    Notify('Go pickup the Leaves!', 'success')
    StartMarker(pv3)

    -- Use a sphere zone so the entire weed plant cluster is interactable
    -- from any angle without having to find a precise spot.
    pickupZoneId = exports['ox_target']:addSphereZone({
        coords  = pv3,
        radius  = radius,
        debug   = false,
        options = {
            {
                icon     = 'fas fa-leaf',
                label    = 'Pickup Leaves',
                distance = radius + 0.5,
                onSelect = function()
                    PickupPackage(pv3)
                end,
            }
        },
    })
end

function PickupPackage(packageCoords)
    if not onDuty then
        return Notify('You must be on duty to pickup leaves', 'error')
    end
    if carryPackage then
        return Notify('You are already carrying leaves', 'error')
    end

    local progress = lib.progressBar({
        position     = 'bottom',
        duration     = 5000,
        label        = 'Collecting Leaves',
        useWhileDead = false,
        canCancel    = true,
        disable      = { move = true, combat = true },
        anim         = {
            dict = 'amb@world_human_gardener_plant@male@idle_a',
            clip = 'idle_a',
            flag = 0,
        },
    })
    if not progress then return end

    RemovePickupZone()
    StopMarker()
    ClearPedTasks(PlayerPedId())
    Wait(100)

    lib.requestAnimDict('anim@heists@box_carry@')
    TaskPlayAnim(
        PlayerPedId(), 'anim@heists@box_carry@', 'idle',
        5.0, -1, -1, 50, 0, false, false, false
    )

    lib.requestModel(Config.Pickup.model)
    local pos = GetEntityCoords(PlayerPedId(), true)
    carryPackage = CreateObject(
        GetHashKey(Config.Pickup.model),
        pos.x, pos.y, pos.z,
        true, true, true
    )
    AttachEntityToEntity(
        carryPackage, PlayerPedId(),
        GetPedBoneIndex(PlayerPedId(), 57005),
        0.05, 0.1, -0.3,
        300.0, 250.0, 20.0,
        true, true, false, true, 1, true
    )

    Notify('Drop the Leaves to the lady.', 'success')
    StartMarker(vector3(
        Config.Targets.DropLocation.coords.x,
        Config.Targets.DropLocation.coords.y,
        Config.Targets.DropLocation.coords.z
    ))
end

-- ================================================
-- DROP PACKAGE
-- ================================================
function DropPackage()
    if not carryPackage then
        return Notify('You are not carrying anything', 'error')
    end

    local progress = lib.progressBar({
        position     = 'bottom',
        duration     = 5000,
        label        = 'Delivering Leaves',
        useWhileDead = false,
        canCancel    = true,
        disable      = { move = true, combat = true },
    })
    if not progress then return end

    ClearPedTasks(PlayerPedId())
    DetachEntity(carryPackage, true, true)
    DeleteObject(carryPackage)
    carryPackage = nil
    ClearPedTasksImmediately(PlayerPedId())

    local gained = math.random(5, 10)
    weedLeaves   = weedLeaves + gained
    StopMarker()
    Notify(('+%d leaves (%d total). Go get another one!'):format(gained, weedLeaves), 'success')

    if onDuty then
        Wait(500)
        GetRandomPackage()
    end
end

-- ================================================
-- DELIVERY
-- ================================================
function spawnVehicle(model)
    local hash = GetHashKey(model)
    lib.requestModel(hash)
    for _, v in pairs(Config.Vehicle.spawns) do
        if not IsPositionOccupied(v.x, v.y, v.z, 1.5, false, true, false, false, false, 0, false) then
            local ent = CreateVehicle(hash, v.x, v.y, v.z, v.w, true, false)
            SetVehicleFuelLevel(ent, 100.0)
            SetEntityAsMissionEntity(ent, true, true)
            return ent
        end
    end
    return nil
end

function DeliveryStart()
    if weedLeaves < 100 then
        return Notify('Not enough Weed Leaves in storage (need 100)', 'error')
    end
    if vehicle.entity ~= nil and DoesEntityExist(vehicle.entity) then
        return Notify('You already have a delivery vehicle', 'error')
    end

    local DeliveryCoords = Config.Vehicle.dropoff
    vehicle.entity = spawnVehicle(Config.Vehicle.model)
    if not vehicle.entity then
        return Notify('No available parking spots', 'error')
    end

    vehicle.id    = NetworkGetNetworkIdFromEntity(vehicle.entity)
    vehicle.plate = ('WEED%s'):format(math.random(1000, 9999))
    SetVehicleNumberPlateText(vehicle.entity, vehicle.plate)

    local granted = lib.callback.await('al-weedscript:StartDelivery', false, GetVehicleNumberPlateText(vehicle.entity))
    if not granted then
        DeleteEntity(vehicle.entity)
        vehicle.entity = nil
        vehicle.id     = nil
        vehicle.plate  = nil
        return Notify('Could not start delivery. Try again.', 'error')
    end

    weedLeaves = weedLeaves - 100
    TaskWarpPedIntoVehicle(PlayerPedId(), vehicle.entity, -1)
    removeRouteBlip()
    route = createRouteBlip(DeliveryCoords)

    exports['ox_target']:addLocalEntity(vehicle.entity, {
        {
            icon        = 'fas fa-box-open',
            label       = 'Deliver Weed',
            distance    = 2.5,
            onSelect    = function() DropOffTruck() end,
            canInteract = function()
                if completed then return false end
                local pp = GetEntityCoords(PlayerPedId())
                return #(pp - vec3(DeliveryCoords.x, DeliveryCoords.y, DeliveryCoords.z)) < 10.0
            end,
        }
    })

    Notify('Head to the GPS marker to deliver!', 'success')
end

function DropOffTruck()
    if completed then return end

    local progress = lib.progressBar({
        position     = 'bottom',
        duration     = 5000,
        label        = 'Delivering Weed',
        useWhileDead = false,
        canCancel    = true,
        disable      = { move = true, combat = true },
    })
    if not progress then return end

    local plate   = GetVehicleNumberPlateText(vehicle.entity)
    local success = lib.callback.await('al-weedscript:server:getItem', false, plate)

    if success then
        completed = true
        removeRouteBlip()
        route = createRouteBlip(Config.Targets.DutyLocation.coords)
        Notify('Weed delivered! Return the vehicle to the depot.', 'success')
    else
        Notify('Delivery failed — return the vehicle.', 'error')
    end
end

function ReturnVehicle()
    removeRouteBlip()
    local ent = vehicle.entity
    if (not ent or not DoesEntityExist(ent)) and vehicle.id then
        ent = NetworkGetEntityFromNetworkId(vehicle.id)
    end
    if ent and DoesEntityExist(ent) then
        SetEntityAsMissionEntity(ent, false, false)
        DeleteVehicle(ent)
        local timer = 0
        while DoesEntityExist(ent) and timer < 5000 do
            Wait(500)
            timer = timer + 500
            DeleteVehicle(ent)
        end
    end
    if completed then
        TriggerServerEvent('al-weedscript:server:FinishDelivery')
    else
        weedLeaves = weedLeaves + 100
        Notify('Vehicle returned without completing delivery. Leaves restored.', 'inform')
    end
    vehicle.entity = nil
    vehicle.id     = nil
    vehicle.plate  = nil
    completed      = false
end

-- ================================================
-- TARGET DISPATCH
-- ================================================
function TriggerTarget(Func)
    local FuncTable = {
        ['DropLocation']    = DropPackage,
        ['DutyLocation']    = ToggleDuty,
        ['OutsideDelivery'] = DeliveryStart,
        ['OpenShop']        = OpenUI,
        ['OpenBossMenu']    = OpenBossMenu,
    }
    if FuncTable[Func] then FuncTable[Func]() end
end

-- ================================================
-- BOSS MENU
-- ================================================
function OpenBossMenu()
    if lib.callback.await('al-weedscript:CanManage', false) then
        local mData = {
            employees = lib.callback.await('al-weedscript:GetAllEmployees'),
            money     = lib.callback.await('al-weedscript:GetSocietyMoney'),
            used      = lib.callback.await('al-weedscript:GetBoxes'),
            max       = 1000,
            jobGrades = lib.callback.await('al-weedscript:GetJobGrades'),
        }
        SendNUIMessage({ openManagement = true, managementData = mData })
        SetNuiFocus(true, true)
    else
        Notify('You do not have permission to manage this store.', 'error')
    end
end

-- ================================================
-- SHOP UI
-- ================================================
function OpenUI()
    local countToSend = lib.callback.await('al-weedscript:GetBoxes')
    SendNUIMessage({
        open      = true,
        inventory = Config.ImagesPath,
        items     = Config.Items,
        count     = countToSend,
    })
    SetNuiFocus(true, true)
end

-- ================================================
-- NUI CALLBACKS
-- ================================================
RegisterNUICallback('CloseLaptop', function(_, cb)
    SetNuiFocus(false, false)
    cb('ok')
end)

RegisterNUICallback('OpenInventory', function(_, cb)
    if lib.callback.await('al-weedscript:CanManage', false) then
        local opened = exports.ox_inventory:openInventory('stash', {
            id    = 'weed_owner_stash',
            label = 'Weed Storage',
        })
        if not opened then
            lib.callback.await('al-weedscript:GetStash', false)
            exports.ox_inventory:openInventory('stash', {
                id    = 'weed_owner_stash',
                label = 'Weed Storage',
            })
        end
    end
    cb('ok')
end)

RegisterNUICallback('BuyItem', function(data, cb)
    if type(data) ~= 'table' then cb('err') return end
    for _, entry in ipairs(data) do
        local itemCfg = Config.Items[tonumber(entry.id)]
        if itemCfg then
            lib.callback.await('al-weedscript:BuyItem', false, { name = itemCfg.name, amount = entry.amount or 1 })
        end
    end
    cb('ok')
end)

RegisterNUICallback('MoneyTransaction', function(data, cb)
    if type(data) ~= 'table' then cb('err') return end
    lib.callback.await('al-weedscript:MoneyTransaction', false, data)
    cb('ok')
end)

RegisterNUICallback('EmployeeTransaction', function(data, cb)
    if type(data) ~= 'table' then cb('err') return end
    lib.callback.await('al-weedscript:EmployeeTransaction', false, data)
    cb('ok')
end)

-- ================================================
-- EDIBLE USE  (kept here, separate from smoking system)
-- ================================================
RegisterNetEvent('al-weedscript:UseEdible', function()
    local PlayerPed = PlayerPedId()
    lib.requestAnimDict('mp_player_inteat@burger')
    TaskPlayAnim(PlayerPed, 'mp_player_inteat@burger', 'mp_player_int_eat_burger_fp', 8.0, -8.0, -1, 49, 0, false, false, false)

    if lib.progressBar({
        position     = 'bottom',
        duration     = 2000,
        label        = 'Eating Edible',
        useWhileDead = false,
        canCancel    = true,
        disable      = { combat = true },
    }) then
        local maxHealth = GetEntityMaxHealth(PlayerPed)
        SetEntityHealth(PlayerPed, math.min(maxHealth, GetEntityHealth(PlayerPed) + 20))
        TriggerEvent('esx_status:add',    'hunger', 20000)
        TriggerEvent('esx_status:remove', 'thirst', 20000)
        StartScreenEffect(Config.HighEffect, 3.0, false)
        SetPedIsDrunk(PlayerPed, true)
        ShakeGameplayCam('DRUNK_SHAKE', Config.CamShakeAmount)
        ClearPedTasks(PlayerPed)
        Wait(30000)
        SetPedIsDrunk(PlayerPed, false)
        ShakeGameplayCam('DRUNK_SHAKE', 0.0)
        StopScreenEffect(Config.HighEffect)
    else
        ClearPedTasks(PlayerPed)
        Notify('Cancelled', 'error')
    end
end)

-- ================================================
-- NOTIFY RELAY
-- ================================================
RegisterNetEvent('al-weedscript:Notify', function(text, ntype)
    Notify(text, ntype)
end)

-- ================================================
-- BOOTSTRAP
-- ================================================
RegisterNetEvent('esx:playerLoaded', function()
    Wait(2000)
    StartScript()
end)

AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Wait(2000)
    StartScript()
end)
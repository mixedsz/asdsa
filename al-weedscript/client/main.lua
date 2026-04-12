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
-- BLIP HELPER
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
-- MARKER THREAD  (only one runs at a time)
-- ================================================
function StartMarker(coords)
    markerRunning = false
    Wait(50)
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
            Wait(1)
        end
    end)
end

function StopMarker()
    markerRunning = false
end

-- ================================================
-- STARTUP
-- ================================================
function StartScript()
    maxGrade   = lib.callback.await('al-weedscript:GetMaxGrade')
    weedLeaves = 0

    -- Extra options attached to specific targets
    local otheroptions = {
        ['DutyLocation'] = {
            icon     = 'fas fa-clipboard-list',
            label    = 'Box Amount',
            groups   = { [Config.Job] = 0 },
            onSelect = function()
                Notify('Weed Leaves in storage: ' .. weedLeaves, 'success')
            end,
            distance = 1.5,
        },
        ['OutsideDelivery'] = {
            icon     = 'fas fa-car',
            label    = 'Return Vehicle',
            groups   = { [Config.Job] = 0 },
            onSelect = function() ReturnVehicle() end,
            canInteract = function()
                return completed or (vehicle.entity ~= nil and not DoesEntityExist(vehicle.entity))
            end,
            distance = 1.5,
        },
    }

    for k, v in pairs(Config.Targets) do
        local targetoptions = {}

        local opt = {
            icon     = 'fas fa-box-open',
            label    = v.label,
            onSelect = function() TriggerTarget(k) end,
            distance = 1.5,
        }

        if k == 'OpenShop' then
            opt.groups = { [Config.Job] = 0 }
        end

        table.insert(targetoptions, opt)

        if otheroptions[k] then
            table.insert(targetoptions, otheroptions[k])
        end

        if not v.model then
            -- Box zone (no ped)
            local zoneId = exports['ox_target']:addBoxZone({
                coords   = vector3(v.coords.x, v.coords.y, v.coords.z),
                size     = vec3(2.5, 2.5, 2.5),
                rotation = v.coords.w,
                debug    = false,
                options  = targetoptions,
                distance = 2.5,
            })
            targets[#targets + 1] = zoneId
        else
            -- Ped entity target
            lib.requestModel(v.model)
            local ped = CreatePed(
                0,
                GetHashKey(v.model),
                v.coords.x, v.coords.y, v.coords.z - 1.0,
                v.coords.w,
                false, false
            )
            SetEntityHeading(ped, v.coords.w)
            SetPedCanBeTargetted(ped, false)
            SetEntityInvincible(ped, true)
            SetBlockingOfNonTemporaryEvents(ped, true)
            FreezeEntityPosition(ped, true)

            entities[#entities + 1] = ped
            exports['ox_target']:addLocalEntity(ped, targetoptions)
        end
    end
end

-- ================================================
-- CLEANUP ON RESOURCE STOP
-- ================================================
AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    StopMarker()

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

        if targets['recycle_package'] then
            exports['ox_target']:removeZone(targets['recycle_package'])
            targets['recycle_package'] = nil
        end

        if carryPackage then
            DetachEntity(carryPackage, true, true)
            DeleteObject(carryPackage)
            carryPackage = nil
            ClearPedTasksImmediately(PlayerPedId())
        end

        if vehicle.entity ~= nil then
            ReturnVehicle()
        end

        StopMarker()
    end
end

-- ================================================
-- PACKAGE PICKUP
-- ================================================
function GetRandomPackage()
    -- Remove any existing zone first
    if targets['recycle_package'] then
        exports['ox_target']:removeZone(targets['recycle_package'])
        targets['recycle_package'] = nil
    end

    local loc = Config.Pickup.locations[math.random(1, #Config.Pickup.locations)]
    local pv3 = vector3(loc.x, loc.y, loc.z)

    Notify('Go pickup the Leaves!', 'success')
    StartMarker(pv3)

    -- Register the pickup zone
    -- ox_target v3 uses 'name' as the zone identifier
    local zoneId = exports['ox_target']:addBoxZone({
        name     = 'recycle_package',
        coords   = pv3,
        size     = vec3(2.5, 2.5, 2.5),
        rotation = loc.w or 0.0,
        debug    = false,
        options  = {
            {
                icon     = 'fas fa-leaf',
                label    = 'Pickup Leaves',
                groups   = { [Config.Job] = 0 },
                onSelect = function()
                    PickupPackage(pv3)
                end,
                distance = 1.5,
            }
        },
        distance = 2.5,
    })

    targets['recycle_package'] = zoneId
end

function PickupPackage(packageCoords)
    if carryPackage then
        return Notify('You are already carrying leaves', 'error')
    end

    if not onDuty then
        return Notify('You must be on duty to pickup leaves', 'error')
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

    if progress then
        -- Remove pickup zone
        if targets['recycle_package'] then
            exports['ox_target']:removeZone(targets['recycle_package'])
            targets['recycle_package'] = nil
        end
        StopMarker()
        ClearPedTasks(PlayerPedId())
        Wait(100)

        -- Carry animation
        lib.requestAnimDict('anim@heists@box_carry@')
        TaskPlayAnim(PlayerPedId(), 'anim@heists@box_carry@', 'idle', 5.0, -1, -1, 50, 0, false, false, false)

        -- Spawn carry prop
        lib.requestModel(Config.Pickup.model)
        local pos = GetEntityCoords(PlayerPedId(), true)
        carryPackage = CreateObject(Config.Pickup.model, pos.x, pos.y, pos.z, true, true, true)
        AttachEntityToEntity(
            carryPackage, PlayerPedId(),
            GetPedBoneIndex(PlayerPedId(), 57005),
            0.05, 0.1, -0.3,
            300.0, 250.0, 20.0,
            true, true, false, true, 1, true
        )

        Notify('Drop the Leaves to the lady.', 'success')

        -- Show marker at drop location
        local dropCoords = vector3(
            Config.Targets.DropLocation.coords.x,
            Config.Targets.DropLocation.coords.y,
            Config.Targets.DropLocation.coords.z
        )
        StartMarker(dropCoords)
    end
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

    if progress then
        ClearPedTasks(PlayerPedId())
        DetachEntity(carryPackage, true, true)
        DeleteObject(carryPackage)
        carryPackage = nil
        ClearPedTasksImmediately(PlayerPedId())

        local gained = math.random(5, 10)
        weedLeaves   = weedLeaves + gained

        StopMarker()
        Notify(('Delivered! Gained %d leaves (%d total). Go get another one.'):format(gained, weedLeaves), 'success')

        if onDuty then
            GetRandomPackage()
        end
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

    -- StartDelivery deducts leaves server-side; keep client in sync
    weedLeaves = weedLeaves - 100

    TaskWarpPedIntoVehicle(PlayerPedId(), vehicle.entity, -1)
    removeRouteBlip()
    route = createRouteBlip(DeliveryCoords)

    -- Drop-off target on the vehicle itself
    exports['ox_target']:addLocalEntity(vehicle.entity, {
        {
            icon     = 'fas fa-box-open',
            label    = 'Deliver Weed',
            onSelect = function() DropOffTruck() end,
            canInteract = function()
                if completed then return false end
                local pp = GetEntityCoords(PlayerPedId())
                return #(pp - vec3(DeliveryCoords.x, DeliveryCoords.y, DeliveryCoords.z)) < 10.0
            end,
            distance = 2.5,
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

    if progress then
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
        -- Give leaves back — delivery was not completed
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
    -- data is an array: { {id = itemKey, amount = n}, ... }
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
-- ITEM USE EVENTS  (fired by server → client)
-- ================================================
RegisterNetEvent('al-weedscript:UseJoint', function()
    local PlayerPed = PlayerPedId()

    TaskStartScenarioInPlace(PlayerPed, 'WORLD_HUMAN_DRUG_DEALER', 0, false)

    if lib.progressBar({
        position     = 'bottom',
        duration     = 2000,
        label        = 'Smoking Joint',
        useWhileDead = false,
        canCancel    = true,
        disable      = { combat = true },
    }) then
        local maxHealth = GetEntityMaxHealth(PlayerPed)
        local newHealth = math.min(maxHealth, math.floor(GetEntityHealth(PlayerPed) + maxHealth / 20))
        SetEntityHealth(PlayerPed, newHealth)

        TriggerEvent('esx_status:remove', 'hunger', 20000)
        TriggerEvent('esx_status:remove', 'thirst', 20000)

        StartScreenEffect('DrugsTrevorClownsFight', 3.0, false)
        SetPedIsDrunk(PlayerPed, true)
        ShakeGameplayCam('DRUNK_SHAKE', 0.5)
        ClearPedTasks(PlayerPed)

        Wait(30000)

        SetPedIsDrunk(PlayerPed, false)
        ShakeGameplayCam('DRUNK_SHAKE', 0.0)
        StopScreenEffect('DrugsTrevorClownsFight')
    else
        ClearPedTasks(PlayerPed)
        Notify('Cancelled', 'error')
    end
end)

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
        local newHealth = math.min(maxHealth, GetEntityHealth(PlayerPed) + 20)
        SetEntityHealth(PlayerPed, newHealth)

        TriggerEvent('esx_status:add',    'hunger', 20000)
        TriggerEvent('esx_status:remove', 'thirst', 20000)

        StartScreenEffect('DrugsTrevorClownsFight', 3.0, false)
        SetPedIsDrunk(PlayerPed, true)
        ShakeGameplayCam('DRUNK_SHAKE', 0.5)
        ClearPedTasks(PlayerPed)

        Wait(30000)

        SetPedIsDrunk(PlayerPed, false)
        ShakeGameplayCam('DRUNK_SHAKE', 0.0)
        StopScreenEffect('DrugsTrevorClownsFight')
    else
        ClearPedTasks(PlayerPed)
        Notify('Cancelled', 'error')
    end
end)

-- ================================================
-- CLIENT NOTIFY RELAY  (server → client)
-- ================================================
RegisterNetEvent('al-weedscript:Notify', function(text, ntype)
    Notify(text, ntype)
end)

-- ================================================
-- BOOTSTRAP
-- ================================================
RegisterNetEvent('esx:playerLoaded', function()
    StartScript()
end)

AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    Wait(1000)
    StartScript()
end)
local ESX = exports['es_extended']:getSharedObject()
local carryPackage = nil
local onDuty = false
local entities = {}
local targets = {}
local route = nil
local vehicle = {
    entity = nil,
    id = nil,
    plate = nil
}
local completed = false
local isThreadRunning = true
local maxGrade = 0
local weedLeaves = 0

function Notify(text, type)
    lib.notify({
        title = 'Weed Store!',
        description = text,
        type = type or 'error',
        position = 'top',
        duration = 5000,
    })
end

function StartScript()
    maxGrade = lib.callback.await('al-weedscript:GetMaxGrade')
    local otheroptions = {
        ['DutyLocation'] = {
            icon = 'fas fa-clipboard-list',
            label = 'Box Amount',
            groups = {['weed'] = 0},
            onSelect = function()
                Notify('Weed Leaves in storage: ' .. weedLeaves, 'success')
            end,
            distance = 1.5
        },
        ['OutsideDelivery'] = {
            icon = 'fas fa-car',
            label = 'Return Vehicle',
            groups = {['weed'] = 0},
            onSelect = function()
                ReturnVehicle()
            end,
            canInteract = function()
                if completed or (not DoesEntityExist(vehicle.entity) and vehicle.entity ~= nil) then return true end
                return false
            end,
            distance = 1.5
        },
    }

    for k, v in pairs(Config.Targets) do
        local targetoptions = {}

            local opt = {
            icon = 'fas fa-box-open',
            label = v.label,
            onSelect = function() TriggerTarget(k) end,
            distance = 1.5
        }
        if k == 'OpenShop' then
            opt.groups = { ['weed'] = 0 }
        end
        table.insert(targetoptions, opt)

        if otheroptions[k] then
            table.insert(targetoptions, otheroptions[k])
        end

        if not v.model then
            targets[#targets+1] = exports['ox_target']:addBoxZone({
                size = vec3(2.5, 2.5, 2.5),
                coords = vector3(v.coords.x, v.coords.y, v.coords.z),
                rotation = v.coords.w,
                debug = false,
                options = targetoptions,
                distance = 2.5
            })
        else
            lib.requestModel(v.model)
            entities[#entities+1] = CreatePed(0, GetHashKey(v.model), v.coords.x, v.coords.y, v.coords.z, true, false, false)
            SetEntityHeading(entities[#entities], v.coords.w)
            SetPedCanBeTargetted(entities[#entities], false)
            SetEntityInvincible(entities[#entities], true)
            SetBlockingOfNonTemporaryEvents(entities[#entities], true)
            FreezeEntityPosition(entities[#entities], true)
            exports['ox_target']:addLocalEntity(entities[#entities], targetoptions)
        end
    end
end

AddEventHandler('onResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end

    for _,v in pairs(RecycleBlips) do
        RemoveBlip(v)
    end

    for _, target in pairs(targets) do
        exports['ox_target']:removeZone(target)
    end

    for _, v in pairs(entities) do
        DeleteEntity(v)
    end
end)

function ReturnVehicle()

    if route ~= nil then
        RemoveBlip(route)
        route = nil
    end

    if not DoesEntityExist(vehicle.entity) then vehicle.entity = NetworkGetEntityFromNetworkId(vehicle.id) end
    DeleteVehicle(vehicle.entity)

    if vehicle.entity ~= nil and DoesEntityExist(vehicle.entity) then
        while DoesEntityExist(vehicle.entity) do
            Wait(1000)
            SetVehicleHasBeenOwnedByPlayer(vehicle.entity, false)
            SetEntityAsMissionEntity(vehicle.entity, false, false)
            DeleteVehicle(vehicle.entity)
        end
    end

    if completed then
        TriggerServerEvent('al-weedscript:server:FinishDelivery')
    else
        weedLeaves += 100
        Notify('You have returned the vehicle but didnt complete the job', 'success')
    end

    vehicle.entity = nil
    vehicle.id = nil
    vehicle.plate = nil
    completed = false
end

function DropOffTruck()
    if lib.progressBar({
        position = 'bottom',
        duration = 5000,
        label = 'Delivering',
        useWhileDead = false,
        canCancel = true,
        disable = {
            move = true,
            combat = true
        }
    })
    then
        if lib.callback.await('al-weedscript:server:getItem', GetVehicleNumberPlateText(vehicle.entity)) then
            completed = true

            if route ~= nil then
                RemoveBlip(route)
                route = nil
            end

            route = createRouteBlip(Config.Targets.DutyLocation.coords)
            Notify('You have delivered weed, return the vehicle.', 'success')
        else
            Notify('Couldn\'t give you the item, return the vehicle.', 'error')
        end
    end
end

function spawnVehicle(model)
    lib.requestModel(model)
    for _, v in pairs(Config.Vehicle.spawns) do
        if not IsPositionOccupied(v.x, v.y, v.z, 1, false, true, false, false, false, 0, false) then
            local ent = CreateVehicle(model, v.x, v.y, v.z, v.w, true, false)
            SetVehicleFuelLevel(ent, 100.0)
            return ent
        end
    end
    return nil
end

function createRouteBlip(coords)
    local blip = AddBlipForCoord(coords.x, coords.y, coords.z)
    SetBlipSprite(blip, 1)
    SetBlipColour(blip, 11)
    SetBlipRoute(blip, true)
    return blip
end

function DeliveryStart()
    if weedLeaves < 100 then
        return Notify('Not enough Weed Leaves in storage', 'error')
    end

    weedLeaves -= 100

    if vehicle.entity then
        return Notify('You already have a vehicle', 'error')
    end

    local DeliveryCoords = Config.Vehicle.dropoff

    lib.requestModel(Config.Vehicle.model)

    vehicle.entity = spawnVehicle(Config.Vehicle.model)

    if not vehicle.entity then
        return Notify('No available parking spots', 'error')
    end

    vehicle.id = NetworkGetNetworkIdFromEntity(vehicle.entity)
    vehicle.plate = ('WEED%s'):format(math.random(1000, 9999))

    SetVehicleNumberPlateText(vehicle.entity, vehicle.plate)

    if not lib.callback.await('al-weedscript:StartDelivery', false, GetVehicleNumberPlateText(vehicle.entity)) then DeleteEntity(vehicle.entity) Notify('Could\'nt give keys', 'error') return end

    TaskWarpPedIntoVehicle(PlayerPedId(), vehicle.entity, -1)

    if route ~= nil then
        RemoveBlip(route)
        route = nil
    end
    route = createRouteBlip(DeliveryCoords)

    exports['ox_target']:addLocalEntity(vehicle.entity, {
            {
                icon = 'fas fa-box-open',
                label = 'Deliver Weed',
                job = 'recycle',
                onSelect = function()
                    DropOffTruck()
                end,
                canInteract = function()
                    return not completed and #(GetEntityCoords(PlayerPedId()) - vec3(DeliveryCoords.x, DeliveryCoords.y, DeliveryCoords.z)) < 5
                end,
                distance = 2.5
            }
    })

    Notify('Head to the location marked on the gps', 'success')
end

function TriggerTarget(Func)
    local FuncTable = {
        ['DropLocation'] = DropPackage,
        ['DutyLocation'] = ToggleDuty,
        ['OutsideDelivery'] = DeliveryStart,
        ['OpenShop'] = OpenUI,
        ['OpenBossMenu'] = OpenBossMenu
    }

    if FuncTable[Func] ~= nil then
        FuncTable[Func]()
    end
end

function OpenBossMenu()
    if lib.callback.await('al-weedscript:CanManage', false) then
        managementData = {
            employees = lib.callback.await('al-weedscript:GetAllEmployees'),
            money = lib.callback.await('al-weedscript:GetSocietyMoney'),
            used = lib.callback.await('al-weedscript:GetBoxes'),
            max = 1000,
            jobGrades = lib.callback.await('al-weedscript:GetJobGrades')
        }
        SendNUIMessage({openManagement = true, managementData = managementData})
        SetNuiFocus(true, true)
    end
end

function GetRandomPackage()
    local packageCoords = Config.Pickup.locations[math.random(1, #Config.Pickup.locations)]
    Notify('Pickup the Leaves', 'success')
    DrawPackageLocationMarker(packageCoords)

    targets['recycle_package'] = exports['ox_target']:addBoxZone({
        name = 'recycle_package',
        size = vec3(2.5, 2.5, 2.5),
        coords = vector3(packageCoords.x, packageCoords.y, packageCoords.z),
        debug = false,
        options = {
            {
                icon = 'fas fa-box-open',
                label = 'Pickup Leaves',
                groups = {['weed'] = 0},
                onSelect = function()
                    PickupPackage()
                end
            }
        },
        distance = 1.5
    })
end

function PickupPackage()
    if carryPackage then
        return Notify("You are already carrying leaces", 'error')
    end

    if lib.progressBar({
        position = 'bottom',
        duration = 5000,
        label = 'Collecting Leaves',
        useWhileDead = false,
        canCancel = true,
        disable = {
            move = true,
            combat = true
        },
        anim = {
            dict = 'amb@world_human_gardener_plant@male@idle_a',
            clip = 'idle_a',
            flag = 0
        }
    })
    
    then
        ClearPedTasks(PlayerPedId())
        exports['ox_target']:removeZone('recycle_package')
        isThreadRunning = false
        Wait(500)
        local pos = GetEntityCoords(PlayerPedId(), true)
        lib.requestAnimDict('anim@heists@box_carry@')
        TaskPlayAnim(PlayerPedId(), 'anim@heists@box_carry@', 'idle', 5.0, -1, -1, 50, 0, false, false, false)
        lib.requestModel(Config.Pickup.model)
        carryPackage = CreateObject(Config.Pickup.model, pos.x, pos.y, pos.z, true, true, true)
        AttachEntityToEntity(carryPackage, PlayerPedId(), GetPedBoneIndex(PlayerPedId(), 57005), 0.05, 0.1, -0.3, 300.0, 250.0, 20.0, true, true, false, true, 1, true)
        Notify('Drop the Leaves to the lady.', 'success')
        DrawPackageLocationMarker(Config.Targets.DropLocation.coords)
    end
end


function DrawPackageLocationMarker(coords)
    if isThreadRunning then return end
    isThreadRunning = true
    CreateThread(function()
        while isThreadRunning do
            DrawMarker(
                2, coords.x, coords.y, coords.z + 2.5,
                0, 0, 0, 180.0, 0, 0,
                0.5, 0.5, 0.5,
                255, 255, 0, 100,
                false, false, 2, true
            )
            Wait(1)
        end
    end)
end

function DropPackage()
    if not carryPackage then
        return
    end

    if lib.progressBar({
        position = 'bottom',
        duration = 5000,
        label = 'Delivering',
        useWhileDead = false,
        canCancel = true,
        disable = {
            move = true,
            combat = true
        }
    })
    then
        ClearPedTasks(PlayerPedId())
        DetachEntity(carryPackage, true, true)
        DeleteObject(carryPackage)
        carryPackage = nil        
        ClearPedTasksImmediately(PlayerPedId())
        weedLeaves = weedLeaves + math.random(5,10)
        Notify('You have delivered the Leaves, go get another one.', 'success')
        GetRandomPackage()
        isThreadRunning = false
    end
end


RegisterNetEvent('esx:playerLoaded', function()
    StartScript()
end)

AddEventHandler('onResourceStart', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    StartScript()
end)


function ToggleDuty()
    onDuty = not onDuty
    if onDuty then
        Notify("You have clocked in", 'success')
        GetRandomPackage()
    else
        Notify("You have clocked out", 'error')
        exports['ox_target']:removeZone('recycle_package')
        
        if carryPackage then
            DropPackage()
        end

        if vehicle.entity ~= nil then
            ReturnVehicle()
        end

        if isThreadRunning then
            isThreadRunning = false
        end
    end
end


function OpenUI()
    itemsToSend = Config.Items

    countToSend = lib.callback.await('al-weedscript:GetBoxes')

    SendNUIMessage({open = true, inventory = Config.ImagesPath, items = itemsToSend, count = countToSend})
    SetNuiFocus(true, true)
end

RegisterNUICallback('CloseLaptop', function()
    SetNuiFocus(false, false)
end)

RegisterNUICallback('OpenInventory', function()
    if lib.callback.await('al-weedscript:CanManage', false) then
        if not exports.ox_inventory:openInventory('stash', { id = 'weed_owner_stash', label = 'Weed Storage', nil, {['weed'] = 3}}) then
            lib.callback.await('al-weedscript:GetStash', false, k)
            exports.ox_inventory:openInventory('stash', { id = 'weed_owner_stash', label = 'Weed Storage', nil, {['weed'] = 3}})
        end
    end
end)


RegisterNUICallback('BuyItem', function(data)
    if type(data) ~= 'table' then return end
    lib.callback.await('al-weedscript:BuyItem', false, data)
end)

RegisterNUICallback('MoneyTransaction', function(data)
    if type(data) ~= 'table' then return end
    lib.callback.await('al-weedscript:MoneyTransaction', false, data)
end)

RegisterNetEvent('al-weedscript:UseJoint', function()
    local PlayerPed = PlayerPedId()
    
    TaskStartScenarioInPlace(PlayerPed, 'WORLD_HUMAN_DRUG_DEALER', 0, false)
    if lib.progressBar({
        position = 'bottom',
        duration = 2000,
        label = 'Smoking Joint',
        useWhileDead = false,
        canCancel = true,
        disable = {
            combat = true
        },
    }) then
        local maxHealth = GetEntityMaxHealth(PlayerPed)
        local newHealth = math.min(maxHealth,  math.floor(GetEntityHealth(PlayerPed) + maxHealth/20))
        
        if newHealth > maxHealth then newHealth = maxHealth end

        SetEntityHealth(PlayerPed, newHealth)
        TriggerEvent('esx_status:remove', 'hunger', 20000)
        TriggerEvent('esx_status:remove', 'thirst', 20000)

        StartScreenEffect('DrugsTrevorClownsFight', 3.0, 0)
        SetPedIsDrunk(PlayerPed, true)
        ShakeGameplayCam('DRUNK_SHAKE', 0.5)
        ClearPedTasks(PlayerPed)
        Wait(30000)
        
        SetPedIsDrunk(PlayerPed, false)
        ShakeGameplayCam("DRUNK_SHAKE", 0.0)
        StopScreenEffect('DrugsTrevorClownsFight')
    else
        ClearPedTasks(PlayerPed)
        Notify('Cancelled', 'error')
    end
end)

RegisterNetEvent('al-weedscript:UseEdible', function()
    local PlayerPed = PlayerPedId()
    RequestAnimDict('mp_player_inteat@burger')
    while not HasAnimDictLoaded('mp_player_inteat@burger') do Wait(0) end

    TaskPlayAnim(PlayerPed, 'mp_player_inteat@burger', 'mp_player_int_eat_burger_fp', 8.0, -8.0, -1, 49, 0, false, false, false)
    TaskStartScenarioInPlace(PlayerPed, 'WORLD_HUMAN_STAND_IMPATIENT', 0, false)

    if lib.progressBar({
        position = 'bottom',
        duration = 2000,
        label = 'Eating Edible',
        useWhileDead = false,
        canCancel = true,
        disable = {
            combat = true
        },
    }) then
        local maxHealth = GetEntityMaxHealth(PlayerPed)
        local newHealth = math.min(maxHealth, GetEntityHealth(PlayerPed) + 20)
        SetEntityHealth(PlayerPed, newHealth)
        TriggerEvent('esx_status:add', 'hunger', 20000)
        TriggerEvent('esx_status:remove', 'thirst', 20000)

        StartScreenEffect('DrugsTrevorClownsFight', 3.0, 0)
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

RegisterNUICallback('EmployeeTransaction', function(data)
    if type(data) ~= 'table' then return end
    lib.callback.await('al-weedscript:EmployeeTransaction', false, data)
end)
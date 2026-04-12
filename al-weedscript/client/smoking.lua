-- ================================================
-- al-weedscript — client/smoking.lua
-- Full interactive smoking system
-- ================================================

-- ================================================
-- STATE
-- ================================================
local smokingActive   = false   -- is the player currently in smoking mode?
local jointInHand     = false   -- is a joint/blunt attached to the ped?
local jointProp       = nil     -- the prop entity
local hitsRemaining   = 0       -- hits left on the current joint
local lastHitTime     = 0       -- GetGameTimer() of last hit
local highExpiry      = 0       -- GetGameTimer() when the high wears off
local buffExpiry      = 0       -- GetGameTimer() when the speed buff wears off
local speedBoosted    = false
local itemBeingSmoked = nil     -- item name so server can remove it when done

-- Joint prop model — a simple cigarette/blunt prop
local JOINT_MODEL    = 'prop_cs_cig_01'  -- slim cigarette, looks like a joint
local JOINT_BONE     = 28422              -- right hand bone index
local JOINT_OFFSET   = vector3(0.03, 0.03, 0.0)
local JOINT_ROT      = vector3(0.0, 0.0, 100.0)

-- ================================================
-- HELPERS
-- ================================================
local function GetTimeSec()
    return GetGameTimer() / 1000.0
end

local function Notify(text, ntype)
    lib.notify({
        title       = 'Weed Store!',
        description = text,
        type        = ntype or 'inform',
        position    = 'top',
        duration    = 4000,
    })
end

-- Draw the on-screen keybind hint while smoking
local function DrawSmokingHUD(hits)
    -- Simple text hints at top-left
    SetTextFont(4)
    SetTextScale(0.0, 0.35)
    SetTextColour(255, 255, 255, 220)
    SetTextOutline()
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(
        ('[LMB] Hit   [X] Hide   [G] Pass   Hits: %d'):format(hits)
    )
    EndTextCommandDisplayText(0.01, 0.92)
end

-- Attach the joint prop to the player's hand
local function AttachJoint(ped)
    if jointProp and DoesEntityExist(jointProp) then return end
    lib.requestModel(JOINT_MODEL)
    local pos = GetEntityCoords(ped)
    jointProp = CreateObject(GetHashKey(JOINT_MODEL), pos.x, pos.y, pos.z, true, true, false)
    AttachEntityToEntity(
        jointProp, ped,
        GetPedBoneIndex(ped, JOINT_BONE),
        JOINT_OFFSET.x, JOINT_OFFSET.y, JOINT_OFFSET.z,
        JOINT_ROT.x,    JOINT_ROT.y,    JOINT_ROT.z,
        true, true, false, true, 1, true
    )
    jointInHand = true
end

-- Remove the joint prop from the hand
local function DetachJoint()
    if jointProp and DoesEntityExist(jointProp) then
        DetachEntity(jointProp, false, false)
        DeleteObject(jointProp)
        jointProp = nil
    end
    jointInHand = false
end

-- Play a smoke particle at the hand bone
local function PlaySmokeParticle(ped)
    local cfg = Config.SmokeParticle
    RequestNamedPtfxAsset(cfg.dict)
    while not HasNamedPtfxAssetLoaded(cfg.dict) do Wait(0) end
    UseParticleFxAssetNextCall(cfg.dict)
    StartParticleFxLoopedOnEntityBone(
        cfg.name, ped, cfg.offset.x, cfg.offset.y, cfg.offset.z,
        cfg.rot.x, cfg.rot.y, cfg.rot.z,
        cfg.bone, cfg.scale, false, false, false
    )
    -- Let it run briefly then stop
    Wait(1200)
    StopParticleFxLooped(0, false)
end

-- Apply per-hit buffs
local function ApplyBuffs(ped)
    if not Config.EnableBuffs then return end

    -- Shield boost (capped at 100)
    local currentArmour = GetPedArmour(ped)
    SetPedArmour(ped, math.min(100, currentArmour + Config.ShieldPerHit))

    -- Stamina restore
    RestorePlayerStamina(PlayerId(), Config.StaminaRestore / 100.0)

    -- Speed multiplier — set expiry and let the thread handle it
    buffExpiry  = GetGameTimer() + (Config.BuffDuration * 1000)
    speedBoosted = true
end

-- Apply the visual high effect
local function ApplyHighEffect()
    highExpiry = GetGameTimer() + (Config.HighDuration * 1000)
    StartScreenEffect(Config.HighEffect, 0, true)
    SetPedIsDrunk(PlayerPedId(), true)
    ShakeGameplayCam('DRUNK_SHAKE', Config.CamShakeAmount)
end

-- Stop the high if it's worn off
local function TickHighEffect()
    if GetGameTimer() > highExpiry and highExpiry > 0 then
        StopScreenEffect(Config.HighEffect)
        SetPedIsDrunk(PlayerPedId(), false)
        ShakeGameplayCam('DRUNK_SHAKE', 0.0)
        highExpiry = 0
    end
end

-- Stop the speed buff
local function TickSpeedBuff(ped)
    if speedBoosted and GetGameTimer() > buffExpiry then
        SetPlayerRunSpeedMultThisFrame(PlayerId(), 1.0)
        speedBoosted = false
    elseif speedBoosted then
        SetPlayerRunSpeedMultThisFrame(PlayerId(), Config.SpeedMultiplier)
    end
end

-- ================================================
-- TAKE A HIT
-- ================================================
local function TakeHit(ped)
    if hitsRemaining <= 0 then return end
    if GetTimeSec() - lastHitTime < Config.UseCooldown then
        local remaining = Config.UseCooldown - (GetTimeSec() - lastHitTime)
        Notify(('Wait %.1fs before next hit'):format(remaining), 'error')
        return
    end

    lastHitTime = GetTimeSec()
    hitsRemaining = hitsRemaining - 1

    -- Hit animation
    lib.requestAnimDict('amb@world_human_drug_dealer@male@base')
    TaskPlayAnim(ped, 'amb@world_human_drug_dealer@male@base', 'base', 4.0, -4.0, 1500, 49, 0, false, false, false)

    -- Smoke particle in a thread so it doesn't block
    CreateThread(function() PlaySmokeParticle(ped) end)

    -- Apply buffs
    ApplyBuffs(ped)

    -- Apply / refresh the high
    ApplyHighEffect()

    -- Status feedback
    TriggerEvent('esx_status:remove', 'hunger',  5000)
    TriggerEvent('esx_status:remove', 'thirst',  5000)

    if hitsRemaining <= 0 then
        Notify('Joint finished! Tossing it.', 'inform')
        -- Let server know the item was fully used
        TriggerServerEvent('al-weedscript:FinishedJoint', itemBeingSmoked)
        Wait(800)
        StopSmoking()
    else
        Notify(('Hit taken — %d hits remaining'):format(hitsRemaining), 'success')
    end
end

-- ================================================
-- PASS TO NEARBY PLAYER
-- ================================================
local function PassJoint()
    if not smokingActive or not jointInHand then return end

    local myPed  = PlayerPedId()
    local myPos  = GetEntityCoords(myPed)
    local closest, closestDist = -1, 5.0

    for _, playerId in ipairs(GetActivePlayers()) do
        if playerId ~= PlayerId() then
            local ped  = GetPlayerPed(playerId)
            local dist = #(myPos - GetEntityCoords(ped))
            if dist < closestDist then
                closestDist = dist
                closest     = playerId
            end
        end
    end

    if closest == -1 then
        Notify('No player nearby to pass to', 'error')
        return
    end

    -- Tell server to trigger UseJoint on the nearby player
    TriggerServerEvent('al-weedscript:PassJoint', GetPlayerServerId(closest), hitsRemaining, itemBeingSmoked)
    Notify('Joint passed!', 'success')
    -- Donor stops smoking — recipient gets a new smoking session
    hitsRemaining = 0
    StopSmoking()
end

-- ================================================
-- STOP SMOKING
-- ================================================
function StopSmoking()
    if not smokingActive then return end
    smokingActive   = false
    itemBeingSmoked = nil
    DetachJoint()
    ClearPedTasks(PlayerPedId())
end

-- ================================================
-- START SMOKING  (called by server event)
-- ================================================
RegisterNetEvent('al-weedscript:StartSmoking', function(itemName, hits)
    if smokingActive then
        Notify('You are already smoking', 'error')
        return
    end

    smokingActive   = true
    itemBeingSmoked = itemName
    hitsRemaining   = hits or math.random(Config.HitsMin, Config.HitsMax)
    lastHitTime     = 0

    local ped = PlayerPedId()
    AttachJoint(ped)

    -- Idle cigarette animation loop
    lib.requestAnimDict('amb@world_human_drug_dealer@male@idle_a')
    TaskPlayAnim(ped, 'amb@world_human_drug_dealer@male@idle_a', 'idle_a',
        3.0, -1.0, -1, 49, 0, false, false, false)

    Notify(('Joint lit! %d hits. [LMB] Hit  [X] Hide  [G] Pass'):format(hitsRemaining), 'success')

    -- Main smoking loop
    CreateThread(function()
        while smokingActive do
            Wait(0)
            local p = PlayerPedId()

            DrawSmokingHUD(hitsRemaining)
            TickHighEffect()
            TickSpeedBuff(p)

            -- LMB = Take a hit
            if IsControlJustPressed(0, Config.KeyHit) then
                TakeHit(p)
            end

            -- X = Hide joint (put away without using it up)
            if IsControlJustPressed(0, Config.KeyHide) then
                StopSmoking()
                Notify('Joint put away', 'inform')
            end

            -- G = Pass to nearby player
            if IsControlJustPressed(0, Config.KeyPass) then
                PassJoint()
            end
        end
    end)
end)

-- ================================================
-- RECEIVE PASSED JOINT  (server sends hits remaining)
-- ================================================
RegisterNetEvent('al-weedscript:ReceiveJoint', function(itemName, hits)
    TriggerEvent('al-weedscript:StartSmoking', itemName, hits)
    -- Note: server already removed the item from original smoker's inventory;
    -- the recipient holds it in-world only (no inventory item consumed again)
end)

-- ================================================
-- EFFECT TICK  (runs always — keeps high/buff alive between hits)
-- ================================================
CreateThread(function()
    while true do
        Wait(0)
        TickHighEffect()
        TickSpeedBuff(PlayerPedId())
    end
end)

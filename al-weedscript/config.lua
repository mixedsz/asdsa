Config = {} or Config

Config.Job = 'weed'

-- ================================================
-- TARGETS / PEDS
-- ================================================
Config.Targets = {
    DutyLocation = {
        coords = vector4(2201.60, 5600.06, 52.84, 265),
        label  = 'Clock In/Out',
        model  = 'a_f_y_business_01'
    },
    OpenBossMenu = {
        coords = vector4(-661.80, -693.18, 34.80, 291),
        label  = 'Open Boss Menu',
    },
    DropLocation    = { coords = vector4(2192.44, 5604.70, 52.66, 312), label = 'Drop Package', model = 'a_f_y_business_01' },
    OutsideDelivery = { coords = vector4(2201.57, 5611.34, 52.55, 336), label = 'Do a Delivery', model = 'a_m_m_farmer_01' },
    OpenShop        = { coords = vector4(-661.45, -687.03, 31.77, 29),  label = 'Open Shop' },
}

-- ================================================
-- DELIVERY VEHICLE
-- ================================================
Config.Vehicle = {
    spawns = {
        vector4(2198.48, 5614.03, 53.70, 324),
        vector4(2207.88, 5623.88, 54.83, 328),
        vector4(2213.85, 5633.98, 56.08, 302),
    },
    model   = 'burrito3',
    dropoff = vector3(-663.89, -702.44, 25.76),
}

-- ================================================
-- LEAF PICKUP
-- Pickup zones are placed ON the weed props that already exist at these coords.
-- The model 'prop_weed_01' sits at these locations — the zone covers the whole cluster.
-- ================================================
Config.Pickup = {
    model = 'prop_cs_cardbox_01',   -- carried box prop
    -- Centre of the weed plant clusters — one large zone covers each cluster
    locations = {
        vector4(2216.25, 5577.53, 52.84, 247),
        vector4(2215.84, 5577.57, 53.84, 270),
    },
    -- Radius of each pickup zone (covers all plants in the cluster)
    zoneRadius = 3.0,
}

-- ================================================
-- SHOP IMAGES
-- ================================================
Config.ImagesPath = 'ox_inventory/web/images'

-- ================================================
-- SHOP ITEMS
-- ================================================
Config.Items = {
    [0]  = { label = 'Weed',          name = 'bagged_weed',     price = 400, image = 'bagged_weed',     category = 'Weed'  },
    [1]  = { label = '2Cs Pack',      name = '2csbagged_weed',  price = 500, image = '2csbagged_weed',  category = 'Weed'  },
    [2]  = { label = 'Clover Pack',   name = 'clobagged_weed',  price = 500, image = 'clobagged_weed',  category = 'Weed'  },
    [3]  = { label = 'Braxtons Pack', name = 'bxbagged_weed',   price = 500, image = 'bxbagged_weed',   category = 'Weed'  },
    [4]  = { label = 'HOB Pack',      name = 'hobbagged_weed',  price = 500, image = 'hobbagged_weed',  category = 'Weed'  },
    [5]  = { label = '6 Mob Pack',    name = '6mobbagged_weed', price = 500, image = '6mobbagged_weed', category = 'Weed'  },
    [6]  = { label = '11 Hatz Pack',  name = '11sbagged_weed',  price = 500, image = '11sbagged_weed',  category = 'Weed'  },
    [7]  = { label = 'Brownie Edible',name = 'weed_edible',     price = 400, image = 'weed_edible',     category = 'Other' },
    [8]  = { label = 'Gummy Edible',  name = 'gummy_edible',    price = 400, image = 'gummy_edible',    category = 'Other' },
    [9]  = { label = 'Rolling Paper', name = 'rollingpaper',    price = 30,  image = 'rollingpaper',    category = 'Other' },
    [10] = { label = 'Lighter',       name = 'lighter',         price = 30,  image = 'lighter',         category = 'Other' },
}

-- ================================================
-- SMOKING SYSTEM
-- ================================================

-- Which weed item names trigger the SMOKING system (require rolling first)
-- Anything in this list CANNOT be smoked directly — must be rolled into a joint first
Config.RawWeedItems = {
    'bagged_weed', '2csbagged_weed', 'clobagged_weed',
    'bxbagged_weed', 'hobbagged_weed', '6mobbagged_weed', '11sbagged_weed',
}

-- Rollable joints (have hits, use the smoking system)
Config.SmokableItems = {
    'joint',
}

-- Key bindings (GTA V input IDs)
Config.KeyHit    = 24   -- Left Mouse Button  (ATTACK / PRIMARY)
Config.KeyHide   = 73   -- X                  (MELEE ATTACK LIGHT)
Config.KeyPass   = 47   -- G                  (DETONATE)

-- How long between hits in seconds
Config.UseCooldown = 2.0

-- How many hits a joint has
Config.HitsMin = 10
Config.HitsMax = 15

-- Buffs applied per hit
Config.EnableBuffs     = true
Config.BuffDuration    = 10     -- seconds
Config.StaminaRestore  = 100    -- 0-100
Config.SpeedMultiplier = 1.15   -- 15% speed boost
Config.ShieldPerHit    = 5      -- armour points per hit (max 100)

-- Screen effect when high
Config.HighEffect      = 'DrugsTrevorClownsFight'
Config.HighDuration    = 30     -- seconds the drunk/high effect lasts after last hit
Config.CamShakeAmount  = 0.4    -- how intense the camera shake is (0.0 - 1.0)

-- Particle effect for smoke
Config.SmokeParticle = {
    dict   = 'core',
    name   = 'exp_pot_wolfsbane',   -- uses core smoke, visible and realistic
    bone   = 28422,                 -- right hand bone
    offset = vector3(0.05, 0.05, 0.0),
    rot    = vector3(0.0, 0.0, 0.0),
    scale  = 0.3,
}
-- ================================================
-- al-weedscript — Blips
-- Creates map blips for all locations in Config.Targets
-- ================================================

RecycleBlips = {}

local blipDefs = {
    DutyLocation    = { sprite = 408, colour = 2,  scale = 0.8, label = 'Weed Shop'       },
    DropLocation    = { sprite = 408, colour = 2,  scale = 0.7, label = 'Drop Leaves'      },
    OutsideDelivery = { sprite = 1,   colour = 5,  scale = 0.8, label = 'Weed Delivery'    },
    OpenShop        = { sprite = 52,  colour = 69, scale = 0.9, label = 'Weed Store'        },
    OpenBossMenu    = { sprite = 140, colour = 1,  scale = 0.7, label = 'Weed Management'  },
}

CreateThread(function()
    for k, v in pairs(Config.Targets) do
        local def = blipDefs[k]
        if def then
            local blip = AddBlipForCoord(v.coords.x, v.coords.y, v.coords.z)
            SetBlipSprite(blip,  def.sprite)
            SetBlipColour(blip,  def.colour)
            SetBlipScale(blip,   def.scale)
            SetBlipAsShortRange(blip, true)
            BeginTextCommandSetBlipName('STRING')
            AddTextComponentString(def.label)
            EndTextCommandSetBlipName(blip)
            RecycleBlips[#RecycleBlips + 1] = blip
        end
    end
end)
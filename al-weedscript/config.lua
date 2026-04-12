Config = {} or Config

Config.Job = 'weed'

Config.Targets = {
	DutyLocation = {
		coords = vector4(2201.60, 5600.06, 52.84, 265), 
		label = 'Clock In/Out',
		model = 'a_f_y_business_01'
	},
	OpenBossMenu = {
		coords = vector4(-661.80, -693.18, 34.80, 291), 
		label = 'Open Boss Menu',
	},
	DropLocation    = {coords = vector4(2192.44, 5604.70, 52.66, 312), label = 'Drop Package', model = 'a_f_y_business_01'},
	OutsideDelivery = {coords = vector4(2201.57, 5611.34, 52.55, 336), label = 'Do a Delivery', model = 'a_m_m_farmer_01'},
	OpenShop 	= {coords = vector4(-661.45, -687.03, 31.77, 29), label = 'Open Shop'},
}

Config.Vehicle = {
	spawns = {
		vector4(2198.48, 5614.03, 53.70, 324),
		vector4(2207.88, 5623.88, 54.83, 328),
		vector4(2213.85, 5633.98, 56.08, 302),
	},
	model = 'burrito3',
	dropoff = vector3(-663.89, -702.44, 25.76),
}


Config.Pickup = {
	model = 'prop_cs_cardbox_01',
	locations = {
		vector4(2215.40, 5575.45, 53.69, 247),
		vector4(2215.84, 5577.57, 53.84, 270),
	},
}

Config.ImagesPath = "ox_inventory/web/images"

Config.Items = {
    [0] = {
        label = "Weed",
        name = "bagged_weed",
        price = 400,
        image = "bagged_weed",
		category = "Weed",
    },
	[1] = {
        label = "2Cs Pack",
        name = "2csbagged_weed",
        price = 500,
        image = "2csbagged_weed",
		category = "Weed",
    },
	[2] = {
        label = "Clover Pack",
        name = "clobagged_weed",
        price = 500,
        image = "clobagged_weed",
		category = "Weed",
    },
	[3] = {
        label = "Braxtons Pack",
        name = "bxbagged_weed",
        price = 500,
        image = "bxbagged_weed",
		category = "Weed",
    },
	[4] = {
        label = "HOB Pack",
        name = "hobbagged_weed",
        price = 500,
        image = "hobbagged_weed",
		category = "Weed",
    },
    [5] = {
        label = "6 Mob Pack",
        name = "6mobbagged_weed",
        price = 500,
        image = "6mobbagged_weed",
		category = "Weed",
    },
    [6] = {
        label = "11 Hatz Pack",
        name = "11sbagged_weed",
        price = 500,
        image = "11sbagged_weed",
		category = "Weed",
    },
    [7] = {
        label = "Brownie Edible",
        name = "weed_edible",
        price = 400,
        image = "weed_edible",
		category = "Other",
    },
	[8]= {
        label = "Gummy Edible",
        name = "gummy_edible",
        price = 400,
        image = "gummy_edible",
		category = "Other",
    },
    [9] = {
        label = "Rolling Paper",
        name = "rollingpaper",
        price = 30,
        image = "rollingpaper",
		category = "Other",
    },
	[10]= {
        label = "Lighter",
        name = "lighter",
        price = 30,
        image = "lighter",
		category = "Other",
    },
}

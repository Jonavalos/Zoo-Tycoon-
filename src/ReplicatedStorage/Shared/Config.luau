-- Every game number lives here.
return {
	MaxUnits = 6,
	StartCoins = 100,      -- covers the first two eggs
	EggPrice = 40,
	UnitPrice = 60,
	PriceGrowth = 1.5,     -- price multiplier per unit owned beyond the first
	DropInterval = 4,      -- seconds between drops, per unit
	MaxDropsPerPlot = 40,
	CarryLimit = 50,
	PickupRadius = 5,
	SellRadius = 9,
	ShopUnitValue = 1,     -- coins per drop for a shop unit
	EggOutcomes = {        -- chances add up to 100
		{ value = 1, chance = 60 },
		{ value = 2, chance = 30 },
		{ value = 3, chance = 10 },
	},
	AutosaveSeconds = 60,
	DataStoreName = "SanctuaryCreator_v1",
}

-- Every game number lives here.
return {
	MaxUnits = 6,
	StartCoins = 100,      -- covers the first two eggs
	EggPrice = 40,
	UnitPrice = 25,        -- always a Common, so it costs less than an egg
	PriceGrowth = 1.5,     -- price multiplier per unit owned beyond the first
	DropInterval = 4,      -- seconds between drops, per unit
	MaxDropsPerPlot = 40,
	CarryLimit = 50,
	PickupRadius = 5,
	SellRadius = 9,
	ShopTier = 1,          -- rarity of a shop unit
	-- Saved units are positions in this list: add new rarities at the end only.
	-- chance: egg odds in %, add up to 100 | value: coins per berry
	Rarities = {
		{ name = "Common", chance = 55, value = 1, color = Color3.fromRGB(60, 200, 185) },
		{ name = "Uncommon", chance = 27, value = 4, color = Color3.fromRGB(110, 210, 80) },
		{ name = "Rare", chance = 12, value = 15, color = Color3.fromRGB(70, 150, 235) },
		{ name = "Epic", chance = 4.5, value = 55, color = Color3.fromRGB(175, 95, 235) },
		{ name = "Legendary", chance = 1.2, value = 200, color = Color3.fromRGB(255, 190, 50) },
		{ name = "Ultra Special", chance = 0.3, value = 750, color = Color3.fromRGB(255, 90, 160) },
	},
	MergeCount = 3,        -- identical units needed for one of the next rarity
	CombineCost = 5000,    -- first Combine: resets coins and units
	CombineGrowth = 3,     -- cost multiplier per Combine already done
	CombineBonus = 0.5,    -- permanent sale bonus per Combine
	AutosaveSeconds = 60,
	DataStoreName = "SanctuaryCreator_v1",
}

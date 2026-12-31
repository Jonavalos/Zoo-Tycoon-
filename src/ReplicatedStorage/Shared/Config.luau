-- Every game number lives here.
return {
	-- One island per player, in order of arrival: degrees around the hub.
	-- The server size must not be larger than this list.
	IslandAngles = { 0, 180, 60, 240, 120, 300 },
	HubRadius = 54,
	MaxPerHabitat = 6,     -- same as the slots in each habitat
	StartCoins = 100,
	StarterAnimal = "Aggy",
	EggPrice = 700,
	MaxDropsPerPlot = 120,
	CarryLimit = 100,
	PickupRadius = 5,
	SellRadius = 9,
	-- Old saves point to positions in this list: add new rarities at the end only.
	-- chance: egg odds in %, add up to 100 | value: coins per berry | seconds: time between berries
	-- price: shop price | stock: % chance to be in the shop | most: largest stock per player
	Rarities = {
		{ name = "Common", chance = 60, value = 1, seconds = 6, price = 30, stock = 60, most = 4, color = Color3.fromRGB(60, 200, 185) },
		{ name = "Uncommon", chance = 27, value = 4, seconds = 5, price = 150, stock = 35, most = 3, color = Color3.fromRGB(110, 210, 80) },
		{ name = "Rare", chance = 9.7, value = 15, seconds = 4, price = 800, stock = 18, most = 2, color = Color3.fromRGB(70, 150, 235) },
		{ name = "Epic", chance = 2.8, value = 55, seconds = 3, price = 6000, stock = 7, most = 1, color = Color3.fromRGB(175, 95, 235) },
		{ name = "Legendary", chance = 0.45, value = 200, seconds = 2.5, price = 45000, stock = 3, most = 1, color = Color3.fromRGB(255, 190, 50) },
		{ name = "Ultra Special", chance = 0.05, value = 750, seconds = 2, price = 300000, stock = 0.7, most = 1, color = Color3.fromRGB(255, 90, 160) },
	},
	-- name: also the name of its model in ReplicatedStorage.Animals, and what saves store, so do not rename.
	-- dropTime and value multiply the seconds and value of its rarity.
	Animals = {
		{ name = "Aggy", rarity = 1, habitat = "Swamp", dropTime = 1, value = 1 },
		{ name = "Toucan", rarity = 1, habitat = "Jungle", dropTime = 1, value = 1 },
		{ name = "Meerkat", rarity = 1, habitat = "Desert", dropTime = 0.9, value = 1 },
		{ name = "Flamingo", rarity = 1, habitat = "Beach", dropTime = 1.8, value = 2 },
		{ name = "Penguin", rarity = 1, habitat = "Snow", dropTime = 1, value = 1 },
		{ name = "Capybara", rarity = 2, habitat = "Swamp", dropTime = 1.15, value = 1.25 },
		{ name = "Fennec Fox", rarity = 2, habitat = "Desert", dropTime = 0.95, value = 1 },
		{ name = "Sea Turtle", rarity = 2, habitat = "Beach", dropTime = 1.15, value = 1.25 },
		{ name = "Arctic Fox", rarity = 2, habitat = "Snow", dropTime = 0.95, value = 1 },
		{ name = "Marine Iguana", rarity = 2, habitat = "Volcano", dropTime = 1, value = 1 },
		{ name = "Axolotl", rarity = 3, habitat = "Swamp", dropTime = 0.9, value = 0.9 },
		{ name = "Red Panda", rarity = 3, habitat = "Jungle", dropTime = 0.95, value = 1 },
		{ name = "Giraffe", rarity = 3, habitat = "Desert", dropTime = 1.1, value = 1.15 },
		{ name = "Polar Bear", rarity = 3, habitat = "Snow", dropTime = 1.1, value = 1.15 },
		{ name = "Shoebill", rarity = 4, habitat = "Swamp", dropTime = 1, value = 1 },
		{ name = "Okapi", rarity = 4, habitat = "Jungle", dropTime = 0.95, value = 0.95 },
		{ name = "Manatee", rarity = 4, habitat = "Beach", dropTime = 1.1, value = 1.15 },
		{ name = "Komodo Dragon", rarity = 4, habitat = "Volcano", dropTime = 1.05, value = 1.1 },
		{ name = "White Lion", rarity = 5, habitat = "Desert", dropTime = 1.05, value = 1.1 },
		{ name = "Snow Leopard", rarity = 5, habitat = "Snow", dropTime = 0.95, value = 1 },
		{ name = "Giant Panda", rarity = 6, habitat = "Jungle", dropTime = 1, value = 1 },
		{ name = "Black Panther", rarity = 6, habitat = "Volcano", dropTime = 0.9, value = 0.9 },
		{ name = "Narwhal", rarity = 6, habitat = "Beach", dropTime = 1.1, value = 1.1 },
	},
	ShopSeconds = 600,     -- the stock changes at the same time on every server
	ShopRange = 25,        -- how far from the shop a player can still buy
	SaveSlots = 3,         -- islands each player can keep
	AutosaveSeconds = 60,
	DataStoreName = "SanctuaryCreator_v1",
}

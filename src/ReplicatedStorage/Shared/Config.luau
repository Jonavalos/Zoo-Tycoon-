-- Every game number lives here.
return {
	-- One island per player, in order of arrival: degrees around the hub.
	-- The server size must not be larger than this list.
	IslandAngles = { 0, 180, 60, 240, 120, 300 },
	HubRadius = 54,
	MaxPerHabitat = 9,     -- before making the habitat bigger
	-- Coins to make a habitat bigger, once per price, at its sign. Each time adds the three things below.
	-- The islands next to each other leave room for 15 studs in total.
	Expansions = { 10000, 75000, 500000 },
	ExpandAnimals = 2,     -- room in that habitat
	ExpandBerries = 5,     -- in the basket and on the ground
	ExpandDepth = 5,       -- studs towards the sea
	InventorySize = 50,    -- animals kept out of the habitats
	AnimalRefund = 0.5,    -- part of the shop price paid when selling an animal
	StartCoins = 100,
	StarterAnimal = "Alligator",
	-- Guide for new players, in order. key: what the server marks as done | text: what the player reads
	Guide = {
		{ key = "Collect", text = "Collect berries on your island" },
		{ key = "Sell", text = "Sell the berries in the yellow ring" },
		{ key = "Buy", text = "Buy an animal in the Explorer Shop" },
		{ key = "Tickets", text = "Collect more while visitors pay tickets" },
		{ key = "Decorate", text = "Buy a decoration at a habitat sign" },
	},
	GuideBerries = 5,      -- berries to collect in the first step
	GuideReward = 150,     -- coins for finishing it
	EggPrice = 700,
	MaxDropsPerPlot = 120,
	CarryLimit = 100,
	PickupRadius = 5,
	SellRadius = 9,
	-- Old saves point to positions in this list: add new rarities at the end only.
	-- chance: egg odds in %, add up to 100 | value: coins per berry | seconds: time between berries
	-- points: what it adds to the zoo level | tickets: what a visitor pays to see it
	-- price: shop price | stock: % chance to be in the shop | most: largest stock per player
	Rarities = {
		{ name = "Common", chance = 60, value = 1, seconds = 6, price = 30, stock = 60, most = 4, points = 1, tickets = 1, color = Color3.fromRGB(60, 200, 185) },
		{ name = "Uncommon", chance = 27, value = 4, seconds = 5, price = 150, stock = 35, most = 3, points = 2, tickets = 2, color = Color3.fromRGB(110, 210, 80) },
		{ name = "Rare", chance = 9.7, value = 15, seconds = 4, price = 800, stock = 18, most = 2, points = 4, tickets = 3, color = Color3.fromRGB(70, 150, 235) },
		{ name = "Epic", chance = 2.8, value = 55, seconds = 3, price = 6000, stock = 7, most = 1, points = 7, tickets = 5, color = Color3.fromRGB(175, 95, 235) },
		{ name = "Legendary", chance = 0.45, value = 200, seconds = 2.5, price = 45000, stock = 3, most = 1, points = 12, tickets = 8, color = Color3.fromRGB(255, 190, 50) },
		{ name = "Ultra Special", chance = 0.05, value = 750, seconds = 2, price = 300000, stock = 0.7, most = 1, points = 20, tickets = 12, color = Color3.fromRGB(255, 90, 160) },
	},
	-- name: also the name of its model in ReplicatedStorage.Animals, and what saves store: after
	-- a rename, add the old name to RenamedAnimals.
	-- dropTime and value multiply the seconds and value of its rarity.
	Animals = {
		{ name = "Alligator", rarity = 1, habitat = "Swamp", dropTime = 1, value = 1 },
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
	RenamedAnimals = { Aggy = "Alligator" }, -- old name in saves = new name
	-- Zoo level: the points of the animals in habitats plus the points of the decorations. It is not
	-- saved: it is worked out from what the island has, so these numbers can change at any time.
	-- points: needed for the level | visitors: at the same time
	-- luck: multiplies the chance of every rarity above Common to be in the shop (not in the egg)
	-- gift: multiplies the coins of the daily gifts | giftRarity: of the animal given as a gift
	Levels = {
		{ points = 0, visitors = 3, luck = 1, gift = 1, giftRarity = 3 },
		{ points = 6, visitors = 5, luck = 1.25, gift = 2, giftRarity = 3 },
		{ points = 20, visitors = 7, luck = 1.5, gift = 4, giftRarity = 3 },
		{ points = 45, visitors = 9, luck = 1.75, gift = 8, giftRarity = 3 },
		{ points = 90, visitors = 11, luck = 2, gift = 15, giftRarity = 4 },
		{ points = 160, visitors = 13, luck = 2.25, gift = 30, giftRarity = 4 },
		{ points = 270, visitors = 15, luck = 2.5, gift = 60, giftRarity = 4 },
		{ points = 420, visitors = 17, luck = 2.75, gift = 100, giftRarity = 5 },
		{ points = 620, visitors = 19, luck = 3, gift = 150, giftRarity = 5 },
		{ points = 900, visitors = 21, luck = 3.25, gift = 200, giftRarity = 5 },
	},
	-- Daily gifts, in order; after the last one they start again. Missing a day loses nothing.
	-- coins: multiplied by the gift of the zoo level | tickets: multiplied by the zoo level
	Gifts = {
		{ coins = 100 },
		{ tickets = 15 },
		{ coins = 200 },
		{ tickets = 30 },
		{ coins = 400 },
		{ tickets = 60 },
		{ animal = true },
	},
	GiftHours = 20,        -- between two gifts: less than a day, so the hour can change a bit
	-- While nobody plays an island, each hour it earns these baskets of berries and visits
	AwayBaskets = 2,
	AwayVisits = 1,        -- for every visitor of the zoo level
	AwayHours = 8,         -- the most that counts
	AwayMinutes = 10,      -- the least
	VisitStops = 3,        -- habitats seen in one visit
	VisitSeconds = 5,      -- time looking at each habitat
	VisitorSpeed = 9,
	-- Bought with tickets, for any habitat. name: also its model in ReplicatedStorage.Decorations
	-- and what saves store, so do not rename. points: what it adds to the zoo level.
	Decorations = {
		{ name = "Flower Bed", price = 15, points = 1 },
		{ name = "Park Bench", price = 25, points = 2 },
		{ name = "Lamp Post", price = 40, points = 2 },
		{ name = "Mushroom Ring", price = 70, points = 3 },
		{ name = "Bird Bath", price = 120, points = 4 },
		{ name = "Log Arch", price = 200, points = 5 },
		{ name = "Balloon Stand", price = 350, points = 7 },
		{ name = "Tiki Totem", price = 600, points = 9 },
		{ name = "Stone Fountain", price = 1000, points = 12 },
		{ name = "Topiary Elephant", price = 1800, points = 16 },
		{ name = "Crystal Cluster", price = 3000, points = 20 },
		{ name = "Golden Paw Statue", price = 6000, points = 28 },
	},
	DecorPerHabitat = 8,   -- same as the DecorSpots in each habitat
	DecorRefund = 0.5,     -- part of the price given back when removing one
	DecorRange = 30,       -- how far from the habitat's sign a player can still decorate
	ShopSeconds = 600,     -- the stock changes at the same time on every server
	ShopRange = 25,        -- how far from the shop a player can still buy
	SaveSlots = 3,         -- islands each player can keep
	AutosaveSeconds = 60,
	-- Upgrades bought once with Robux (game passes). id: from Creator Hub > Monetization > Passes,
	-- where the price is set too. With id 0 players do not see it, and in Studio its button turns it on to test it.
	Passes = {
		{ key = "Speed", id = 0, icon = "👟", name = "Fast Walk", text = "Walk 50% faster" },
		{ key = "Coins", id = 0, icon = "💰", name = "2x Coins", text = "Berries sell for double" },
		{ key = "Tickets", id = 0, icon = "🎟️", name = "2x Tickets", text = "Visitors pay double" },
		{ key = "Collect", id = 0, icon = "🧲", name = "Auto Collect", text = "Berries come to you" },
		{ key = "Bag", id = 0, icon = "🍒", name = "Big Basket", text = "Carry 300 berries" },
		{ key = "Inventory", id = 0, icon = "🎒", name = "Big Inventory", text = "Store 150 animals" },
	},
	-- Coins bought with Robux, as many times as wanted (developer products, with the same id rules).
	-- They make the egg a paid random item for Roblox: keep showing the odds of every animal.
	CoinPacks = {
		{ key = "Handful", id = 0, icon = "💵", name = "Handful of Coins", coins = 2500 },
		{ key = "Sack", id = 0, icon = "💰", name = "Sack of Coins", coins = 15000 },
		{ key = "Vault", id = 0, icon = "🏦", name = "Vault of Coins", coins = 100000 },
	},
	BigCarryLimit = 300,   -- with the Bag pass
	BigInventorySize = 150, -- with the Inventory pass
	AutoCollectSeconds = 1.5, -- with the Collect pass: time a berry stays on the ground
	WalkSpeed = 16,
	FastWalkSpeed = 24,    -- with the Speed pass
	DataStoreName = "SanctuaryCreator_v1",
}

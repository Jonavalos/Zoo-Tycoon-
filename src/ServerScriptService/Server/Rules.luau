-- Pure game rules: no instances, no saving. Animals are known by name.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Rules = { animals = {} }
for _, animal in Config.Animals do Rules.animals[animal.name] = animal end

-- seconds between berries, and coins per berry
function Rules.dropSeconds(name)
	local animal = Rules.animals[name]
	return Config.Rarities[animal.rarity].seconds * animal.dropTime
end

function Rules.berryValue(name)
	local animal = Rules.animals[name]
	return math.max(1, math.floor(Config.Rarities[animal.rarity].value * animal.value + 0.5))
end

function Rules.income(name)
	return Rules.berryValue(name) / Rules.dropSeconds(name)
end

function Rules.price(name)
	return Config.Rarities[Rules.animals[name].rarity].price
end

function Rules.ofRarity(tier)
	local names = {}
	for _, animal in Config.Animals do
		if animal.rarity == tier then table.insert(names, animal.name) end
	end
	return names
end

-- roll: 0 to 100. Returns a rarity.
function Rules.hatch(roll)
	local total = 0
	for tier, rarity in Config.Rarities do
		total += rarity.chance
		if roll < total then return tier end
	end
	return 1
end

-- Shop stock of a period: name -> amount for each player. The period is the
-- random seed, so every server shows the same animals.
function Rules.stock(period)
	local rng, stock, commons = Random.new(period), {}, false
	for _, animal in Config.Animals do
		local rarity = Config.Rarities[animal.rarity]
		-- always roll both numbers, so one animal does not change the next
		local roll, amount = rng:NextNumber(0, 100), rng:NextInteger(1, rarity.most)
		if roll < rarity.stock then
			stock[animal.name] = amount
			commons = commons or animal.rarity == 1
		end
	end
	if not commons then -- new players must always find something
		local names = Rules.ofRarity(1)
		stock[names[rng:NextInteger(1, #names)]] = Config.Rarities[1].most
	end
	return stock
end

-- Where a new animal goes, given the names already owned. Returns "added";
-- "swapped" and the position of the weakest animal of a full habitat; or "full".
function Rules.place(names, name)
	local count, weakest = 0, nil
	for i, other in names do
		if Rules.animals[other].habitat == Rules.animals[name].habitat then
			count += 1
			if not weakest or Rules.income(other) < Rules.income(names[weakest]) then weakest = i end
		end
	end
	if count < Config.MaxPerHabitat then return "added" end
	if Rules.income(name) > Rules.income(names[weakest]) then return "swapped", weakest end
	return "full"
end

-- Saves up to version 3 stored Aggys as rarity numbers: each becomes an animal of that rarity.
function Rules.fromSave(saved)
	if type(saved) == "number" then return Rules.ofRarity(math.clamp(saved, 1, #Config.Rarities))[1] end
	return Rules.animals[saved] and saved
end

return Rules

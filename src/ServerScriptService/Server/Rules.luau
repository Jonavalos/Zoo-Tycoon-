-- Pure progression rules: no instances, no saving. Units are lists of rarity tiers.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Rules = {}

function Rules.price(base, owned)
	return math.floor(base * Config.PriceGrowth ^ math.max(owned - 1, 0))
end

function Rules.multiplier(combines)
	return 1 + combines * Config.CombineBonus
end

function Rules.combineCost(combines)
	return math.floor(Config.CombineCost * Config.CombineGrowth ^ combines)
end

-- roll: 0 to 100
function Rules.hatch(roll)
	local total = 0
	for tier, rarity in Config.Rarities do
		total += rarity.chance
		if roll < total then return tier end
	end
	return 1
end

-- lowest tier with enough identical units, or nil. The top tier never merges.
function Rules.mergeable(units)
	local counts = {}
	for _, tier in units do counts[tier] = (counts[tier] or 0) + 1 end
	for tier = 1, #Config.Rarities - 1 do
		if (counts[tier] or 0) >= Config.MergeCount then return tier end
	end
	return nil
end

function Rules.merge(units, tier)
	local result, removed = {}, 0
	for _, t in units do
		if t == tier and removed < Config.MergeCount then removed += 1 else table.insert(result, t) end
	end
	table.insert(result, tier + 1)
	return result
end

-- Adds a unit. In a full habitat it completes a merge if it can; otherwise the
-- weakest unit leaves, so six different units never block the player.
-- Returns the new list, the outcome (added, merged, swapped, discarded) and the tier merged or removed.
function Rules.add(units, tier)
	local result = table.clone(units)
	table.insert(result, tier)
	if #result <= Config.MaxUnits then return result, "added" end
	local triple = Rules.mergeable(result)
	if triple then return Rules.merge(result, triple), "merged", triple end
	local weakest = #result
	for i, t in result do
		if t < result[weakest] then weakest = i end
	end
	local removed = table.remove(result, weakest)
	return result, if weakest == #units + 1 then "discarded" else "swapped", removed
end

return Rules

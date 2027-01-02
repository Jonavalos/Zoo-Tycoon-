-- Where each animal walks inside its habitat. The server only decides the walks, one
-- attribute per walk; every client (Client/Habitats) moves the models from it.
local HttpService = game:GetService("HttpService")
local Wander = {}
local rng = Random.new()
-- free ground of a habitat, inside the decorations, den and pond: studs to each side of
-- its center, and from the front and back edges of its floor
local SIDE, FRONT, BACK = 18, 13, 16
local GAP = 7 -- studs kept between two animals

-- Places where a new animal can start, on the ground
function Wander.starts(plot)
	local floor, places = plot.Floor, {}
	for z = FRONT - floor.Size.Z / 2, floor.Size.Z / 2 - BACK, GAP do
		for x = -SIDE, SIDE, 9 do table.insert(places, floor.CFrame * Vector3.new(x, floor.Size.Y / 2 + 0.05, z)) end
	end
	return places
end

local function along(walk, time)
	return walk.from:Lerp(walk.to, math.clamp((time - walk.start) / walk.seconds, 0, 1))
end

function Wander.at(unit, time)
	return along(unit.walk, time)
end

function Wander.begin(unit, position, now)
	unit.walk = { from = position, to = position, start = now, seconds = 1 }
	unit.nextWalk = now + rng:NextNumber(0.5, 4)
end

-- A walk is free when it never gets closer to another animal than GAP, or than it already is.
-- It looks ahead until both have stopped; walks that start later are checked against this one.
local function isFree(unit, units, walk)
	for _, other in units do
		if other == unit or other.plot ~= unit.plot then continue end
		local limit = math.min(GAP, (walk.from - Wander.at(other, walk.start)).Magnitude)
		local last = math.max(walk.start + walk.seconds, other.walk.start + other.walk.seconds)
		for time = walk.start + 0.3, last + 0.3, 0.3 do
			if (along(walk, time) - Wander.at(other, time)).Magnitude < limit then return false end
		end
	end
	return true
end

function Wander.update(units, now)
	for _, unit in units do
		if now < unit.nextWalk then continue end
		unit.nextWalk = now + rng:NextNumber(1, 3)
		local from, floor = Wander.at(unit, now), unit.plot.Floor
		local half = floor.Size.Z / 2
		for _ = 1, 6 do
			local to = floor.CFrame * Vector3.new(rng:NextNumber(-SIDE, SIDE), 0, rng:NextNumber(FRONT - half, half - BACK))
			to = Vector3.new(to.X, from.Y, to.Z)
			local distance = (to - from).Magnitude
			local walk = { from = from, to = to, start = now, seconds = distance / rng:NextNumber(2.5, 4.5) }
			if distance > 4 and isFree(unit, units, walk) then
				unit.walk = walk
				unit.nextWalk = now + walk.seconds + rng:NextNumber(2, 7)
				unit.model:SetAttribute("Walk", HttpService:JSONEncode({ from.X, from.Z, to.X, to.Z, now, walk.seconds }))
				break
			end
		end
	end
end

return Wander

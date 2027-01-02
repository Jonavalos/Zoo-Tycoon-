-- Visitors of each island. The server only plans the walk and collects the tickets:
-- every client draws the visitors from the plan, so nothing is sent while they walk.
local HttpService = game:GetService("HttpService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rules = require(script.Parent.Rules)
local template = game:GetService("ServerStorage").IslandTemplate
local folder = Instance.new("Folder") folder.Name = "Visitors" folder.Parent = RS

local Visitors = {}
local rng = Random.new()
local DOCK, BOAT = 115, 61.5 -- x of the dock and z of the boat, from the template's pivot
local LANE, FENCE = 3.5, 5.9 -- visitors walk inside the lane and stop next to the fence

local centers = {}
for _, habitat in template.Habitats:GetChildren() do
	centers[habitat.Name] = template:GetPivot():PointToObjectSpace(habitat.Floor.Position)
end

-- A walk: points { x, z, arrive, leave, tickets }, with seconds since the start.
function Visitors.plan(names, random)
	local animals, habitats = {}, {}
	for _, name in names do
		local habitat = Rules.animals[name].habitat
		if not animals[habitat] then
			animals[habitat] = {}
			table.insert(habitats, habitat)
		end
		table.insert(animals[habitat], name)
	end
	random:Shuffle(habitats)
	while #habitats > Config.VisitStops do table.remove(habitats) end
	table.sort(habitats, function(a, b) return centers[a].X < centers[b].X end)

	local speed = Config.VisitorSpeed * random:NextNumber(0.85, 1.15)
	local dock, lane = DOCK + random:NextNumber(-2, 2), random:NextNumber(-LANE, LANE)
	local points = { { dock, BOAT, 0, 0, 0 } }
	local function walk(x, z, wait, tickets)
		local last = points[#points]
		local arrive = last[4] + Vector2.new(x - last[1], z - last[2]).Magnitude / speed
		table.insert(points, { x, z, arrive, arrive + (wait or 0), tickets or 0 })
	end
	walk(dock, lane)
	for _, habitat in habitats do
		local side = math.sign(centers[habitat].Z)
		local x = centers[habitat].X + side * random:NextNumber(-18, 7) -- not in front of the decoration sign
		local favorite = animals[habitat][random:NextInteger(1, #animals[habitat])]
		walk(x, lane)
		walk(x, side * FENCE, Config.VisitSeconds * random:NextNumber(0.8, 1.4), Rules.tickets(favorite))
		walk(x, lane)
	end
	walk(dock, lane)
	walk(dock, BOAT)
	for _, point in points do
		for i, value in point do point[i] = math.round(value * 100) / 100 end
	end
	return points
end

local function add(s, names)
	local points = Visitors.plan(names, rng)
	local start = workspace:GetServerTimeNow()
	local item = Instance.new("Configuration") item.Name = "Visitor"
	item:SetAttribute("OwnerId", s.island:GetAttribute("OwnerId"))
	item:SetAttribute("Origin", s.island:GetPivot())
	item:SetAttribute("Start", start)
	item:SetAttribute("Seed", rng:NextInteger(1, 1e6))
	item:SetAttribute("Path", HttpService:JSONEncode(points))
	item.Parent = folder
	table.insert(s.visitors, { item = item, start = start, points = points, paid = 0 })
end

-- Adds and removes visitors. Returns the tickets paid since the last call and whether anything changed.
function Visitors.update(s, names)
	local now, earned, changed = workspace:GetServerTimeNow(), 0, false
	for i = #s.visitors, 1, -1 do
		local visitor = s.visitors[i]
		local time = now - visitor.start
		while visitor.paid < #visitor.points and time >= visitor.points[visitor.paid + 1][4] do
			visitor.paid += 1
			earned += visitor.points[visitor.paid][5]
		end
		if visitor.paid == #visitor.points then
			visitor.item:Destroy()
			table.remove(s.visitors, i)
			changed = true
		end
	end
	if os.clock() >= s.nextVisitor then
		s.nextVisitor = os.clock() + rng:NextNumber(1.5, 4)
		if #names > 0 and #s.visitors < Config.Levels[s.level].visitors then
			add(s, names)
			changed = true
		end
	end
	return earned, changed or earned > 0
end

function Visitors.clear(s)
	for _, visitor in s.visitors do visitor.item:Destroy() end
	table.clear(s.visitors)
end

return Visitors

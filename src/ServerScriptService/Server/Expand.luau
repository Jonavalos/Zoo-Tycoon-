-- Makes a habitat bigger: what is at its back moves towards the sea, the sides and the floor get
-- longer, and the island grows under it. Always from the original shape, so it can also go back.
local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
local Expand = {}
-- studs from the center of the original floor, towards the back
local BACK = 12        -- everything farther than this moves
local GRASS, DIRT = 33, 36 -- edges of the island

local layouts = {}
local function getLayout(plot)
	if layouts[plot] then return layouts[plot] end
	local island = plot.Parent.Parent
	local layout = { floor = plot.Floor.CFrame, parts = {}, trees = {}, ground = island.Ground }
	for _, part in plot:GetDescendants() do
		if not part:IsA("BasePart") or part:FindFirstAncestor("Units") or part:FindFirstAncestor("Decor") then continue end
		local offset = layout.floor:ToObjectSpace(part.CFrame)
		local long = part == plot.Floor or part.Parent.Name == "Enclosure" and math.abs(offset.Z) < 1 and part.Size.Z > 40
		if long or offset.Z > BACK then
			table.insert(layout.parts, { part = part, offset = offset, size = part.Size, long = long })
		end
	end
	-- the trees behind the habitat leave their place to it
	for _, tree in layout.ground:GetChildren() do
		if not tree:IsA("Model") then continue end
		local offset = layout.floor:PointToObjectSpace(tree:GetBoundingBox().Position)
		if math.abs(offset.X) < 35 and offset.Z > 25 then table.insert(layout.trees, tree) end
	end
	layouts[plot] = layout
	plot.Destroying:Once(function() layouts[plot] = nil end)
	return layout
end

-- More ground behind the island, from its edge to a bit farther than the back wall
local function addGround(layout, folder, name, width, from, to)
	if to <= from then return end
	local part = layout.ground[name]:Clone()
	local height = layout.floor:PointToObjectSpace(part.Position).Y
	part.Size = Vector3.new(width, part.Size.Y, to - from)
	part.CFrame = layout.floor * CFrame.new(0, height, (from + to) / 2)
	part.Parent = folder
end

-- size: how many times it was made bigger
function Expand.set(plot, size)
	plot:SetAttribute("Expansions", size)
	if size == 0 and not layouts[plot] then return end
	local layout, more = getLayout(plot), size * Config.ExpandDepth
	for _, item in layout.parts do
		if item.long then item.part.Size = item.size + Vector3.new(0, 0, more) end
		item.part.CFrame = layout.floor * CFrame.new(0, 0, if item.long then more / 2 else more) * item.offset
	end
	for _, tree in layout.trees do tree.Parent = if size == 0 then layout.ground else nil end
	local old = plot:FindFirstChild("MoreGround")
	if old then old:Destroy() end
	local folder = Instance.new("Folder") folder.Name = "MoreGround"
	addGround(layout, folder, "GrassTop", 64, GRASS, 28 + more)
	addGround(layout, folder, "DirtStep", 66, DIRT, 29 + more)
	folder.Parent = plot
end

return Expand

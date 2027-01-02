-- Guide for new players: the current step on screen, and a line with an arrow to its place.
-- The server decides the step (attribute "Guide"); without one, nothing is shown.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Shared = game:GetService("ReplicatedStorage"):WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Action = Shared:WaitForChild("Action")
local player = Players.LocalPlayer
local World = workspace:WaitForChild("World")
local hub, islands = World:WaitForChild("Hub"), World:WaitForChild("Islands")
local gold, dark = Color3.fromRGB(255, 215, 90), Color3.fromRGB(60, 45, 0)

-- It takes the place of the short messages, which cover it while they last.
local toast = player:WaitForChild("PlayerGui"):WaitForChild("ToastUI"):WaitForChild("Toast")
local gui = Instance.new("ScreenGui") gui.Name = "GuideUI" gui.ResetOnSpawn = false gui.Enabled = false gui.Parent = player.PlayerGui
local panel = Instance.new("Frame") panel.Name = "Panel" panel.AnchorPoint = Vector2.new(0.5, 0) panel.Size = UDim2.new(0.92, 0, 0, 34)
panel.BackgroundColor3 = gold panel.Parent = gui
Instance.new("UICorner").Parent = panel
local limit = Instance.new("UISizeConstraint") limit.MaxSize = Vector2.new(320, 34) limit.Parent = panel
local function add(class, name, position, size, color)
	local item = Instance.new(class) item.Name = name item.Position = position item.Size = size
	item.BackgroundTransparency = 1 item.TextColor3 = color item.Font = Enum.Font.FredokaOne item.TextScaled = true item.Parent = panel
	return item
end
local label = add("TextLabel", "Step", UDim2.fromOffset(8, 2), UDim2.new(1, -66, 1, -4), dark)
label.TextXAlignment = Enum.TextXAlignment.Left
local skip = add("TextButton", "Skip", UDim2.new(1, -54, 0, 3), UDim2.new(0, 50, 1, -6), Color3.new(1, 1, 1))
skip.BackgroundTransparency = 0 skip.BackgroundColor3 = Color3.fromRGB(120, 95, 30) skip.Text = "Skip"
Instance.new("UICorner").Parent = skip
local skipPad = Instance.new("UIPadding") skipPad.PaddingTop = UDim.new(0, 5) skipPad.PaddingBottom = UDim.new(0, 5) skipPad.Parent = skip
skip.Activated:Connect(function() Action:FireServer("skipGuide") end)

local from, to = Instance.new("Attachment"), Instance.new("Attachment")
from.Name, to.Name = "GuideFrom", "GuideTo"
from.Parent, to.Parent = workspace.Terrain, workspace.Terrain
local beam = Instance.new("Beam") beam.Name = "GuideLine" beam.Attachment0, beam.Attachment1 = from, to beam.FaceCamera = true
beam.Width0, beam.Width1 = 0.6, 1 beam.Color = ColorSequence.new(Color3.fromRGB(255, 150, 20)) beam.LightInfluence = 0
beam.Transparency = NumberSequence.new(0.4, 0) beam.Segments = 1 beam.Enabled = false beam.Parent = workspace.Terrain
local arrow = Instance.new("BillboardGui") arrow.Name = "GuideArrow" arrow.Size = UDim2.fromOffset(44, 44) arrow.AlwaysOnTop = true
arrow.Adornee = to arrow.Enabled = false arrow.ResetOnSpawn = false arrow.Parent = player.PlayerGui
local mark = Instance.new("TextLabel") mark.Size = UDim2.fromScale(1, 1) mark.BackgroundTransparency = 1 mark.Text = "▼"
mark.TextColor3 = gold mark.TextStrokeTransparency = 0 mark.Font = Enum.Font.FredokaOne mark.TextScaled = true mark.Parent = arrow

local function myIsland()
	for _, island in islands:GetChildren() do
		if island:GetAttribute("OwnerId") == player.UserId then return island end
	end
end

local function nearest(position, list, place)
	local best, shortest
	for _, item in list do
		local spot = place(item)
		local distance = spot and (spot - position).Magnitude
		if distance and (not shortest or distance < shortest) then best, shortest = spot, distance end
	end
	return best
end

-- Where the step is done, or nil while that part of the island has not reached this device.
local sellPos = hub:WaitForChild("SellRing"):WaitForChild("SellZone").Position
local shopPos = hub:WaitForChild("ExplorerShop"):WaitForChild("ShopPrompt").Position
local places = {
	Collect = function(position, island)
		local drops = workspace:FindFirstChild("Drops")
		local first = island.Habitats:FindFirstChild(Config.Animals[1].habitat)
		local floor = first and first:FindFirstChild("Floor")
		return nearest(position, drops and drops:GetChildren() or {}, function(berry)
			return berry:GetAttribute("OwnerId") == player.UserId and berry.Position or nil
		end) or floor and floor.Position
	end,
	Sell = function() return sellPos end,
	Buy = function() return shopPos end,
	Decorate = function(position, island)
		return nearest(position, island.Habitats:GetChildren(), function(habitat)
			local sign = habitat:FindFirstChild("DecorSign")
			return sign and sign:GetPivot().Position
		end)
	end,
}

-- The next point on foot: over the bridge, along the path and through the gates. It is worked out
-- as the template is built: center of the hub at 0, bridge and path along X.
local HUB, PLAZA, FENCE = 50, 97, 9
local function nextPoint(island, position, goal)
	local pivot = island:GetPivot()
	local a, b = pivot:PointToObjectSpace(position), pivot:PointToObjectSpace(goal)
	local function habitatAt(point)
		if math.abs(point.Z) < FENCE then return end
		for _, habitat in island.Habitats:GetChildren() do
			local floor = habitat:FindFirstChild("Floor")
			local center = floor and pivot:PointToObjectSpace(floor.Position)
			if center and center.Z * point.Z > 0 and math.abs(point.X - center.X) < floor.Size.X / 2 then return center end
		end
	end
	local function at(x, z) return pivot * Vector3.new(x, 1, z) end
	local inside, wanted = habitatAt(a), habitatAt(b)
	if inside and inside ~= wanted then
		local off = math.abs(a.X - inside.X) > 4 and math.abs(a.Z) > 15
		return at(inside.X, if off then math.sign(inside.Z) * 13 else 0)
	elseif a.X < HUB and b.X > HUB then return at(HUB + 2, 0)
	elseif a.X < PLAZA and b.X > PLAZA then return at(PLAZA + 3, 0)
	elseif a.X > PLAZA and b.X < PLAZA then return at(PLAZA - 2, 0)
	elseif a.X > HUB and b.X < HUB then return at(HUB - 4, 0)
	elseif wanted and not inside and math.abs(a.X - wanted.X) > 4 then return at(wanted.X, 0) end
	return goal
end

places.Tickets = places.Collect -- something to do while the visitors pay

local function windowOpen()
	for _, screen in player.PlayerGui:GetChildren() do
		if screen:IsA("ScreenGui") and screen.Enabled and screen:FindFirstChild("Window") then return true end
	end
	local menu = player.PlayerGui:FindFirstChild("GameUI") and player.PlayerGui.GameUI:FindFirstChild("IslandMenu")
	return menu ~= nil and menu.Visible
end

local function showText(key)
	for i, step in Config.Guide do
		if step.key ~= key then continue end
		local progress = ""
		if key == "Collect" then progress = ": " .. math.min(player:GetAttribute("Carry") or 0, Config.GuideBerries) .. "/" .. Config.GuideBerries
		elseif key == "Tickets" then progress = ": " .. (player:GetAttribute("Tickets") or 0) .. "/" .. Config.Decorations[1].price end
		label.Text = i .. "/" .. #Config.Guide .. "  " .. step.text .. progress
	end
end

local point, nextLook = nil, 0
RunService.PreRender:Connect(function()
	local key = player:GetAttribute("Guide")
	local root = key and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if os.clock() >= nextLook then
		nextLook = os.clock() + 0.2
		point = nil
		gui.Enabled = key ~= nil and not windowOpen()
		if gui.Enabled then
			panel.Position = toast.Position
			showText(key)
			local island = myIsland()
			if root and island and island:FindFirstChild("Habitats") then
				local goal = places[key](root.Position, island) or island:GetPivot() * Vector3.new(PLAZA + 3, 1, 0)
				point = nextPoint(island, root.Position, goal)
			end
		end
	end
	local shown = point ~= nil and root ~= nil
	beam.Enabled, arrow.Enabled = shown, shown
	if not shown then return end
	from.WorldPosition = root.Position - Vector3.new(0, 2, 0)
	to.WorldPosition = point
	arrow.StudsOffsetWorldSpace = Vector3.new(0, 3.5 + math.sin(os.clock() * 5) * 0.5, 0)
end)

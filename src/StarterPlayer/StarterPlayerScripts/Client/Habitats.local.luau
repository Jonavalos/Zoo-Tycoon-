-- Moves the animals along the walks decided by the server, and opens the habitat
-- gates when the owner of the island comes close.
local CollectionService = game:GetService("CollectionService")
local HttpService = game:GetService("HttpService")
local RunService = game:GetService("RunService")
local player = game:GetService("Players").LocalPlayer
local islands = workspace:WaitForChild("World"):WaitForChild("Islands")
local VIEW_DISTANCE = 200 -- animals farther than this move in steps of one second
local GATE_DISTANCE, GATE_ANGLE = 11, math.rad(100)

local function turnTowards(angle, goal, amount)
	local turn = (goal - angle + math.pi) % (2 * math.pi) - math.pi
	return angle + turn * math.min(1, amount), math.abs(turn) < 0.02
end

-- Works with any model: the whole body hops and sways, so no leg parts are needed.
local animals = {}
local function addAnimal(model)
	local home = model:GetAttribute("Home")
	if not model:IsDescendantOf(workspace) or not home then return end
	local look = home.LookVector
	local animal = { parts = {}, offsets = {}, height = home.Y, angle = math.atan2(-look.X, -look.Z), phase = math.random() * 6, late = 0 }
	local function addPart(part)
		if not part:IsA("BasePart") then return end
		table.insert(animal.parts, part)
		table.insert(animal.offsets, home:ToObjectSpace(part.CFrame))
		animal.still = false
	end
	local function readWalk()
		local walk = model:GetAttribute("Walk")
		animal.walk = if walk then HttpService:JSONDecode(walk) else { home.X, home.Z, home.X, home.Z, 0, 1 }
		animal.still = false
	end
	for _, item in model:GetDescendants() do addPart(item) end
	model.DescendantAdded:Connect(addPart)
	model:GetAttributeChangedSignal("Walk"):Connect(readWalk)
	readWalk()
	animals[model] = animal
end
CollectionService:GetInstanceAddedSignal("Animal"):Connect(addAnimal)
CollectionService:GetInstanceRemovedSignal("Animal"):Connect(function(model) animals[model] = nil end)
for _, model in CollectionService:GetTagged("Animal") do addAnimal(model) end

local function moveAnimals(delta)
	local now, eye = workspace:GetServerTimeNow(), workspace.CurrentCamera.CFrame.Position
	local parts, frames = {}, {}
	for _, animal in animals do
		if animal.still then continue end
		local fromX, fromZ, toX, toZ, start, seconds = table.unpack(animal.walk)
		local way = math.clamp((now - start) / seconds, 0, 1)
		local position = Vector3.new(fromX + (toX - fromX) * way, animal.height, fromZ + (toZ - fromZ) * way)
		animal.late += delta
		if (position - eye).Magnitude > VIEW_DISTANCE and animal.late < 1 then continue end
		local turned = true
		if fromX ~= toX or fromZ ~= toZ then
			animal.angle, turned = turnTowards(animal.angle, math.atan2(fromX - toX, fromZ - toZ), animal.late * 4)
		end
		animal.late = 0
		local sway = CFrame.identity
		if way < 1 then
			local step = math.sin(now * 7 + animal.phase)
			sway = CFrame.new(0, math.abs(step) * 0.22, 0) * CFrame.Angles(0, 0, step * 0.05)
		else
			animal.still = turned -- nothing to do until the next walk
		end
		local root = CFrame.new(position) * CFrame.Angles(0, animal.angle, 0) * sway
		for i, part in animal.parts do
			table.insert(parts, part)
			table.insert(frames, root * animal.offsets[i])
		end
	end
	workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Closed position of each gate, read only once: read again while open, the gate would
-- keep turning. Not a weak table, because those forget instances that still exist.
local gates = {}
islands.DescendantRemoving:Connect(function(item) gates[item] = nil end)
local function moveGates(delta)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	for _, island in islands:GetChildren() do
		if island:GetAttribute("OwnerId") ~= player.UserId or not island:FindFirstChild("Habitats") then continue end
		for _, habitat in island.Habitats:GetChildren() do
			local model = habitat:FindFirstChild("Gate")
			local left, right = model and model:FindFirstChild("Left"), model and model:FindFirstChild("Right")
			if not left or not right then continue end
			local gate = gates[model]
			if not gate then
				gate = { left = left:GetPivot(), right = right:GetPivot(), open = 0 }
				gates[model] = gate
			end
			local center = (gate.left.Position + gate.right.Position) / 2
			local goal = if root and (root.Position - center).Magnitude < GATE_DISTANCE then 1 else 0
			if gate.open == goal then continue end
			gate.open = if goal == 1 then math.min(1, gate.open + delta * 3) else math.max(0, gate.open - delta * 2)
			local angle = GATE_ANGLE * gate.open * gate.open * (3 - 2 * gate.open)
			left:PivotTo(gate.left * CFrame.Angles(0, -angle, 0))
			right:PivotTo(gate.right * CFrame.Angles(0, angle, 0))
			for _, part in model:GetDescendants() do
				if part:IsA("BasePart") then part.CanCollide = gate.open == 0 end
			end
		end
	end
end

RunService.PreRender:Connect(moveAnimals)
RunService.PreSimulation:Connect(moveGates)

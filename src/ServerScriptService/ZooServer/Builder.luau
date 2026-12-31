--!strict
-- Modelos provisionales hechos con piezas simples.

local CollectionService = game:GetService("CollectionService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage.ZooShared.Config)

local Builder = {}

local WOOD = Color3.fromRGB(124, 84, 52)

local function part(parent: Instance, name: string, size: Vector3, cframe: CFrame, color: Color3, material: Enum.Material?): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Size = size
	p.CFrame = cframe
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.Parent = parent
	return p
end

local function sign(target: BasePart, face: Enum.NormalId, text: string): TextLabel
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.Text = text
	label.Parent = gui
	return label
end

function Builder.road(parent: Instance)
	local length = Config.PlotSpacing * Config.PlotCount / 2
	part(parent, "Road", Vector3.new(length, 0.2, Config.RoadWidth), CFrame.new(0, 0.1, 0), Color3.fromRGB(196, 178, 148), Enum.Material.Pavement)
end

function Builder.plot(parent: Instance, index: number, cframe: CFrame): (Model, TextLabel)
	local model = Instance.new("Model")
	model.Name = "Plot" .. index
	local size = Config.PlotSize
	part(model, "Ground", Vector3.new(size, 0.2, size), cframe * CFrame.new(0, 0.1, 0), Color3.fromRGB(106, 158, 84), Enum.Material.Grass)

	-- Arco de entrada
	local front = -size / 2
	part(model, "PostL", Vector3.new(2, 14, 2), cframe * CFrame.new(-11, 7, front), WOOD, Enum.Material.Wood)
	part(model, "PostR", Vector3.new(2, 14, 2), cframe * CFrame.new(11, 7, front), WOOD, Enum.Material.Wood)
	local board = part(model, "Board", Vector3.new(24, 4, 1), cframe * CFrame.new(0, 13, front), Color3.fromRGB(58, 94, 62), Enum.Material.Wood)
	local label = sign(board, Enum.NormalId.Front, "Parcela libre")

	model.Parent = parent
	return model, label
end

function Builder.habitat(def: Config.Habitat, cframe: CFrame): Model
	local model = Instance.new("Model")
	model.Name = "Habitat"
	local size = def.size
	local half = size / 2
	part(model, "Ground", Vector3.new(size, 0.2, size), cframe * CFrame.new(0, 0.3, 0), Color3.fromRGB(201, 178, 116), Enum.Material.Sand)

	for side = 0, 3 do
		local sideCFrame = cframe * CFrame.Angles(0, side * math.pi / 2, 0)
		for _, height in { 1.4, 3, 4.6 } do
			part(model, "Rail", Vector3.new(size, 0.4, 0.3), sideCFrame * CFrame.new(0, height, -half), WOOD, Enum.Material.Wood)
		end
		for offset = -half, half - 8, 8 do
			part(model, "Post", Vector3.new(0.8, 5.4, 0.8), sideCFrame * CFrame.new(offset, 2.7, -half), WOOD, Enum.Material.Wood)
		end
	end

	local back = half - 4
	part(model, "FoodTrough", Vector3.new(4, 1.2, 2), cframe * CFrame.new(-5, 1, back), WOOD, Enum.Material.Wood)
	part(model, "Food", Vector3.new(3.4, 0.3, 1.4), cframe * CFrame.new(-5, 1.6, back), Color3.fromRGB(150, 190, 70), Enum.Material.Grass)
	part(model, "WaterTrough", Vector3.new(4, 1.2, 2), cframe * CFrame.new(5, 1, back), Color3.fromRGB(130, 130, 135), Enum.Material.Metal)
	part(model, "Water", Vector3.new(3.4, 0.3, 1.4), cframe * CFrame.new(5, 1.6, back), Color3.fromRGB(70, 150, 220), Enum.Material.Glass)

	local board = part(model, "Board", Vector3.new(7, 2.4, 0.4), cframe * CFrame.new(0, 4, -half - 0.5), Color3.fromRGB(58, 94, 62), Enum.Material.Wood)
	sign(board, Enum.NormalId.Front, def.name)
	local prompt = Instance.new("ProximityPrompt")
	prompt.ActionText = "Gestionar"
	prompt.ObjectText = def.name
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 16
	prompt.Enabled = false -- el cliente del dueño lo activa
	prompt.Parent = board

	model.WorldPivot = cframe
	return model
end

-- Las criaturas se construyen mirando a -Z con los pies en el origen.
-- El servidor solo dice de dónde a dónde van; cada cliente las dibuja en movimiento.
local function finishMover(model: Model, position: Vector3)
	for _, descendant in model:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanTouch = false
			descendant.CanQuery = false
		end
	end
	model.WorldPivot = CFrame.identity
	model:PivotTo(CFrame.new(position))
	model.ModelStreamingMode = Enum.ModelStreamingMode.Persistent
	model:SetAttribute("MoveFrom", position)
	model:SetAttribute("MoveTo", position)
	model:SetAttribute("MoveStart", 0)
	model:SetAttribute("MoveSpeed", 1)
	CollectionService:AddTag(model, "ZooMover")
end

local function legs(model: Model, x: number, z: number, height: number, width: number, color: Color3)
	for _, sx in { -x, x } do
		for _, sz in { -z, z } do
			part(model, "Leg", Vector3.new(width, height, width), CFrame.new(sx, height / 2, sz), color)
		end
	end
end

local function eyes(model: Model, x: number, y: number, z: number)
	for _, sx in { -x, x } do
		part(model, "Eye", Vector3.new(0.15, 0.25, 0.25), CFrame.new(sx, y, z), Color3.new(0, 0, 0))
	end
end

function Builder.animal(species: Config.Species, position: Vector3): Model
	local model = Instance.new("Model")
	model.Name = "Animal"
	if species.id == "rabbit" then
		local fur = Color3.fromRGB(205, 190, 175)
		part(model, "Body", Vector3.new(1.1, 1.1, 1.7), CFrame.new(0, 0.8, 0), fur)
		part(model, "Head", Vector3.new(0.9, 0.9, 0.9), CFrame.new(0, 1.5, -1), fur)
		part(model, "EarL", Vector3.new(0.25, 1, 0.2), CFrame.new(-0.25, 2.4, -0.9), fur)
		part(model, "EarR", Vector3.new(0.25, 1, 0.2), CFrame.new(0.25, 2.4, -0.9), fur)
		part(model, "Tail", Vector3.new(0.5, 0.5, 0.5), CFrame.new(0, 1, 1), Color3.new(1, 1, 1))
		legs(model, 0.35, 0.55, 0.4, 0.35, fur)
		eyes(model, 0.42, 1.6, -1.2)
	elseif species.id == "zebra" then
		local white, black = Color3.fromRGB(240, 240, 240), Color3.fromRGB(35, 35, 35)
		part(model, "Body", Vector3.new(1.8, 1.9, 4), CFrame.new(0, 3, 0), white)
		for i = -1, 1 do
			part(model, "Stripe", Vector3.new(1.84, 1.94, 0.35), CFrame.new(0, 3, i * 1.2), black)
		end
		part(model, "Neck", Vector3.new(0.9, 2.2, 1), CFrame.new(0, 4.4, -1.9) * CFrame.Angles(math.rad(-25), 0, 0), white)
		part(model, "Mane", Vector3.new(0.3, 2.3, 0.5), CFrame.new(0, 4.8, -1.4) * CFrame.Angles(math.rad(-25), 0, 0), black)
		part(model, "Head", Vector3.new(1, 1, 1.9), CFrame.new(0, 5.4, -2.8), white)
		part(model, "Snout", Vector3.new(1.04, 0.8, 0.5), CFrame.new(0, 5.3, -3.6), black)
		part(model, "Tail", Vector3.new(0.25, 1.6, 0.25), CFrame.new(0, 3, 2.1), black)
		legs(model, 0.6, 1.5, 2.1, 0.5, white)
		eyes(model, 0.48, 5.6, -2.7)
	else
		local fur, mane = Color3.fromRGB(214, 164, 86), Color3.fromRGB(130, 74, 34)
		part(model, "Body", Vector3.new(2, 1.9, 4.2), CFrame.new(0, 2.6, 0), fur)
		part(model, "Mane", Vector3.new(2.9, 2.9, 1.2), CFrame.new(0, 3.6, -2.2), mane)
		part(model, "Head", Vector3.new(1.7, 1.7, 1.5), CFrame.new(0, 3.6, -3), fur)
		part(model, "Snout", Vector3.new(0.9, 0.7, 0.6), CFrame.new(0, 3.3, -3.9), Color3.fromRGB(240, 215, 170))
		part(model, "Tail", Vector3.new(0.3, 0.3, 2), CFrame.new(0, 3, 3), fur)
		part(model, "TailTip", Vector3.new(0.6, 0.6, 0.6), CFrame.new(0, 3, 4), mane)
		legs(model, 0.7, 1.6, 1.7, 0.65, fur)
		eyes(model, 0.82, 3.9, -3.4)
	end
	finishMover(model, position)
	return model
end

function Builder.visitor(position: Vector3): (Model, TextLabel)
	local model = Instance.new("Model")
	model.Name = "Visitor"
	local shirt = Color3.fromHSV(math.random(), 0.6, 0.85)
	local skins = { Color3.fromRGB(245, 208, 170), Color3.fromRGB(198, 140, 98), Color3.fromRGB(116, 76, 52) }
	local skin = skins[math.random(#skins)]
	part(model, "Legs", Vector3.new(1.5, 1.8, 0.8), CFrame.new(0, 0.9, 0), Color3.fromRGB(60, 72, 104))
	part(model, "Torso", Vector3.new(1.8, 1.8, 0.9), CFrame.new(0, 2.7, 0), shirt)
	part(model, "ArmL", Vector3.new(0.5, 1.7, 0.6), CFrame.new(-1.15, 2.7, 0), skin)
	part(model, "ArmR", Vector3.new(0.5, 1.7, 0.6), CFrame.new(1.15, 2.7, 0), skin)
	local head = part(model, "Head", Vector3.new(1.1, 1.1, 1.1), CFrame.new(0, 4.2, 0), skin)
	part(model, "Hat", Vector3.new(1.3, 0.3, 1.3), CFrame.new(0, 4.85, 0), shirt)

	local gui = Instance.new("BillboardGui")
	gui.Size = UDim2.fromScale(5, 1.5)
	gui.StudsOffset = Vector3.new(0, 2, 0)
	gui.MaxDistance = 120
	gui.Parent = head
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextScaled = true
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.3
	label.Text = ""
	label.Parent = gui

	finishMover(model, position)
	return model, label
end

return Builder

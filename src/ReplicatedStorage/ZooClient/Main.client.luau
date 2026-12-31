--!strict
-- Interfaz del jugador. No decide nada: pide acciones al servidor y muestra el resultado.

local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage:WaitForChild("ZooShared"):WaitForChild("Config"))
local Movers = require(script.Parent:WaitForChild("Movers"))
local Placement = require(script.Parent:WaitForChild("Placement"))

local player = Players.LocalPlayer
local remote = ReplicatedStorage:WaitForChild("ZooAction") :: RemoteFunction

Movers.start()

local DARK = Color3.fromRGB(30, 41, 34)
local GREEN = Color3.fromRGB(74, 140, 84)
local RED = Color3.fromRGB(176, 72, 62)
local CREAM = Color3.fromRGB(245, 240, 225)

local function make(class: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(class) :: any
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
	end
	if instance:IsA("TextLabel") or instance:IsA("TextButton") then
		instance.Font = Enum.Font.GothamMedium
		instance.TextSize = 16
		instance.TextColor3 = CREAM
	end
	for key, value in props do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

local function round(target: Instance, radius: number)
	make("UICorner", { CornerRadius = UDim.new(0, radius) }, target)
end

local gui = make("ScreenGui", { Name = "ZooGui", ResetOnSpawn = false }, nil)
local scale = make("UIScale", {}, gui)
local function rescale()
	local size = (Workspace.CurrentCamera :: Camera).ViewportSize
	scale.Scale = math.clamp(math.min(size.X / 820, size.Y / 620), 0.55, 1.2)
end
rescale();
(Workspace.CurrentCamera :: Camera):GetPropertyChangedSignal("ViewportSize"):Connect(rescale)

-- Barra superior
local top = make("TextLabel", {
	Name = "Stats",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 8),
	Size = UDim2.fromOffset(520, 40),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.15,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	Text = "",
}, gui)
round(top, 10)

local hint = make("TextLabel", {
	Name = "Hint",
	AnchorPoint = Vector2.new(0.5, 0),
	Position = UDim2.new(0.5, 0, 0, 54),
	Size = UDim2.fromOffset(520, 44),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.4,
	TextSize = 15,
	TextWrapped = true,
	Text = "",
}, gui)
round(hint, 10)

local toast = make("TextLabel", {
	Name = "Toast",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -96),
	Size = UDim2.fromOffset(380, 36),
	BackgroundColor3 = GREEN,
	Visible = false,
	Text = "",
}, gui)
round(toast, 10)

local toastId = 0
local function notify(ok: boolean, message: string)
	toastId += 1
	local id = toastId
	toast.Text = message
	toast.BackgroundColor3 = if ok then GREEN else RED
	toast.Visible = true
	task.delay(3, function()
		if toastId == id then
			toast.Visible = false
		end
	end)
end

local busy = false
local function request(...: any): boolean
	if busy then
		return false
	end
	busy = true
	local success, ok, message = pcall(remote.InvokeServer, remote, ...)
	busy = false
	if not success then
		notify(false, "No se pudo conectar con el servidor")
		return false
	end
	notify(ok, message)
	return ok
end

local function button(parent: Instance, text: string, size: UDim2, color: Color3, callback: () -> ()): any
	local b = make("TextButton", { Text = text, Size = size, BackgroundColor3 = color, TextWrapped = true }, parent)
	round(b, 8)
	b.Activated:Connect(callback)
	return b
end

-- Barra de construcción
local buildBar = make("Frame", {
	Name = "BuildBar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.fromOffset(520, 72),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.15,
}, gui)
round(buildBar, 12)
local function row(parent: Instance)
	make("UIListLayout", {
		FillDirection = Enum.FillDirection.Horizontal,
		HorizontalAlignment = Enum.HorizontalAlignment.Center,
		VerticalAlignment = Enum.VerticalAlignment.Center,
		SortOrder = Enum.SortOrder.LayoutOrder,
		Padding = UDim.new(0, 8),
	}, parent)
end
row(buildBar)

local closePanel: () -> ()
for index, def in Config.Habitats do
	local b = button(buildBar, `{def.name}\n${def.cost}`, UDim2.fromOffset(160, 56), GREEN, function()
		closePanel()
		Placement.begin(def)
	end)
	b.Name = "Build_" .. def.id
	b.LayoutOrder = index
end

-- Botones mientras se coloca (en móvil hacen falta los dos)
local placeBar = make("Frame", {
	Name = "PlaceBar",
	AnchorPoint = Vector2.new(0.5, 1),
	Position = UDim2.new(0.5, 0, 1, -12),
	Size = UDim2.fromOffset(340, 72),
	BackgroundTransparency = 1,
	Visible = false,
}, gui)
row(placeBar)
local confirmButton = button(placeBar, "Colocar", UDim2.fromOffset(150, 52), GREEN, Placement.confirm)
button(placeBar, "Cancelar", UDim2.fromOffset(150, 52), RED, Placement.stop)

local placing = false
local function refreshPlaceBar()
	buildBar.Visible = not placing
	placeBar.Visible = placing
	confirmButton.Visible = UserInputService.PreferredInput ~= Enum.PreferredInput.KeyboardAndMouse
end
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refreshPlaceBar)

Placement.start(function(def, x, z)
	if request("PlaceHabitat", def.id, x, z) then
		Placement.stop()
	end
end, function(active)
	placing = active
	refreshPlaceBar()
end)

-- Panel de un hábitat
local panel = make("Frame", {
	Name = "HabitatPanel",
	AnchorPoint = Vector2.new(1, 0.5),
	Position = UDim2.new(1, -12, 0.5, 0),
	Size = UDim2.fromOffset(290, 420),
	BackgroundColor3 = DARK,
	BackgroundTransparency = 0.05,
	Visible = false,
}, gui)
round(panel, 12)
make("UIPadding", {
	PaddingLeft = UDim.new(0, 12),
	PaddingRight = UDim.new(0, 12),
	PaddingTop = UDim.new(0, 10),
}, panel)
make("UIListLayout", { SortOrder = Enum.SortOrder.LayoutOrder, Padding = UDim.new(0, 6) }, panel)

local selected: Model? = nil
closePanel = function()
	selected = nil
	panel.Visible = false
end
local function selectedId(): number?
	return selected and selected:GetAttribute("HabitatId") :: number?
end

local header = make("Frame", { Size = UDim2.new(1, 0, 0, 30), BackgroundTransparency = 1, LayoutOrder = 1 }, panel)
local title = make("TextLabel", {
	Size = UDim2.new(1, -36, 1, 0),
	BackgroundTransparency = 1,
	Font = Enum.Font.GothamBold,
	TextSize = 18,
	TextXAlignment = Enum.TextXAlignment.Left,
	Text = "",
}, header)
local close = button(header, "X", UDim2.fromOffset(30, 30), RED, function()
	closePanel()
end)
close.Position = UDim2.new(1, -30, 0, 0)

local bars: { [string]: { fill: any, label: any, text: string } } = {}
local function bar(order: number, attribute: string, text: string, color: Color3)
	local back = make("Frame", { Size = UDim2.new(1, 0, 0, 22), BackgroundColor3 = Color3.fromRGB(60, 72, 64), LayoutOrder = order }, panel)
	round(back, 6)
	local fill = make("Frame", { Size = UDim2.fromScale(0, 1), BackgroundColor3 = color }, back)
	round(fill, 6)
	local label = make("TextLabel", { Size = UDim2.fromScale(1, 1), BackgroundTransparency = 1, TextSize = 14 }, back)
	bars[attribute] = { fill = fill, label = label, text = text }
end
bar(2, "Welfare", "Bienestar", Color3.fromRGB(196, 92, 128))
bar(3, "Food", "Comida", Color3.fromRGB(120, 150, 50))
bar(4, "Water", "Agua", Color3.fromRGB(50, 120, 185))
bar(5, "Space", "Espacio", Color3.fromRGB(170, 120, 50))

local list = make("TextLabel", {
	Size = UDim2.new(1, 0, 0, 60),
	BackgroundTransparency = 1,
	TextSize = 14,
	TextWrapped = true,
	TextXAlignment = Enum.TextXAlignment.Left,
	TextYAlignment = Enum.TextYAlignment.Top,
	LayoutOrder = 6,
}, panel)

local supplies = make("Frame", { Size = UDim2.new(1, 0, 0, 40), BackgroundTransparency = 1, LayoutOrder = 7 }, panel)
row(supplies)
button(supplies, `Comida ${Config.FoodCost}`, UDim2.fromOffset(129, 38), Color3.fromRGB(100, 128, 44), function()
	request("Refill", selectedId(), "food")
end).Name = "RefillFood"
button(supplies, `Agua ${Config.WaterCost}`, UDim2.fromOffset(129, 38), Color3.fromRGB(44, 104, 160), function()
	request("Refill", selectedId(), "water")
end).Name = "RefillWater"

local shop = make("Frame", { Size = UDim2.new(1, 0, 0, 62), BackgroundTransparency = 1, LayoutOrder = 8 }, panel)
row(shop)
for index, species in Config.Species do
	local b = button(shop, `{species.icon} {species.name}\n${species.cost}`, UDim2.fromOffset(83, 60), GREEN, function()
		request("BuyAnimal", selectedId(), species.id)
	end)
	b.Name = "Buy_" .. species.id
	b.LayoutOrder = index
	b.TextSize = 14
end

-- Vender pide una segunda pulsación
local sellArmed = false
local sell
sell = button(panel, "Vender hábitat", UDim2.new(1, 0, 0, 34), RED, function()
	if not sellArmed then
		sellArmed = true
		sell.Text = "¿Seguro? Pulsa otra vez"
		task.delay(3, function()
			sellArmed = false
			sell.Text = "Vender hábitat"
		end)
		return
	end
	if request("SellHabitat", selectedId()) then
		closePanel()
	end
end)
sell.Name = "Sell"
sell.LayoutOrder = 9

local function myHabitats(): { Model }
	local result: { Model } = {}
	local world = Workspace:FindFirstChild("ZooWorld")
	local folder = world and world:FindFirstChild("Zoo_" .. player.UserId)
	if folder then
		for _, child in folder:GetChildren() do
			if child:GetAttribute("HabitatId") then
				table.insert(result, child :: Model)
			end
		end
	end
	return result
end

ProximityPromptService.PromptTriggered:Connect(function(prompt)
	local model = prompt:FindFirstAncestorOfClass("Model")
	if model and model:GetAttribute("HabitatId") then
		Placement.stop()
		selected = model
		panel.Visible = true
	end
end)

local function refreshPanel()
	if not selected then
		return
	end
	if not selected.Parent then
		closePanel()
		return
	end
	title.Text = selected:GetAttribute("DisplayName")
	for attribute, entry in bars do
		local value = selected:GetAttribute(attribute) :: number? or 0
		entry.fill.Size = UDim2.fromScale(value / 100, 1)
		entry.label.Text = `{entry.text} {value}%`
	end

	local counts: { [string]: number } = {}
	for _, child in selected:GetChildren() do
		local id = child:GetAttribute("Species") :: string?
		if id then
			counts[id] = (counts[id] or 0) + 1
		end
	end
	local parts: { string } = {}
	for _, species in Config.Species do
		if counts[species.id] then
			table.insert(parts, `{species.icon} {species.name} x{counts[species.id]}`)
		end
	end
	list.Text = if #parts > 0 then table.concat(parts, "\n") else "Sin animales. Compra uno aquí abajo."
end

local function nextHint(habitats: { Model }): string
	if player:GetAttribute("PlotIndex") == 0 then
		return "No quedan parcelas libres en este servidor. Puedes pasear y mirar."
	end
	if placing then
		local reason = Placement.getReason()
		if reason then
			return reason
		end
		if UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse then
			return "Haz clic para colocarlo. Pulsa X para cancelar."
		end
		return "Apunta con la cámara y pulsa Colocar."
	end
	if #habitats == 0 then
		return "1. Elige un hábitat abajo y colócalo en tu parcela."
	end
	if (player:GetAttribute("ZooAnimals") or 0) == 0 then
		return "2. Acércate al cartel del hábitat, pulsa Gestionar y compra un animal."
	end
	for _, habitat in habitats do
		if (habitat:GetAttribute("Animals") or 0) :: number > 0 then
			if habitat:GetAttribute("Food") == 0 or habitat:GetAttribute("Water") == 0 then
				return "3. Hay un hábitat sin comida o sin agua. Rellénalo desde su cartel."
			end
			if (habitat:GetAttribute("Space") :: number) < 80 then
				return "Hay un hábitat con poco espacio para sus animales."
			end
		end
	end
	return "¡Va bien! Los visitantes pagan más cuanto mejor están los animales."
end

gui.Parent = player:WaitForChild("PlayerGui")

-- Al aparecer, la cámara mira hacia dentro de la parcela
local function faceZoo(character: Model)
	character:WaitForChild("HumanoidRootPart", 10)
	task.wait(0.3)
	local plotCFrame = player:GetAttribute("PlotCFrame") :: CFrame?
	local camera = Workspace.CurrentCamera
	if plotCFrame and camera then
		local front = -Config.PlotSize / 2
		camera.CFrame = CFrame.lookAt(plotCFrame * Vector3.new(0, 11, front - 8), plotCFrame * Vector3.new(0, 0, front + 22))
	end
end
player.CharacterAdded:Connect(faceZoo)
if player.Character then
	task.spawn(faceZoo, player.Character)
end

while true do
	local stats = player:FindFirstChild("leaderstats")
	local money = stats and stats:FindFirstChild("Dinero") :: IntValue?
	local habitats = myHabitats()
	for _, habitat in habitats do
		local prompt = habitat:FindFirstChildWhichIsA("ProximityPrompt", true)
		if prompt then
			prompt.Enabled = true
		end
	end
	top.Text = `💰 ${if money then money.Value else 0}    ❤️ {player:GetAttribute("ZooWelfare") or 0}%    🐾 {player:GetAttribute("ZooAnimals") or 0}    🚶 {player:GetAttribute("ZooVisitors") or 0}`
	hint.Text = nextHint(habitats)
	refreshPanel()
	task.wait(0.2)
end

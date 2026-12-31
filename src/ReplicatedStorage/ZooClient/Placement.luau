--!strict
-- Vista previa para colocar un hábitat. Con ratón sigue al cursor;
-- en móvil y mando apunta al centro de la pantalla.

local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local Config = require(ReplicatedStorage.ZooShared.Config)
local Rules = require(ReplicatedStorage.ZooShared.Rules)

local player = Players.LocalPlayer

local Placement = {}

local GOOD, BAD = Color3.fromRGB(90, 210, 110), Color3.fromRGB(225, 80, 70)

local def: Config.Habitat? = nil
local ghost: Part? = nil
local x, z = 0, 0
local reason: string? = nil
local onConfirm: ((Config.Habitat, number, number) -> ())? = nil
local onChanged: ((boolean) -> ())? = nil

-- Contexto de controles: solo está activo mientras se coloca algo
local context = Instance.new("InputContext")
context.Name = "BuildContext"
context.Enabled = false

local function action(name: string, keys: { Enum.KeyCode }): InputAction
	local inputAction = Instance.new("InputAction")
	inputAction.Name = name
	for _, keyCode in keys do
		local binding = Instance.new("InputBinding")
		binding.KeyCode = keyCode
		binding.Parent = inputAction
	end
	inputAction.Parent = context
	return inputAction
end

local place = action("Place", { Enum.KeyCode.MouseLeftButton, Enum.KeyCode.ButtonR2 })
local cancel = action("Cancel", { Enum.KeyCode.X, Enum.KeyCode.ButtonB })
context.Parent = ReplicatedStorage

local function usingMouse(): boolean
	return UserInputService.PreferredInput == Enum.PreferredInput.KeyboardAndMouse
end

local function pointer(): Vector2
	if usingMouse() then
		return UserInputService:GetMouseLocation()
	end
	return (Workspace.CurrentCamera :: Camera).ViewportSize / 2
end

local function overButton(): boolean
	if not usingMouse() then
		return false
	end
	local inset = GuiService:GetGuiInset()
	local at = UserInputService:GetMouseLocation() - inset
	for _, gui in (player :: any).PlayerGui:GetGuiObjectsAtPosition(at.X, at.Y) do
		if gui:IsA("GuiButton") then
			return true
		end
	end
	return false
end

local function placedHabitats(): { Rules.Placed }
	local placed: { Rules.Placed } = {}
	local world = Workspace:FindFirstChild("ZooWorld")
	local folder = world and world:FindFirstChild("Zoo_" .. player.UserId)
	if folder then
		for _, model in folder:GetChildren() do
			if model:GetAttribute("HabitatId") then
				table.insert(placed, {
					x = model:GetAttribute("X") :: number,
					z = model:GetAttribute("Z") :: number,
					size = model:GetAttribute("Size") :: number,
				})
			end
		end
	end
	return placed
end

local function update()
	local plotCFrame = player:GetAttribute("PlotCFrame") :: CFrame?
	local camera = Workspace.CurrentCamera
	if not def or not ghost or not plotCFrame or not camera then
		return
	end
	local at = pointer()
	local ray = camera:ViewportPointToRay(at.X, at.Y)
	if ray.Direction.Y < -0.01 then
		local hit = ray.Origin + ray.Direction * (-ray.Origin.Y / ray.Direction.Y)
		local offset = plotCFrame:PointToObjectSpace(hit)
		x, z = Rules.snap(offset.X), Rules.snap(offset.Z)
	end
	local allowed
	allowed, reason = Rules.canPlace(x, z, def.size, placedHabitats())
	ghost.Color = if allowed then GOOD else BAD
	ghost.CFrame = plotCFrame * CFrame.new(x, 0.5, z)
end

function Placement.stop()
	if not def then
		return
	end
	def = nil
	context.Enabled = false
	if ghost then
		ghost:Destroy()
		ghost = nil
	end
	if onChanged then
		onChanged(false)
	end
end

function Placement.begin(newDef: Config.Habitat)
	Placement.stop()
	def = newDef
	local part = Instance.new("Part")
	part.Name = "HabitatPreview"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.Transparency = 0.4
	part.Size = Vector3.new(newDef.size, 0.4, newDef.size)
	ghost = part
	update()
	part.Parent = Workspace
	context.Enabled = true
	if onChanged then
		onChanged(true)
	end
end

function Placement.confirm()
	if def and onConfirm then
		onConfirm(def, x, z)
	end
end

function Placement.getReason(): string?
	return reason
end

function Placement.start(confirmCallback: (Config.Habitat, number, number) -> (), changedCallback: (boolean) -> ())
	onConfirm = confirmCallback
	onChanged = changedCallback
	RunService.PreRender:Connect(update)
	place.Pressed:Connect(function()
		if not overButton() then
			Placement.confirm()
		end
	end)
	cancel.Pressed:Connect(Placement.stop)
end

return Placement

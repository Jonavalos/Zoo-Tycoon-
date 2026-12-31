--!strict
-- Piezas de interfaz compartidas.

local Workspace = game:GetService("Workspace")

local Ui = {}

Ui.DARK = Color3.fromRGB(30, 41, 34)
Ui.GREEN = Color3.fromRGB(74, 140, 84)
Ui.RED = Color3.fromRGB(176, 72, 62)
Ui.CREAM = Color3.fromRGB(245, 240, 225)

function Ui.make(class: string, props: { [string]: any }, parent: Instance?): any
	local instance = Instance.new(class) :: any
	if instance:IsA("GuiObject") then
		instance.BorderSizePixel = 0
	end
	if instance:IsA("TextLabel") or instance:IsA("TextButton") then
		instance.Font = Enum.Font.GothamMedium
		instance.TextSize = 16
		instance.TextColor3 = Ui.CREAM
	end
	for key, value in props do
		instance[key] = value
	end
	instance.Parent = parent
	return instance
end

function Ui.round(target: Instance, radius: number)
	Ui.make("UICorner", { CornerRadius = UDim.new(0, radius) }, target)
end

function Ui.button(parent: Instance, text: string, size: UDim2, color: Color3, callback: () -> ()): any
	local b = Ui.make("TextButton", { Text = text, Size = size, BackgroundColor3 = color, TextWrapped = true }, parent)
	Ui.round(b, 8)
	b.Activated:Connect(callback)
	return b
end

-- Ajusta la interfaz al tamaño de la pantalla
function Ui.autoScale(gui: Instance)
	local scale = Ui.make("UIScale", {}, gui)
	local camera = Workspace.CurrentCamera :: Camera
	local function rescale()
		local size = camera.ViewportSize
		scale.Scale = math.clamp(math.min(size.X / 820, size.Y / 620), 0.55, 1.2)
	end
	rescale()
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(rescale)
end

return Ui

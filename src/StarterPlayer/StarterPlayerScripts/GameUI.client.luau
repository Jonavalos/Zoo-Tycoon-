local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS:WaitForChild("Shared"):WaitForChild("Config"))
local player = Players.LocalPlayer

local gui = Instance.new("ScreenGui") gui.Name = "GameUI" gui.ResetOnSpawn = false gui.Parent = player:WaitForChild("PlayerGui")
local panel = Instance.new("Frame") panel.Name = "Panel" panel.BackgroundTransparency = 1
panel.AnchorPoint = Vector2.new(0.5, 0) panel.Position = UDim2.new(0.5, 0, 0, 8) panel.Size = UDim2.new(0.92, 0, 0, 180) panel.Parent = gui
local limit = Instance.new("UISizeConstraint") limit.MaxSize = Vector2.new(340, 180) limit.Parent = panel
local layout = Instance.new("UIListLayout") layout.Padding = UDim.new(0, 4) layout.SortOrder = Enum.SortOrder.LayoutOrder layout.Parent = panel

local function label(name, order, color)
	local t = Instance.new("TextLabel") t.Name = name t.LayoutOrder = order t.Size = UDim2.new(1, 0, 0, 30)
	t.BackgroundColor3 = Color3.fromRGB(30, 40, 55) t.BackgroundTransparency = 0.25
	t.TextColor3 = color t.Font = Enum.Font.FredokaOne t.TextScaled = true t.Parent = panel
	Instance.new("UICorner").Parent = t
	return t
end
local coins = label("Coins", 1, Color3.fromRGB(255, 220, 70))
local carry = label("Carry", 2, Color3.fromRGB(150, 240, 220))
local units = label("Units", 3, Color3.new(1, 1, 1))
local egg = label("Egg", 4, Color3.fromRGB(220, 190, 255))
local toast = label("Toast", 5, Color3.new(1, 1, 1))
toast.Visible = false

local odds = {}
for _, o in Config.EggOutcomes do table.insert(odds, o.value .. "/drop " .. o.chance .. "%") end
local oddsText = table.concat(odds, ", ")

local world = workspace:WaitForChild("World")
local eggPart = world:WaitForChild("Hub"):WaitForChild("EggStore"):WaitForChild("BuyPrompt")
local shopPart = world.Hub:WaitForChild("ExplorerShop"):WaitForChild("ShopPrompt")

local function refresh()
	local get = function(n) return player:GetAttribute(n) or 0 end
	coins.Text = "Coins: " .. get("Coins")
	carry.Text = "Berries: " .. get("Carry") .. "/" .. Config.CarryLimit
	units.Text = "Aggys: " .. get("Units") .. "/" .. Config.MaxUnits .. "  (" .. tostring(player:GetAttribute("Habitat") or "...") .. ")"
	egg.Text = "Egg: " .. get("EggPrice") .. " coins"
	local ep = eggPart:FindFirstChildOfClass("ProximityPrompt")
	if ep then ep.ActionText = "Hatch: " .. get("EggPrice") .. " coins" ep.ObjectText = oddsText end
	local sp = shopPart:FindFirstChildOfClass("ProximityPrompt")
	if sp then sp.ActionText = "Buy: " .. get("UnitPrice") .. " coins" sp.ObjectText = "Aggy, 1/drop" end
end
player.AttributeChanged:Connect(refresh)
eggPart.ChildAdded:Connect(refresh)
shopPart.ChildAdded:Connect(refresh)
refresh()

local token = 0
RS.Shared.Notify.OnClientEvent:Connect(function(message)
	token += 1
	local mine = token
	toast.Text = message toast.Visible = true
	task.delay(3, function() if token == mine then toast.Visible = false end end)
end)

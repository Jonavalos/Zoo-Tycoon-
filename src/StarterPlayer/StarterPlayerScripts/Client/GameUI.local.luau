local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Action = Shared:WaitForChild("Action")
local player = Players.LocalPlayer
local white = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui") gui.Name = "GameUI" gui.ResetOnSpawn = false gui.Parent = player:WaitForChild("PlayerGui")
local panel = Instance.new("Frame") panel.Name = "Panel" panel.BackgroundTransparency = 1
panel.AnchorPoint = Vector2.new(0.5, 0) panel.Position = UDim2.new(0.5, 0, 0, 8) panel.Size = UDim2.new(0.92, 0, 0, 220) panel.Parent = gui
local limit = Instance.new("UISizeConstraint") limit.MaxSize = Vector2.new(400, 220) limit.Parent = panel
local layout = Instance.new("UIListLayout") layout.Padding = UDim.new(0, 4) layout.SortOrder = Enum.SortOrder.LayoutOrder layout.Parent = panel

local function row(order, height)
	local f = Instance.new("Frame") f.Name = "Row" .. order f.LayoutOrder = order f.Size = UDim2.new(1, 0, 0, height)
	f.BackgroundTransparency = 1 f.Parent = panel
	local l = Instance.new("UIListLayout") l.FillDirection = Enum.FillDirection.Horizontal l.Padding = UDim.new(0, 4)
	l.SortOrder = Enum.SortOrder.LayoutOrder l.Parent = f
	return f
end
local function text(class, name, order, parent, size, color)
	local t = Instance.new(class) t.Name = name t.LayoutOrder = order t.Size = size
	t.BackgroundColor3 = Color3.fromRGB(30, 40, 55) t.BackgroundTransparency = 0.25
	t.TextColor3 = color t.Font = Enum.Font.FredokaOne t.TextScaled = true t.Parent = parent
	Instance.new("UICorner").Parent = t
	local pad = Instance.new("UIPadding") pad.PaddingLeft = UDim.new(0, 6) pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingTop = UDim.new(0, 3) pad.PaddingBottom = UDim.new(0, 3) pad.Parent = t
	return t
end
local half = UDim2.new(0.5, -2, 1, 0)
local stats1, stats2, buttons = row(1, 28), row(2, 28), row(3, 44)
local coins = text("TextLabel", "Coins", 1, stats1, half, Color3.fromRGB(255, 220, 70))
local carry = text("TextLabel", "Carry", 2, stats1, half, Color3.fromRGB(150, 240, 220))
local units = text("TextLabel", "Units", 1, stats2, half, white)
local bonus = text("TextLabel", "Bonus", 2, stats2, half, Color3.fromRGB(220, 190, 255))
local mergeButton = text("TextButton", "Merge", 1, buttons, half, white)
local combineButton = text("TextButton", "Combine", 2, buttons, half, white)
local toast = text("TextLabel", "Toast", 4, panel, UDim2.new(1, 0, 0, 30), white)
toast.Visible = false

-- egg odds, shown while the egg prompt is on screen
local odds = Instance.new("Frame") odds.Name = "Odds" odds.LayoutOrder = 5 odds.Size = UDim2.new(1, 0, 0, 62)
odds.BackgroundTransparency = 1 odds.Visible = false odds.Parent = panel
local grid = Instance.new("UIGridLayout") grid.CellSize = UDim2.new(1 / 3, -3, 0, 29) grid.CellPadding = UDim2.fromOffset(4, 4)
grid.SortOrder = Enum.SortOrder.LayoutOrder grid.Parent = odds
for tier, rarity in Config.Rarities do
	text("TextLabel", rarity.name, tier, odds, UDim2.new(), rarity.color).Text = rarity.name .. " " .. rarity.chance .. "%"
end

local hub = workspace:WaitForChild("World"):WaitForChild("Hub")
local eggPrompt = hub:WaitForChild("EggStore"):WaitForChild("BuyPrompt"):WaitForChild("eggPrompt")
local shopPrompt = hub:WaitForChild("ExplorerShop"):WaitForChild("ShopPrompt"):WaitForChild("unitPrompt")
eggPrompt.PromptShown:Connect(function() odds.Visible = true end)
eggPrompt.PromptHidden:Connect(function() odds.Visible = false end)

local active, idle, danger = Color3.fromRGB(40, 150, 90), Color3.fromRGB(70, 75, 85), Color3.fromRGB(200, 80, 60)
local confirming = false
local function canCombine()
	local cost = player:GetAttribute("CombineCost")
	return cost ~= nil and (player:GetAttribute("Coins") or 0) >= cost
end
local function refresh()
	local get = function(n) return player:GetAttribute(n) or 0 end
	coins.Text = "Coins: " .. get("Coins")
	carry.Text = "Berries: " .. get("Carry") .. "/" .. Config.CarryLimit
	units.Text = "Aggys: " .. get("Units") .. "/" .. Config.MaxUnits .. " (" .. tostring(player:GetAttribute("Habitat") or "...") .. ")"
	bonus.Text = "Sales: x" .. (player:GetAttribute("Multiplier") or 1)
	local merging = Config.Rarities[get("MergeTier")]
	mergeButton.Text = if merging then "Merge " .. Config.MergeCount .. " " .. merging.name else "Merge: need " .. Config.MergeCount .. " alike"
	mergeButton.BackgroundColor3 = if merging then active else idle
	local ready = canCombine()
	if not ready then confirming = false end
	combineButton.Text = if confirming then "Reset coins and Aggys? Tap again"
		else "Combine x" .. get("NextMultiplier") .. ": " .. get("CombineCost") .. " coins"
	combineButton.BackgroundColor3 = if confirming then danger elseif ready then active else idle
	eggPrompt.ActionText = "Hatch: " .. get("EggPrice") .. " coins"
	shopPrompt.ActionText = "Buy: " .. get("UnitPrice") .. " coins"
	shopPrompt.ObjectText = Config.Rarities[Config.ShopTier].name .. " Aggy"
end
player.AttributeChanged:Connect(refresh)
refresh()

mergeButton.Activated:Connect(function() Action:FireServer("merge") end)
local confirmToken = 0
combineButton.Activated:Connect(function()
	-- Combine cannot be undone, so it takes a second tap
	if confirming or not canCombine() then
		confirming = false
		Action:FireServer("combine")
	else
		confirming = true
		confirmToken += 1
		local mine = confirmToken
		task.delay(4, function() if confirmToken == mine then confirming = false refresh() end end)
	end
	refresh()
end)

local token = 0
Shared:WaitForChild("Notify").OnClientEvent:Connect(function(message)
	token += 1
	local mine = token
	toast.Text = message toast.Visible = true
	task.delay(3, function() if token == mine then toast.Visible = false end end)
end)

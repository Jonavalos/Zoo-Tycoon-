local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Action = Shared:WaitForChild("Action")
local player = Players.LocalPlayer
local white = Color3.new(1, 1, 1)

local gui = Instance.new("ScreenGui") gui.Name = "GameUI" gui.ResetOnSpawn = false gui.Parent = player:WaitForChild("PlayerGui")
local function text(class, name, order, parent, size, color)
	local t = Instance.new(class) t.Name = name t.LayoutOrder = order t.Size = size
	t.BackgroundColor3 = Color3.fromRGB(30, 40, 55) t.BackgroundTransparency = 0.25
	t.TextColor3 = color t.Font = Enum.Font.FredokaOne t.TextScaled = true t.Parent = parent
	Instance.new("UICorner").Parent = t
	local pad = Instance.new("UIPadding") pad.PaddingLeft = UDim.new(0, 6) pad.PaddingRight = UDim.new(0, 6)
	pad.PaddingTop = UDim.new(0, 3) pad.PaddingBottom = UDim.new(0, 3) pad.Parent = t
	return t
end
-- The HUD stays on the edges and away from the touch controls: the thumbstick
-- (bottom left) and the jump button (bottom right). Widths fit a 320 px phone.
local function edge(class, name, anchor, position, height, color, width)
	local t = text(class, name, 1, gui, UDim2.new(0.31, 0, 0, height), color)
	t.AnchorPoint = anchor t.Position = position
	local widest = Instance.new("UISizeConstraint") widest.MaxSize = Vector2.new(width or 150, height) widest.Parent = t
	return t
end
local left, top, right = Vector2.zero, Vector2.new(0.5, 0), Vector2.new(1, 0.5)
local coins = edge("TextLabel", "Coins", left, UDim2.fromOffset(8, 6), 28, Color3.fromRGB(255, 220, 70))
local carry = edge("TextLabel", "Carry", left, UDim2.fromOffset(8, 38), 28, Color3.fromRGB(150, 240, 220))
local units = edge("TextLabel", "Units", left, UDim2.fromOffset(8, 70), 28, white)
local restock = edge("TextLabel", "Restock", top, UDim2.new(0.5, 0, 0, 6), 28, Color3.fromRGB(255, 190, 120))
local islandButton = edge("TextButton", "Islands", right, UDim2.new(1, -8, 0.5, -20), 44, Color3.fromRGB(150, 220, 255), 110)
-- messages have their own layer, so the shop window never hides them
local toastGui = Instance.new("ScreenGui") toastGui.Name = "ToastUI" toastGui.ResetOnSpawn = false toastGui.DisplayOrder = 3 toastGui.Parent = player.PlayerGui
local toast = text("TextLabel", "Toast", 1, toastGui, UDim2.new(0.92, 0, 0, 34), white)
toast.BackgroundTransparency = 0
local toastLimit = Instance.new("UISizeConstraint") toastLimit.MaxSize = Vector2.new(320, 34) toastLimit.Parent = toast
toast.Visible = false

-- egg odds, shown while the egg prompt is on screen
local odds = Instance.new("Frame") odds.Name = "Odds" odds.AnchorPoint = top odds.Size = UDim2.new(0.92, 0, 0, 62)
odds.BackgroundTransparency = 1 odds.Visible = false odds.Parent = gui
local oddsLimit = Instance.new("UISizeConstraint") oddsLimit.MaxSize = Vector2.new(320, 62) oddsLimit.Parent = odds
local grid = Instance.new("UIGridLayout") grid.CellSize = UDim2.new(1 / 3, -3, 0, 29) grid.CellPadding = UDim2.fromOffset(4, 4)
grid.SortOrder = Enum.SortOrder.LayoutOrder grid.Parent = odds
for tier, rarity in Config.Rarities do
	text("TextLabel", rarity.name, tier, odds, UDim2.new(), rarity.color).Text = rarity.name .. " " .. rarity.chance .. "%"
end

local hub = workspace:WaitForChild("World"):WaitForChild("Hub")
local eggPrompt = hub:WaitForChild("EggStore"):WaitForChild("BuyPrompt"):WaitForChild("eggPrompt")
local shopPart = hub:WaitForChild("ExplorerShop"):WaitForChild("ShopPrompt")
local shopPrompt = shopPart:WaitForChild("shopPrompt")
eggPrompt.PromptShown:Connect(function() odds.Visible = true end)
eggPrompt.PromptHidden:Connect(function() odds.Visible = false end)

-- "1234567" -> "1,234,567"
local function commas(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local active, idle, danger = Color3.fromRGB(40, 150, 90), Color3.fromRGB(70, 75, 85), Color3.fromRGB(200, 80, 60)
local function refresh()
	local get = function(n) return player:GetAttribute(n) or 0 end
	coins.Text = "💰 " .. commas(get("Coins"))
	carry.Text = "🍒 " .. get("Carry") .. "/" .. Config.CarryLimit
	units.Text = "🐾 " .. get("Units") .. " animals"
end
player.AttributeChanged:Connect(refresh)
refresh()

-- island menu: shown on joining and from the Islands button
local menu = Instance.new("Frame") menu.Name = "IslandMenu" menu.AnchorPoint = Vector2.new(0.5, 0.5)
menu.Position = UDim2.fromScale(0.5, 0.5) menu.Size = UDim2.new(0.9, 0, 0, 0) menu.AutomaticSize = Enum.AutomaticSize.Y
menu.BackgroundColor3 = Color3.fromRGB(20, 28, 42) menu.BackgroundTransparency = 0.05 menu.ZIndex = 5 menu.Active = true menu.Parent = gui
Instance.new("UICorner").Parent = menu
local menuLimit = Instance.new("UISizeConstraint") menuLimit.MaxSize = Vector2.new(380, math.huge) menuLimit.Parent = menu
local menuPad = Instance.new("UIPadding") menuPad.PaddingLeft = UDim.new(0, 10) menuPad.PaddingRight = UDim.new(0, 10)
menuPad.PaddingTop = UDim.new(0, 8) menuPad.PaddingBottom = UDim.new(0, 10) menuPad.Parent = menu
local menuLayout = Instance.new("UIListLayout") menuLayout.Padding = UDim.new(0, 6) menuLayout.SortOrder = Enum.SortOrder.LayoutOrder menuLayout.Parent = menu
local title = text("TextLabel", "Title", 1, menu, UDim2.new(1, 0, 0, 34), white)
title.BackgroundTransparency = 1 title.Text = "Loading your islands..."
local warning = text("TextLabel", "Warning", 2, menu, UDim2.new(1, 0, 0, 36), white)
warning.BackgroundColor3 = danger warning.Visible = false
local cards = {}
for slot = 1, Config.SaveSlots do
	local card = text("TextButton", "Slot" .. slot, 2 + slot, menu, UDim2.new(1, 0, 0, 50), white)
	card.BackgroundTransparency = 0 card.Visible = false
	card.Activated:Connect(function()
		if player:GetAttribute("Slot") == slot then menu.Visible = false else Action:FireServer("select", slot) end
	end)
	cards[slot] = card
end
local close = text("TextButton", "Close", 10 + Config.SaveSlots, menu, UDim2.new(1, 0, 0, 32), white)
close.BackgroundColor3 = idle close.Text = "Close" close.Visible = false
close.Activated:Connect(function() menu.Visible = false end)
for _, item in menu:GetChildren() do
	if item:IsA("GuiObject") then item.ZIndex = 6 end
end

local function showSlot()
	local slot = player:GetAttribute("Slot")
	for _, item in { coins, carry, units, restock, islandButton } do item.Visible = slot ~= nil end
	islandButton.Text = "🏝️ Island " .. tostring(slot)
	if slot then menu.Visible = false refresh() end
end
player:GetAttributeChangedSignal("Slot"):Connect(showSlot)
showSlot()
islandButton.Activated:Connect(function()
	if menu.Visible then menu.Visible = false else Action:FireServer("menu") end
end)
Shared:WaitForChild("Slots").OnClientEvent:Connect(function(list, last, message)
	local current = player:GetAttribute("Slot")
	title.Text = "Choose your island"
	warning.Visible = message ~= nil warning.Text = message or ""
	for slot, card in cards do
		local data = list[slot]
		local note = if slot == current then " (playing)" elseif data and slot == last then " (last played)" else ""
		card.Text = "Island " .. slot .. note .. "\n" .. (if data
			then commas(data.coins) .. " coins, " .. data.units .. " animals"
			else "Empty: start a new island")
		card.BackgroundColor3 = if slot == (current or (data and last)) then active elseif data then Color3.fromRGB(45, 95, 150) else idle
		card.Visible = true
	end
	close.Visible = current ~= nil
	menu.Visible = true
end)

-- Explorer Shop: every animal with its photo, price and stock
local shopGui = Instance.new("ScreenGui") shopGui.Name = "ShopUI" shopGui.ResetOnSpawn = false shopGui.DisplayOrder = 2
shopGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling shopGui.Enabled = false shopGui.Parent = player.PlayerGui
local window = Instance.new("Frame") window.Name = "Window" window.AnchorPoint = Vector2.new(0.5, 0.5) window.Position = UDim2.fromScale(0.5, 0.5)
window.Size = UDim2.fromScale(0.94, 0.94) window.BackgroundColor3 = Color3.fromRGB(20, 28, 42) window.Active = true window.Parent = shopGui
Instance.new("UICorner").Parent = window
local windowLimit = Instance.new("UISizeConstraint") windowLimit.MaxSize = Vector2.new(480, 520) windowLimit.Parent = window
local shopTitle = text("TextLabel", "Title", 1, window, UDim2.new(0.5, -30, 0, 34), white)
shopTitle.Position = UDim2.fromOffset(6, 6) shopTitle.BackgroundTransparency = 1 shopTitle.Text = "Explorer Shop"
local shopTimer = text("TextLabel", "Timer", 2, window, UDim2.new(0.5, -26, 0, 34), Color3.fromRGB(255, 190, 120))
shopTimer.Position = UDim2.new(0.5, -20, 0, 6)
local shopClose = text("TextButton", "Close", 3, window, UDim2.fromOffset(36, 34), white)
shopClose.AnchorPoint = Vector2.new(1, 0) shopClose.Position = UDim2.new(1, -6, 0, 6) shopClose.BackgroundColor3 = danger shopClose.Text = "X"
shopClose.Activated:Connect(function() shopGui.Enabled = false end)
local list = Instance.new("ScrollingFrame") list.Name = "List" list.Position = UDim2.fromOffset(6, 46) list.Size = UDim2.new(1, -12, 1, -52)
list.BackgroundTransparency = 1 list.BorderSizePixel = 0 list.ScrollBarThickness = 6 list.CanvasSize = UDim2.new()
list.AutomaticCanvasSize = Enum.AutomaticSize.Y list.ScrollingDirection = Enum.ScrollingDirection.Y list.Parent = window
local listLayout = Instance.new("UIListLayout") listLayout.Padding = UDim.new(0, 5) listLayout.SortOrder = Enum.SortOrder.LayoutOrder listLayout.Parent = list

-- The photo is the animal's own model, so it follows any change to the model.
local function photo(name, parent)
	local view = Instance.new("ViewportFrame") view.Name = "Photo" view.Size = UDim2.fromOffset(68, 68) view.Position = UDim2.fromOffset(4, 4)
	view.BackgroundColor3 = Color3.fromRGB(130, 190, 215) view.Ambient = Color3.fromRGB(190, 190, 190)
	view.LightColor = white view.LightDirection = Vector3.new(0.5, -1, 0.8)
	Instance.new("UICorner").Parent = view
	local model = Shared.Parent:WaitForChild("Animals"):WaitForChild(name):Clone() model:PivotTo(CFrame.new()) model.Parent = view
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera") camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(-0.7, 0.35, -1).Unit * size.Magnitude * 1.75, box.Position)
	camera.Parent = view view.CurrentCamera = camera view.Parent = parent
	return view
end
local function short(n)
	return if n >= 1000 then (tostring(n / 1000) .. "K") else tostring(n)
end

local stock, restockAt = {}, nil
local entries = {}
for order, animal in Config.Animals do
	local rarity = Config.Rarities[animal.rarity]
	local card = Instance.new("Frame") card.Name = animal.name card.Size = UDim2.new(1, -10, 0, 76)
	card.BackgroundColor3 = Color3.fromRGB(38, 50, 70) card.Parent = list
	Instance.new("UICorner").Parent = card
	local function label(name, y, height, color)
		local l = text("TextLabel", name, 1, card, UDim2.new(1, -196, 0, height), color)
		l.Position = UDim2.fromOffset(76, y) l.BackgroundTransparency = 1 l.TextXAlignment = Enum.TextXAlignment.Left
		return l
	end
	label("AnimalName", 4, 28, white).Text = animal.name
	label("Rarity", 30, 22, rarity.color).Text = rarity.name
	label("Habitat", 50, 22, Color3.fromRGB(190, 200, 215)).Text = animal.habitat
	local left = text("TextLabel", "Stock", 1, card, UDim2.fromOffset(112, 28), white)
	left.Position = UDim2.new(1, -118, 0, 6) left.BackgroundTransparency = 1
	local buy = text("TextButton", "Buy", 1, card, UDim2.fromOffset(112, 34), white)
	buy.Position = UDim2.new(1, -118, 0, 36) buy.BackgroundTransparency = 0
	buy.Activated:Connect(function() Action:FireServer("buy", animal.name) end)
	entries[animal.name] = { card = card, photo = photo(animal.name, card), left = left, buy = buy, order = order, price = rarity.price }
end
local function showStock()
	for name, entry in entries do
		local amount = stock[name] or 0
		local available = amount > 0
		entry.card.LayoutOrder = if available then entry.order else entry.order + 1000 -- in stock first
		entry.card.BackgroundTransparency = if available then 0 else 0.5
		entry.photo.ImageColor3 = if available then white else Color3.fromRGB(90, 90, 100)
		entry.left.Text = if available then "In stock: " .. amount else "Out of stock"
		entry.left.TextColor3 = if available then Color3.fromRGB(120, 235, 140) else Color3.fromRGB(240, 120, 110)
		entry.buy.Text = short(entry.price) .. " coins"
		entry.buy.BackgroundColor3 = if available and (player:GetAttribute("Coins") or 0) >= entry.price then active else idle
	end
end
showStock()
player:GetAttributeChangedSignal("Coins"):Connect(showStock)
Shared:WaitForChild("Shop").OnClientEvent:Connect(function(newStock, newRestockAt)
	stock, restockAt = newStock, newRestockAt
	showStock()
end)
shopPrompt.Triggered:Connect(function()
	if not player:GetAttribute("Slot") then return end
	list.CanvasPosition = Vector2.zero
	shopGui.Enabled = true
end)
task.spawn(function()
	while true do
		if restockAt then
			local seconds = math.max(0, math.ceil(restockAt - workspace:GetServerTimeNow()))
			local clock = string.format("%d:%02d", seconds // 60, seconds % 60)
			restock.Text = "🛒 " .. clock
			shopTimer.Text = "New stock: " .. clock
		end
		-- walking away closes the shop
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if shopGui.Enabled and (not root or (root.Position - shopPart.Position).Magnitude > Config.ShopRange) then shopGui.Enabled = false end
		task.wait(0.25)
	end
end)

-- Messages and egg odds go under the top edge, below the left column on narrow
-- screens. With the shop open, messages move to the bottom to leave its list free.
local function placeMessages()
	local y = if gui.AbsoluteSize.X < 640 then 104 else 40
	local shopping = shopGui.Enabled
	toast.AnchorPoint = Vector2.new(0.5, if shopping then 1 else 0)
	toast.Position = if shopping then UDim2.new(0.5, 0, 1, -14) else UDim2.new(0.5, 0, 0, y)
	odds.Position = UDim2.new(0.5, 0, 0, y + 40)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeMessages)
shopGui:GetPropertyChangedSignal("Enabled"):Connect(placeMessages)
placeMessages()

local token = 0
Shared:WaitForChild("Notify").OnClientEvent:Connect(function(message)
	token += 1
	local mine = token
	toast.Text = message toast.Visible = true
	task.delay(3, function() if token == mine then toast.Visible = false end end)
end)

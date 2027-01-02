local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Shared = RS:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Action = Shared:WaitForChild("Action")
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local inStudio = game:GetService("RunService"):IsStudio()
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
local coins = edge("TextLabel", "Coins", left, UDim2.fromOffset(8, 6), 24, Color3.fromRGB(255, 220, 70))
local tickets = edge("TextLabel", "Tickets", left, UDim2.fromOffset(8, 33), 24, Color3.fromRGB(255, 170, 210))
local carry = edge("TextLabel", "Carry", left, UDim2.fromOffset(8, 60), 24, Color3.fromRGB(150, 240, 220))
local units = edge("TextLabel", "Units", left, UDim2.fromOffset(8, 87), 24, white) -- animals and visitors
local restock = edge("TextLabel", "Restock", top, UDim2.new(0.5, 0, 0, 6), 28, Color3.fromRGB(255, 190, 120))
local levelButton = edge("TextButton", "Level", top, UDim2.new(0.5, 0, 0, 37), 32, Color3.fromRGB(255, 225, 120), 190)
levelButton.UIPadding.PaddingBottom = UDim.new(0, 9)
local levelBar = Instance.new("Frame") levelBar.Name = "Bar" levelBar.Position = UDim2.new(0, 0, 1, 2) levelBar.Size = UDim2.new(1, 0, 0, 4)
levelBar.BackgroundColor3 = Color3.fromRGB(125, 130, 145) levelBar.BorderSizePixel = 0 levelBar.Parent = levelButton
local levelFill = Instance.new("Frame") levelFill.Name = "Fill" levelFill.BackgroundColor3 = Color3.fromRGB(255, 205, 70) levelFill.BorderSizePixel = 0 levelFill.Parent = levelBar
local islandButton = edge("TextButton", "Islands", right, UDim2.new(1, -8, 0.5, -20), 44, Color3.fromRGB(150, 220, 255), 110)
local bagButton = edge("TextButton", "Bag", right, UDim2.new(1, -8, 0.5, -70), 44, Color3.fromRGB(190, 240, 160), 110)
bagButton.Text = "🎒 Animals"
local upgradesButton = edge("TextButton", "Upgrades", Vector2.new(1, 0), UDim2.new(1, -8, 0, 6), 28, Color3.fromRGB(255, 225, 120), 110)
upgradesButton.Text = "⚡ Upgrades"
local giftsButton = edge("TextButton", "Gifts", Vector2.new(1, 0), UDim2.new(1, -8, 0, 37), 28, Color3.fromRGB(255, 170, 210), 110)
-- what can be bought with Robux, or tested in Studio
local function onSale(items)
	local list = {}
	for _, item in items do
		if item.id ~= 0 or inStudio then table.insert(list, item) end
	end
	return list
end
local passes, packs = onSale(Config.Passes), onSale(Config.CoinPacks)
-- messages have their own layer, so the shop window never hides them
local toastGui = Instance.new("ScreenGui") toastGui.Name = "ToastUI" toastGui.ResetOnSpawn = false toastGui.DisplayOrder = 3 toastGui.Parent = player.PlayerGui
local toast = text("TextLabel", "Toast", 1, toastGui, UDim2.new(0.92, 0, 0, 34), white)
toast.BackgroundTransparency = 0
local toastLimit = Instance.new("UISizeConstraint") toastLimit.MaxSize = Vector2.new(320, 34) toastLimit.Parent = toast
toast.Visible = false
-- a new zoo level has its own message, so it does not hide what caused it
local levelUp = text("TextLabel", "LevelUp", 1, toastGui, UDim2.new(0.92, 0, 0, 64), Color3.fromRGB(60, 45, 0))
levelUp.Visible = false
levelUp.BackgroundColor3 = Color3.fromRGB(255, 215, 90) levelUp.BackgroundTransparency = 0
local levelUpLimit = Instance.new("UISizeConstraint") levelUpLimit.MaxSize = Vector2.new(340, 64) levelUpLimit.Parent = levelUp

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
local marketPart = hub:WaitForChild("AnimalMarket"):WaitForChild("MarketPrompt")
local marketPrompt = marketPart:WaitForChild("marketPrompt")
local details = text("TextButton", "OddsDetails", 1, gui, UDim2.fromOffset(156, 26), white)
details.AnchorPoint = Vector2.new(1, 0) details.Visible = false details.Text = "Details: all odds"
eggPrompt.PromptShown:Connect(function() odds.Visible, details.Visible = true, true end)
eggPrompt.PromptHidden:Connect(function() odds.Visible, details.Visible = false, false end)

-- "1234567" -> "1,234,567"
local function commas(n)
	return (tostring(n):reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", ""))
end
local active, idle, danger = Color3.fromRGB(40, 150, 90), Color3.fromRGB(70, 75, 85), Color3.fromRGB(200, 80, 60)
local function refresh()
	local get = function(n) return player:GetAttribute(n) or 0 end
	coins.Text = "💰 " .. commas(get("Coins"))
	carry.Text = "🍒 " .. get("Carry") .. "/" .. (player:GetAttribute("CarryLimit") or Config.CarryLimit)
	units.Text = "🐾 " .. get("Units") .. "   👥 " .. get("Visitors")
	tickets.Text = "🎟️ " .. commas(get("Tickets"))
	local level, points = math.max(1, get("Level")), get("AnimalPoints") + get("DecorPoints")
	local from, goal = Config.Levels[level].points, Config.Levels[level + 1]
	levelButton.Text = "⭐ Level " .. level .. " · " .. (if goal then points .. "/" .. goal.points else "MAX")
	levelFill.Size = UDim2.fromScale(if goal then (points - from) / (goal.points - from) else 1, 1)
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
	for _, item in { coins, tickets, carry, units, restock, levelButton, giftsButton, islandButton, bagButton } do item.Visible = slot ~= nil end
	upgradesButton.Visible = slot ~= nil and (#passes > 0 or #packs > 0 and player:GetAttribute("CoinPacks") == true)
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

-- Only one window is open at a time.
local windows = {}
local function openWindow(screen)
	for _, other in windows do other.Enabled = other == screen end
end
-- A window with a title, a note, a close button and a scrolling list
local function makeWindow(name, noteName, noteColor)
	local screen = Instance.new("ScreenGui") screen.Name = name screen.ResetOnSpawn = false screen.DisplayOrder = 2
	screen.ZIndexBehavior = Enum.ZIndexBehavior.Sibling screen.Enabled = false screen.Parent = player.PlayerGui
	local window = Instance.new("Frame") window.Name = "Window" window.AnchorPoint = Vector2.new(0.5, 0.5) window.Position = UDim2.fromScale(0.5, 0.5)
	window.Size = UDim2.fromScale(0.94, 0.94) window.BackgroundColor3 = Color3.fromRGB(20, 28, 42) window.Active = true window.Parent = screen
	Instance.new("UICorner").Parent = window
	local windowLimit = Instance.new("UISizeConstraint") windowLimit.MaxSize = Vector2.new(480, 520) windowLimit.Parent = window
	local heading = text("TextLabel", "Title", 1, window, UDim2.new(0.5, -30, 0, 34), white)
	heading.Position = UDim2.fromOffset(6, 6) heading.BackgroundTransparency = 1
	local note = text("TextLabel", noteName, 2, window, UDim2.new(0.5, -26, 0, 34), noteColor)
	note.Position = UDim2.new(0.5, -20, 0, 6)
	local exit = text("TextButton", "Close", 3, window, UDim2.fromOffset(36, 34), white)
	exit.AnchorPoint = Vector2.new(1, 0) exit.Position = UDim2.new(1, -6, 0, 6) exit.BackgroundColor3 = danger exit.Text = "X"
	exit.Activated:Connect(function() screen.Enabled = false end)
	local list = Instance.new("ScrollingFrame") list.Name = "List" list.Position = UDim2.fromOffset(6, 46) list.Size = UDim2.new(1, -12, 1, -52)
	list.BackgroundTransparency = 1 list.BorderSizePixel = 0 list.ScrollBarThickness = 6 list.CanvasSize = UDim2.new()
	list.AutomaticCanvasSize = Enum.AutomaticSize.Y list.ScrollingDirection = Enum.ScrollingDirection.Y list.Parent = window
	local listLayout = Instance.new("UIListLayout") listLayout.Padding = UDim.new(0, 5) listLayout.SortOrder = Enum.SortOrder.LayoutOrder listLayout.Parent = list
	table.insert(windows, screen)
	return screen, list, heading, note
end

-- Odds of every animal in the egg: all the animals of a rarity share its odds equally.
local oddsGui, oddsList, oddsTitle, oddsNote = makeWindow("EggOddsUI", "Note", Color3.fromRGB(190, 200, 215))
oddsTitle.Text, oddsNote.Text = "Egg odds", "Rounded to 6 decimals"
local perRarity = {}
for _, animal in Config.Animals do perRarity[animal.rarity] = (perRarity[animal.rarity] or 0) + 1 end
for order, animal in Config.Animals do
	local rarity = Config.Rarities[animal.rarity]
	local chance = string.format("%.6f", rarity.chance / perRarity[animal.rarity]):gsub("0+$", ""):gsub("%.$", "")
	local row = text("TextLabel", animal.name, order, oddsList, UDim2.new(1, -10, 0, 28), rarity.color)
	row.Text = animal.name .. " (" .. rarity.name .. "): " .. chance .. "%"
end
details.Activated:Connect(function() openWindow(oddsGui) end)

-- Zoo level: where the points come from and what the next level gives
local levelGui, levelList, levelTitle, levelNote = makeWindow("LevelUI", "Points", Color3.fromRGB(255, 225, 120))
local levelRows = {}
for order, name in { "Next", "Animals", "Decorations", "Visitors", "Shop", "Help" } do
	levelRows[name] = text("TextLabel", name, order, levelList, UDim2.new(1, -10, 0, if name == "Help" then 56 else 34), if name == "Next" then Color3.fromRGB(255, 225, 120) else white)
end
levelRows.Help.Text = "Rarer animals and better decorations give more points. Stored animals do not count."
local function showLevel()
	local level, fromAnimals, fromDecor = player:GetAttribute("Level") or 1, player:GetAttribute("AnimalPoints") or 0, player:GetAttribute("DecorPoints") or 0
	local now, goal = Config.Levels[level], Config.Levels[level + 1]
	local function change(key, prefix) return prefix .. now[key] .. (if goal then "  (next level: " .. prefix .. goal[key] .. ")" else "") end
	levelTitle.Text = "Zoo level " .. level
	levelNote.Text = "⭐ " .. commas(fromAnimals + fromDecor) .. " points"
	levelRows.Next.Text = if goal then commas(goal.points - fromAnimals - fromDecor) .. " more points for level " .. level + 1 else "You reached the highest level!"
	levelRows.Animals.Text = "🐾 From animals: " .. commas(fromAnimals)
	levelRows.Decorations.Text = "🌷 From decorations: " .. commas(fromDecor)
	levelRows.Visitors.Text = "👥 Visitors at once: " .. change("visitors", "")
	levelRows.Shop.Text = "🛒 Better animals in the shop: " .. change("luck", "x")
end
for _, name in { "Level", "AnimalPoints", "DecorPoints" } do player:GetAttributeChangedSignal(name):Connect(showLevel) end
showLevel()
levelButton.Activated:Connect(function() openWindow(if levelGui.Enabled then nil else levelGui) end)

-- The photo is the item's own model, so it follows any change to the model.
local function photo(folder, name, parent)
	local view = Instance.new("ViewportFrame") view.Name = "Photo" view.Size = UDim2.fromOffset(68, 68) view.Position = UDim2.fromOffset(4, 4)
	view.BackgroundColor3 = Color3.fromRGB(130, 190, 215) view.Ambient = Color3.fromRGB(190, 190, 190)
	view.LightColor = white view.LightDirection = Vector3.new(0.5, -1, 0.8)
	Instance.new("UICorner").Parent = view
	local model = RS:WaitForChild(folder):WaitForChild(name):Clone() model:PivotTo(CFrame.new()) model.Parent = view
	local box, size = model:GetBoundingBox()
	local camera = Instance.new("Camera") camera.FieldOfView = 30
	camera.CFrame = CFrame.lookAt(box.Position + Vector3.new(-0.7, 0.35, -1).Unit * size.Magnitude * 1.75, box.Position)
	camera.Parent = view view.CurrentCamera = camera view.Parent = parent
	return view
end
local function short(n)
	return if n >= 1000 then (tostring(n / 1000) .. "K") else tostring(n)
end

-- One item of a list, with the photo of a model if there is a folder. Returns the card, its photo, its buy button and a function to add text lines.
local function makeCard(list, folder, name, order)
	local card = Instance.new("Frame") card.Name = name card.LayoutOrder = order card.Size = UDim2.new(1, -10, 0, 76)
	card.BackgroundColor3 = Color3.fromRGB(38, 50, 70) card.Parent = list
	Instance.new("UICorner").Parent = card
	local function label(labelName, y, height, color)
		local l = text("TextLabel", labelName, 1, card, UDim2.new(1, -196, 0, height), color)
		l.Position = UDim2.fromOffset(76, y) l.BackgroundTransparency = 1 l.TextXAlignment = Enum.TextXAlignment.Left
		return l
	end
	label("ItemName", 4, 28, white).Text = name
	local buy = text("TextButton", "Buy", 1, card, UDim2.fromOffset(112, 34), white)
	buy.Position = UDim2.new(1, -118, 0, 36) buy.BackgroundTransparency = 0
	return card, folder and photo(folder, name, card), buy, label
end
-- a second button, above the main one
local function secondButton(card, name, color)
	local button = text("TextButton", name, 1, card, UDim2.fromOffset(112, 28), white)
	button.Position = UDim2.new(1, -118, 0, 4) button.BackgroundTransparency = 0 button.BackgroundColor3 = color
	return button
end

-- Explorer Shop: every animal with its photo, price and stock
local shopGui, list, shopTitle, shopTimer = makeWindow("ShopUI", "Timer", Color3.fromRGB(255, 190, 120))
shopTitle.Text = "Explorer Shop"
local stock, restockAt = {}, nil
local entries = {}
for order, animal in Config.Animals do
	local rarity = Config.Rarities[animal.rarity]
	local card, picture, buy, label = makeCard(list, "Animals", animal.name, order)
	label("Rarity", 30, 22, rarity.color).Text = rarity.name .. " · +" .. rarity.points .. " ⭐"
	label("Habitat", 50, 22, Color3.fromRGB(190, 200, 215)).Text = animal.habitat
	local left = text("TextLabel", "Stock", 1, card, UDim2.fromOffset(112, 28), white)
	left.Position = UDim2.new(1, -118, 0, 6) left.BackgroundTransparency = 1
	buy.Activated:Connect(function() Action:FireServer("buy", animal.name) end)
	entries[animal.name] = { card = card, photo = picture, left = left, buy = buy, order = order, price = rarity.price }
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
	openWindow(shopGui)
end)

-- Inventory (from anywhere) and Animal Market: the animals the player owns, one card per name
local gray = Color3.fromRGB(190, 200, 215)
local bagGui, bagList, bagTitle, bagNote = makeWindow("InventoryUI", "Count", Color3.fromRGB(190, 240, 160))
local marketGui, marketList, marketTitle, marketNote = makeWindow("MarketUI", "Coins", Color3.fromRGB(255, 220, 70))
bagTitle.Text, marketTitle.Text = "My animals", "Sell animals"
local ownedEntries = {}
for index, animal in Config.Animals do
	local name, rarity = animal.name, Config.Rarities[animal.rarity]
	local order = index - animal.rarity * 1000 -- rarest first
	local bagCard, _, place, bagLabel = makeCard(bagList, "Animals", name, order)
	bagLabel("Rarity", 30, 22, rarity.color).Text = rarity.name .. " · " .. animal.habitat
	local store = secondButton(bagCard, "Store", Color3.fromRGB(45, 95, 150))
	store.Text, place.Text = "Store", "Place in zoo"
	place.BackgroundColor3 = active
	store.Activated:Connect(function() Action:FireServer("store", name) end)
	place.Activated:Connect(function() Action:FireServer("place", name) end)

	local marketCard, _, sell, marketLabel = makeCard(marketList, "Animals", name, order)
	marketLabel("Rarity", 30, 22, rarity.color).Text = rarity.name
	local price = "Sell: +" .. commas(math.floor(rarity.price * Config.AnimalRefund))
	sell.Text, sell.BackgroundColor3 = price, active
	local asked = 0
	sell.Activated:Connect(function()
		-- valuable animals need a second tap
		if animal.rarity >= 4 and os.clock() - asked > 3 then
			asked = os.clock()
			sell.Text, sell.BackgroundColor3 = "Are you sure?", danger
			task.delay(3, function() sell.Text, sell.BackgroundColor3 = price, active end)
			return
		end
		asked = 0
		Action:FireServer("sell", name)
	end)
	ownedEntries[name] = {
		bagCard = bagCard, marketCard = marketCard, store = store, place = place,
		bagWhere = bagLabel("Where", 50, 22, gray), marketWhere = marketLabel("Where", 50, 22, gray),
	}
end
local function showOwned()
	local owned, stored = HttpService:JSONDecode(player:GetAttribute("Animals") or "{}"), 0
	for name, entry in ownedEntries do
		local count = owned[name] or { 0, 0 }
		local has = count[1] + count[2] > 0
		local where = "In zoo: " .. count[1] .. " · Stored: " .. count[2]
		stored += count[2]
		entry.bagCard.Visible, entry.marketCard.Visible = has, has
		entry.bagWhere.Text, entry.marketWhere.Text = where, where
		entry.store.Visible, entry.place.Visible = count[1] > 0, count[2] > 0
	end
	bagNote.Text = "Stored: " .. stored .. "/" .. (if player:GetAttribute("PassInventory") then Config.BigInventorySize else Config.InventorySize)
	marketNote.Text = "💰 " .. commas(player:GetAttribute("Coins") or 0)
end
player:GetAttributeChangedSignal("Animals"):Connect(showOwned)
player:GetAttributeChangedSignal("Coins"):Connect(showOwned)
player:GetAttributeChangedSignal("PassInventory"):Connect(showOwned)
showOwned()
bagButton.Activated:Connect(function() openWindow(if bagGui.Enabled then nil else bagGui) end)
marketPrompt.Triggered:Connect(function()
	if player:GetAttribute("Slot") then openWindow(marketGui) end
end)

-- Upgrades and coins bought with Robux, from anywhere.
local upgradesGui, upgradesList, upgradesTitle, upgradesNote = makeWindow("UpgradesUI", "Note", Color3.fromRGB(255, 225, 120))
upgradesTitle.Text, upgradesNote.Text = "Upgrades", "\u{E002} Shop"
local function addIcon(card, emoji)
	local icon = text("TextLabel", "Icon", 1, card, UDim2.fromOffset(68, 68), white)
	icon.Position = UDim2.fromOffset(4, 4) icon.BackgroundColor3 = Color3.fromRGB(70, 90, 130) icon.BackgroundTransparency = 0 icon.Text = emoji
end
local function offerCard(item, order, effect)
	local card, _, buy, label = makeCard(upgradesList, nil, item.name, order)
	addIcon(card, item.icon)
	label("Effect", 36, 24, gray).Text = effect
	return card, buy
end
-- The price comes from Roblox, because it can change by country.
local function askPrice(item, infoType, show)
	if item.id == 0 then return end
	task.spawn(function()
		local success, info = pcall(MarketplaceService.GetProductInfoAsync, MarketplaceService, item.id, infoType)
		if success and info.PriceInRobux then show("\u{E002} " .. commas(info.PriceInRobux)) end
	end)
end
for order, pass in passes do
	local _, buy = offerCard(pass, order, pass.text .. ", forever")
	local price = "Buy"
	local function show()
		local owns = player:GetAttribute("Pass" .. pass.key)
		buy.Text = if pass.id == 0 then (if owns then "Test: ON" else "Test: OFF")
			elseif owns then "Owned"
			else price
		buy.BackgroundColor3 = if owns then idle else active
	end
	player:GetAttributeChangedSignal("Pass" .. pass.key):Connect(show)
	show()
	buy.Activated:Connect(function()
		if pass.id == 0 then Action:FireServer("testPass", pass.key)
		elseif not player:GetAttribute("Pass" .. pass.key) then MarketplaceService:PromptGamePassPurchase(player, pass.id) end
	end)
	askPrice(pass, Enum.InfoType.GamePass, function(shown) price = shown show() end)
end
for order, pack in packs do
	local card, buy = offerCard(pack, 100 + order, "+" .. commas(pack.coins) .. " coins")
	buy.BackgroundColor3 = active buy.Text = if pack.id == 0 then "Test: get" else "Buy"
	buy.Activated:Connect(function() Action:FireServer("buyCoins", pack.key) end)
	askPrice(pack, Enum.InfoType.Product, function(shown) buy.Text = shown end)
	-- hidden where paying for random items is not allowed, because coins buy eggs
	local function showPack() card.Visible = player:GetAttribute("CoinPacks") == true end
	player:GetAttributeChangedSignal("CoinPacks"):Connect(showPack)
	showPack()
end
player:GetAttributeChangedSignal("CoinPacks"):Connect(showSlot)
upgradesButton.Activated:Connect(function() openWindow(if upgradesGui.Enabled then nil else upgradesGui) end)

-- Daily gifts, and what the island earned while nobody played it
local green = Color3.fromRGB(120, 235, 140)
local giftsGui, giftsList, giftsTitle, giftsNote = makeWindow("GiftsUI", "Note", Color3.fromRGB(255, 170, 210))
giftsTitle.Text = "Daily gifts"
local awayCard, _, awayButton, awayLabel = makeCard(giftsList, nil, "While you were away", 0)
addIcon(awayCard, "🌙")
awayButton.Visible = false
local awayText = awayLabel("Earned", 36, 30, green)
for _, item in { awayCard.ItemName, awayText } do item.Size = UDim2.new(1, -84, 0, item.Size.Y.Offset) end
local giftCards = {}
for day, gift in Config.Gifts do
	local card, _, claim, label = makeCard(giftsList, nil, "Day " .. day, day)
	addIcon(card, if gift.coins then "💰" elseif gift.tickets then "🎟️" else "🐾")
	claim.Activated:Connect(function()
		if day == player:GetAttribute("GiftDay") then Action:FireServer("claimGift") end
	end)
	giftCards[day] = { card = card, claim = claim, effect = label("Effect", 36, 26, white) }
end
local function giftWait() return math.max(0, math.ceil((player:GetAttribute("GiftAt") or math.huge) - workspace:GetServerTimeNow())) end
local function showGifts()
	local today, level = player:GetAttribute("GiftDay") or 1, player:GetAttribute("Level") or 1
	local seconds = giftWait()
	local ready = seconds == 0
	local clock = if seconds >= 3600 then math.floor(seconds / 3600) .. "h " .. math.floor(seconds % 3600 / 60) .. "m"
		elseif seconds < math.huge then string.format("%d:%02d", seconds // 60, seconds % 60) else ""
	giftsButton.Text = if ready then "🎁 Gift ready!" else "🎁 Gifts"
	giftsButton.BackgroundColor3 = if ready then Color3.fromRGB(190, 50, 110) else Color3.fromRGB(30, 40, 55)
	giftsButton.TextColor3 = if ready then white else Color3.fromRGB(255, 170, 210)
	giftsNote.Text = if ready then "Ready!" else "Next: " .. clock
	for day, entry in giftCards do
		local gift, step = Config.Gifts[day], Config.Levels[level]
		entry.effect.Text = if gift.coins then "+" .. commas(gift.coins * step.gift) .. " coins"
			elseif gift.tickets then "+" .. commas(gift.tickets * level) .. " tickets"
			else "A " .. Config.Rarities[step.giftRarity].name .. " animal"
		entry.effect.TextColor3 = if gift.animal then Config.Rarities[step.giftRarity].color else white
		entry.claim.Text = if day < today then "Claimed" elseif day > today then "Locked" elseif ready then "Claim" else clock
		entry.claim.BackgroundColor3 = if day == today and ready then active else idle
		entry.card.BackgroundTransparency = if day < today then 0.5 else 0
	end
end
local function openGifts()
	local away = player:GetAttribute("Away")
	awayCard.Visible = away ~= nil
	if away then
		local earned = HttpService:JSONDecode(away)
		awayText.Text = "+" .. commas(earned[1]) .. " coins, +" .. commas(earned[2]) .. " tickets"
	end
	showGifts()
	openWindow(giftsGui)
	giftsList.CanvasPosition = Vector2.new(0, if away then 0 else ((player:GetAttribute("GiftDay") or 1) - 1) * 81)
end
giftsButton.Activated:Connect(function() if giftsGui.Enabled then openWindow(nil) else openGifts() end end)
for _, name in { "GiftDay", "GiftAt", "Level" } do player:GetAttributeChangedSignal(name):Connect(showGifts) end
-- It opens by itself when there is news, but never in the middle of the guide for new players.
local shownGifts = false
local function greet()
	if not player:GetAttribute("Slot") or player:GetAttribute("Guide") then return end
	if player:GetAttribute("Away") or giftWait() == 0 and not shownGifts then openGifts() end
	shownGifts = true
end
player:GetAttributeChangedSignal("Slot"):Connect(greet)
greet()
task.spawn(function()
	while true do
		showGifts()
		task.wait(1)
	end
end)

-- Decoration window: opened from the sign of one of the player's own habitats
local decorGui, decorList, decorTitle, decorNote = makeWindow("DecorUI", "Spots", Color3.fromRGB(255, 170, 210))
local decorHabitat
local decorChanged = {}
-- the first card makes the habitat bigger, with coins
local expandCard, _, expandButton, expandLabel = makeCard(decorList, nil, "Bigger habitat", 0)
addIcon(expandCard, "🔨")
local expandRoom = expandLabel("Room", 29, 23, white)
local expandMore = expandLabel("More", 50, 23, Color3.fromRGB(120, 235, 140))
expandButton.Activated:Connect(function()
	if decorHabitat then Action:FireServer("expand", decorHabitat:GetAttribute("Expansions"), decorHabitat.Name) end
end)
local function showExpand()
	if not decorHabitat then return end
	local size = decorHabitat:GetAttribute("Expansions") or 0
	local price = Config.Expansions[size + 1]
	expandRoom.Text = "Room for " .. Config.MaxPerHabitat + size * Config.ExpandAnimals .. " animals"
	expandMore.Text = if price then "Next: +" .. Config.ExpandAnimals .. " animals, +" .. Config.ExpandBerries .. " 🍒" else "Biggest size"
	expandButton.Text = if price then "💰 " .. commas(price) else "MAX"
	expandButton.BackgroundColor3 = if price and (player:GetAttribute("Coins") or 0) >= price then active else idle
end
player:GetAttributeChangedSignal("Coins"):Connect(showExpand)
local decorEntries = {}
for order, decoration in Config.Decorations do
	local name = decoration.name
	local card, _, buy, label = makeCard(decorList, "Decorations", name, order)
	local placed = label("Placed", 36, 26, Color3.fromRGB(190, 200, 215))
	local remove = secondButton(card, "Remove", danger)
	remove.Text = "Remove: +" .. math.floor(decoration.price * Config.DecorRefund)
	buy.Text = "🎟️ " .. commas(decoration.price)
	buy.Activated:Connect(function() if decorHabitat then Action:FireServer("decorate", name, decorHabitat.Name) end end)
	remove.Activated:Connect(function() if decorHabitat then Action:FireServer("undecorate", name, decorHabitat.Name) end end)
	decorEntries[name] = { placed = placed, remove = remove, buy = buy, price = decoration.price, points = decoration.points }
end
local function showDecor()
	if not decorHabitat then return end
	local counts, total = {}, 0
	for _, name in HttpService:JSONDecode(decorHabitat:GetAttribute("Decor") or "{}") do
		counts[name] = (counts[name] or 0) + 1
		total += 1
	end
	decorTitle.Text = decorHabitat.Name
	decorNote.Text = "Used: " .. total .. "/" .. Config.DecorPerHabitat
	for name, entry in decorEntries do
		local count = counts[name] or 0
		entry.placed.Text = "+" .. entry.points .. " ⭐" .. (if count > 0 then " · Placed: " .. count else "")
		entry.remove.Visible = count > 0
		entry.buy.BackgroundColor3 = if total < Config.DecorPerHabitat and (player:GetAttribute("Tickets") or 0) >= entry.price then active else idle
	end
end
player:GetAttributeChangedSignal("Tickets"):Connect(showDecor)
local function openDecor(habitat)
	for _, connection in decorChanged do connection:Disconnect() end
	decorHabitat = habitat
	decorChanged = {
		habitat:GetAttributeChangedSignal("Decor"):Connect(showDecor),
		habitat:GetAttributeChangedSignal("Expansions"):Connect(showExpand),
	}
	showDecor()
	showExpand()
	decorList.CanvasPosition = Vector2.zero
	openWindow(decorGui)
end
-- each player only sees the "Decorate" prompts of their own island
local islands = workspace.World:WaitForChild("Islands")
local function setupPrompt(prompt)
	if not prompt:IsA("ProximityPrompt") or prompt.Name ~= "decorPrompt" then return end
	local habitat = prompt:FindFirstAncestor("DecorSign").Parent
	prompt.Enabled = habitat.Parent.Parent:GetAttribute("OwnerId") == player.UserId
	prompt.Triggered:Connect(function() openDecor(habitat) end)
end
islands.DescendantAdded:Connect(setupPrompt)
for _, item in islands:GetDescendants() do setupPrompt(item) end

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
		if marketGui.Enabled and (not root or (root.Position - marketPart.Position).Magnitude > Config.ShopRange) then marketGui.Enabled = false end
		local sign = decorHabitat and decorHabitat:FindFirstChild("DecorSign")
		if decorGui.Enabled and (not root or not sign or (root.Position - sign:GetPivot().Position).Magnitude > Config.DecorRange - 2) then decorGui.Enabled = false end
		task.wait(0.25)
	end
end)

-- Messages and egg odds go under the top edge, below the left column on narrow
-- screens. With a window open, messages move to the bottom to leave its list free.
local function placeMessages()
	local size = gui.AbsoluteSize
	local y = if size.X < 640 then 113 else 74
	local shopping = false
	for _, screen in windows do shopping = shopping or screen.Enabled end
	-- above the island button, or below it on phones held upright, where the egg odds need the space
	local low = if size.Y < 330 then 18 else 0 -- small phones held sideways: leave room for the top buttons
	bagButton.Position = UDim2.new(1, -8, 0.5, if size.X < 640 and size.Y > size.X then 30 else low - 70)
	islandButton.Position = UDim2.new(1, -8, 0.5, low - 20)
	toast.AnchorPoint = Vector2.new(0.5, if shopping then 1 else 0)
	toast.Position = if shopping then UDim2.new(0.5, 0, 1, -14) else UDim2.new(0.5, 0, 0, y)
	levelUp.AnchorPoint = toast.AnchorPoint -- next to the other messages, over the egg odds for a moment
	levelUp.Position = if shopping then UDim2.new(0.5, 0, 1, -54) else UDim2.new(0.5, 0, 0, y + 37)
	odds.Position = UDim2.new(0.5, 0, 0, y + 37)
	details.Position = UDim2.new(0.5, -2, 0, y + 103)
end
gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(placeMessages)
for _, screen in windows do screen:GetPropertyChangedSignal("Enabled"):Connect(placeMessages) end
placeMessages()

local token, levelToken = 0, 0
Shared:WaitForChild("Notify").OnClientEvent:Connect(function(message, isLevelUp)
	if isLevelUp then
		levelToken += 1
		local mine = levelToken
		levelUp.Text = message levelUp.Visible = true
		task.delay(4, function() if levelToken == mine then levelUp.Visible = false end end)
		return
	end
	token += 1
	local mine = token
	toast.Text = message toast.Visible = true
	task.delay(3, function() if token == mine then toast.Visible = false end end)
end)

local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local CollectionService = game:GetService("CollectionService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rules = require(script.Parent.Rules)
local Saves = require(script.Parent.Saves)
local Visitors = require(script.Parent.Visitors)
local Wander = require(script.Parent.Wander)
local Expand = require(script.Parent.Expand)
local Passes = require(script.Parent.Passes)
local CoinPacks = require(script.Parent.CoinPacks)
local Notify = RS.Shared.Notify
-- what the client can ask for: "menu", "select" with a save slot, "buy", "sell",
-- "store" or "place" with an animal, or "decorate" / "undecorate" with a decoration and a habitat,
-- "claimGift", "skipGuide", "expand" with the size a habitat has now and the habitat,
-- "buyCoins" with the key of a coin pack, or "testPass" with the key of a pass (only works in Studio)
local Action = Instance.new("RemoteEvent") Action.Name = "Action" Action.Parent = RS.Shared
-- tells the client what each save slot holds, which opens the island menu
local Slots = Instance.new("RemoteEvent") Slots.Name = "Slots" Slots.Parent = RS.Shared
-- tells the client what is left in the shop and when it restocks
local Shop = Instance.new("RemoteEvent") Shop.Name = "Shop" Shop.Parent = RS.Shared
local World = workspace:WaitForChild("World")
local Islands, Hub = World.Islands, World.Hub
local IslandTemplate = game:GetService("ServerStorage").IslandTemplate
local Animals, Decorations = RS.Animals, RS.Decorations
local sellPos = Hub.SellRing.SellZone.Position
local shopPos = Hub.ExplorerShop.ShopPrompt.Position
local marketPos = Hub.AnimalMarket.MarketPrompt.Position
local drops = Instance.new("Folder") drops.Name = "Drops" drops.Parent = workspace

local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, Config.DataStoreName)
if not ok then store = nil end
local saves = Saves.new(store)
local profiles = {}     -- everything saved for a player: all slots, under one lock
local sessions = {}     -- the island being played, once a slot is chosen
local joining = {}
local pending = 0      -- loads and final saves still running
local closing = false
local rng = Random.new()

local function publish(player)
	local s = sessions[player]
	if not s then return end
	player:SetAttribute("Coins", s.coins)
	player:SetAttribute("Carry", s.carryCount)
	player:SetAttribute("Units", #s.units)
	player:SetAttribute("Tickets", s.tickets)
	player:SetAttribute("Visitors", #s.visitors)
end

local function unitNames(s)
	local names = {}
	for i, unit in s.units do names[i] = unit.name end
	return names
end

-- How many berries the player can carry, and how many more than usual fit
local function basket(player, s)
	local more = 0
	for _, size in s.sizes do more += size * Config.ExpandBerries end
	return more + (if Passes.has(player, "Bag") then Config.BigCarryLimit else Config.CarryLimit), more
end

local sendShop -- a new level changes the shop

-- Works out the zoo level again. Call it after any change to the animals in habitats or the decorations.
local function updateLevel(player)
	local s = sessions[player]
	local before = s.level
	local level, fromAnimals, fromDecor = Rules.level(unitNames(s), s.decor)
	s.level = level
	player:SetAttribute("AnimalPoints", fromAnimals)
	player:SetAttribute("DecorPoints", fromDecor)
	player:SetAttribute("Level", level)
	if level == before then return end
	s.island.Entry.Board.Sign.Text.Text = player.DisplayName .. "'s Island " .. s.slot .. "\n⭐ Level " .. level
	sendShop(player)
	if before and level > before then
		Notify:FireClient(player, "⭐ Zoo level " .. level .. "!\nMore visitors, better shop animals", true)
	end
end

-- What the player owns: name -> { in habitats, in the inventory }
local function publishAnimals(player)
	local s = sessions[player]
	if not s then return end
	local owned = {}
	for i, names in { s.units, s.stored } do
		for _, item in names do
			local name = if i == 1 then item.name else item
			owned[name] = owned[name] or { 0, 0 }
			owned[name][i] += 1
		end
	end
	player:SetAttribute("Animals", HttpService:JSONEncode(owned))
	updateLevel(player)
	publish(player)
end

-- Guide for new players: the steps already done are saved for the player, not for each island.
-- A step can be done before its turn, and then it is not asked for again.
local function guideStep(profile)
	for _, step in Config.Guide do
		if not profile.guide[step.key] then return step.key end
	end
end

local function guideDone()
	local done = {}
	for _, step in Config.Guide do done[step.key] = true end
	return done
end

local function guide(player, ...)
	local profile, s = profiles[player], sessions[player]
	if not profile or not s or not guideStep(profile) then return end
	for _, key in { ... } do profile.guide[key] = true end
	local step = guideStep(profile)
	player:SetAttribute("Guide", step)
	if not step then
		s.coins += Config.GuideReward
		Notify:FireClient(player, "Guide complete: +" .. Config.GuideReward .. " coins!")
		publish(player)
	end
end

local function skipGuide(player)
	local profile = profiles[player]
	if not profile or not sessions[player] then return end
	profile.guide = guideDone()
	player:SetAttribute("Guide", nil)
end

-- Daily gifts belong to the player, not to an island: count says how many were claimed.
local function publishGifts(player)
	local daily = profiles[player].daily
	player:SetAttribute("GiftDay", daily.count % #Config.Gifts + 1)
	player:SetAttribute("GiftAt", daily.last + Config.GiftHours * 3600)
end

-- Pays what the island earned since it was last played. Needs its level.
local function payAway(player, seen)
	local s = sessions[player]
	local seconds = math.min(os.time() - (seen or os.time()), Config.AwayHours * 3600)
	player:SetAttribute("Away", nil)
	if seconds < Config.AwayMinutes * 60 or #s.units == 0 then return end
	local berries, value, tickets = 0, 0, 0 -- berries and their value, each second
	for _, unit in s.units do
		local rate = 1 / Rules.dropSeconds(unit.name)
		berries += rate
		value += rate * Rules.berryValue(unit.name)
		tickets += Rules.tickets(unit.name)
	end
	local hours = seconds / 3600
	local collected = math.min(berries * seconds, hours * Config.AwayBaskets * basket(player, s))
	local stops = math.min(Config.VisitStops, #s.units)
	local coins = math.floor(collected * value / berries) * (if Passes.has(player, "Coins") then 2 else 1)
	local paid = math.floor(hours * Config.AwayVisits * Config.Levels[s.level].visitors * stops * tickets / #s.units)
		* (if Passes.has(player, "Tickets") then 2 else 1)
	s.coins += coins
	s.tickets += paid
	player:SetAttribute("Away", HttpService:JSONEncode({ coins, paid }))
	publish(player)
end

-- Animal models live in ReplicatedStorage.Animals and can be replaced there without code changes:
-- pivot on the ground, facing forward (-Z).
local function buildUnit(plot, position, name)
	local rarity = Config.Rarities[Rules.animals[name].rarity]
	local model = Animals[name]:Clone()
	model:PivotTo(CFrame.lookAt(position, position + plot.Floor.CFrame.LookVector))
	for _, p in model:GetDescendants() do
		if p:IsA("BasePart") then p.Anchored = true p.CanCollide = false end
	end
	local part = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	local box, size = model:GetBoundingBox()
	local tag = Instance.new("BillboardGui") tag.Name = "Rarity" tag.Size = UDim2.fromScale(7, 2)
	-- this offset follows the part's rotation, so turn "up" into the part's own space
	tag.StudsOffsetWorldSpace = part.CFrame:VectorToObjectSpace(Vector3.new(0, box.Y + size.Y / 2 + 1.4 - part.Position.Y, 0))
	tag.MaxDistance = 70 tag.Parent = part
	local text = Instance.new("TextLabel") text.Size = UDim2.fromScale(1, 1) text.BackgroundTransparency = 1
	text.Text = name .. "\n" .. rarity.name text.TextColor3 = rarity.color text.TextStrokeTransparency = 0.3
	text.Font = Enum.Font.FredokaOne text.TextScaled = true text.Parent = tag
	-- clients move the model, so the server tells them where it really is
	model:SetAttribute("Home", model:GetPivot())
	CollectionService:AddTag(model, "Animal")
	model.Parent = plot.Units
	return model
end

-- Puts an animal in its habitat, or in the inventory when the habitat is full.
-- Returns whether it went to the habitat.
local function addAnimal(s, name)
	if not Rules.hasRoom(unitNames(s), name, s.sizes) then
		table.insert(s.stored, name)
		return false
	end
	local plot, now = s.island.Habitats[Rules.animals[name].habitat], workspace:GetServerTimeNow()
	-- start at the place farthest from the animals already there
	local start, best = nil, -1
	for _, place in Wander.starts(plot) do
		local nearest = math.huge
		for _, unit in s.units do
			if unit.plot == plot then nearest = math.min(nearest, (Wander.at(unit, now) - place).Magnitude) end
		end
		if nearest > best then start, best = place, nearest end
	end
	local unit = { name = name, plot = plot, model = buildUnit(plot, start, name), nextDrop = os.clock() + Rules.dropSeconds(name) }
	Wander.begin(unit, unit.model:GetPivot().Position, now)
	table.insert(s.units, unit)
	return true
end

-- Takes one animal with this name out of its habitat. Returns whether there was one.
local function removeUnit(s, name)
	for i = #s.units, 1, -1 do
		if s.units[i].name == name then
			s.units[i].model:Destroy()
			table.remove(s.units, i)
			return true
		end
	end
	return false
end

-- Decorations of a habitat: spot number (as text, for saving) -> name. The client reads them from the attribute.
local function setDecor(s, habitat, spot, name)
	local plot = s.island.Habitats[habitat]
	local placed = s.decor[habitat] or {}
	s.decor[habitat] = placed
	placed[spot] = name
	local model = plot.Decor:FindFirstChild(spot)
	if model then model:Destroy() end
	if name then
		model = Decorations[name]:Clone() model.Name = spot
		model:PivotTo(plot.Floor.CFrame.Rotation + plot.DecorSpots["Spot" .. spot].Position)
		model.Parent = plot.Decor
	end
	plot:SetAttribute("Decor", HttpService:JSONEncode(placed))
end

local function clearDrops(player)
	for _, d in drops:GetChildren() do
		if d:GetAttribute("OwnerId") == player.UserId then d:Destroy() end
	end
end

-- One island per player. The template's pivot is the center of the hub, so turning it places the island.
local function addIsland(player)
	for i, angle in Config.IslandAngles do
		if not Islands:FindFirstChild("Island" .. i) then
			local island = IslandTemplate:Clone() island.Name = "Island" .. i
			island:SetAttribute("OwnerId", player.UserId)
			island:PivotTo(CFrame.Angles(0, math.rad(angle), 0))
			island.Parent = Islands
			return island
		end
	end
end

local function removeIsland(island)
	-- take visitors back to the hub before the ground disappears
	local center, size = island:GetBoundingBox()
	for _, visitor in Players:GetPlayers() do
		local root = visitor.Character and visitor.Character:FindFirstChild("HumanoidRootPart")
		local offset = root and center:PointToObjectSpace(root.Position)
		if offset and math.abs(offset.X) < size.X / 2 and math.abs(offset.Z) < size.Z / 2 and root.Position.Magnitude > Config.HubRadius then
			visitor.Character:PivotTo(Hub.Spawn.CFrame + Vector3.new(0, 4, 0))
		end
	end
	island:Destroy()
end

local saveOffMessages = {
	locked = "Your progress is still open on another server. Saving is off: rejoin in a few minutes",
	error = "Your saved islands could not be loaded. Saving is off: please rejoin",
	lost = "Your progress was opened on another server. Saving is off: please rejoin",
}
local function saveOffMessage(status)
	return saveOffMessages[status] or "Saving is off for this session"
end

local function snapshot(s)
	return {
		coins = s.coins, units = unitNames(s),
		carryCount = s.carryCount, carryValue = s.carryValue,
		tickets = s.tickets, decor = s.decor, stored = table.clone(s.stored), sizes = s.sizes,
		seen = os.time(), -- what it earns alone starts to count here
	}
end

-- slot keys are text, because a list with gaps cannot be stored
local function allSlots(profile)
	local slots = table.clone(profile.slots)
	local s = profile.session
	if s then slots[tostring(s.slot)] = snapshot(s) end
	return slots
end

local function saveData(profile)
	return { version = 7, last = profile.last, slots = allSlots(profile), shop = profile.shop, receipts = profile.receipts, guide = profile.guide, daily = profile.daily }
end

local function autosave(player, profile)
	if profile.save.status ~= "ready" then return end
	saves:save(profile.save, function() return saveData(profile) end)
	if profile.save.status == "lost" and profiles[player] == profile then
		Notify:FireClient(player, saveOffMessage("lost"))
	end
end

local function sendMenu(player)
	local profile = profiles[player]
	if not profile then return end
	local slots, list = allSlots(profile), {}
	for i = 1, Config.SaveSlots do
		local slot = slots[tostring(i)]
		list[i] = slot and { coins = slot.coins, units = #slot.units + #(slot.stored or {}) } or false
	end
	Slots:FireClient(player, list, profile.last, profile.save.status ~= "ready" and saveOffMessage(profile.save.status) or nil)
end

local function shopPeriod()
	return math.floor(workspace:GetServerTimeNow() / Config.ShopSeconds)
end

-- What this player can still buy. Purchases are saved, so rejoining does not refill the shop.
local function stockLeft(profile)
	local period = shopPeriod()
	if profile.shop.period ~= period then profile.shop = { period = period, bought = {} } end
	local stock = Rules.stock(period, if profile.session then profile.session.level else 1)
	for name, amount in profile.shop.bought do
		if stock[name] then stock[name] = math.max(0, stock[name] - amount) end
	end
	return stock
end

function sendShop(player)
	local profile = profiles[player]
	if not profile then return end
	local stock = stockLeft(profile)
	Shop:FireClient(player, stock, (profile.shop.period + 1) * Config.ShopSeconds)
end

-- Never yields, so a save can not catch a half-changed island.
local function selectSlot(player, slot)
	local profile = profiles[player]
	if not profile or type(slot) ~= "number" or slot % 1 ~= 0 or slot < 1 or slot > Config.SaveSlots then return end
	local previous = profile.session
	if previous and previous.slot == slot or os.clock() < profile.nextSwitch then return end
	local island = if previous then previous.island else addIsland(player)
	if not island then
		Notify:FireClient(player, "All islands are taken on this server")
		return
	end
	profile.nextSwitch = os.clock() + 1
	profile.slots = allSlots(profile) -- keep the island being left
	clearDrops(player)
	if previous then Visitors.clear(previous) end
	local data = profile.slots[tostring(slot)] or {}
	local sizes = {} -- habitat -> how many times it was made bigger
	for _, plot in island.Habitats:GetChildren() do
		sizes[plot.Name] = math.min((data.sizes or {})[plot.Name] or 0, #Config.Expansions)
		Expand.set(plot, sizes[plot.Name])
		for _, name in { "Units", "Decor" } do
			local folder = plot:FindFirstChild(name) or Instance.new("Folder")
			folder.Name = name folder:ClearAllChildren() folder.Parent = plot
		end
		plot:SetAttribute("Decor", nil)
	end
	local s = {
		slot = slot, island = island, units = {}, stored = {}, coins = data.coins or Config.StartCoins,
		carryCount = data.carryCount or 0, carryValue = data.carryValue or 0,
		tickets = data.tickets or 0, decor = {}, sizes = sizes, visitors = {}, nextVisitor = 0,
	}
	for _, saved in data.units or { Config.StarterAnimal } do
		local name = Rules.fromSave(saved)
		if name then addAnimal(s, name) end
	end
	for _, saved in data.stored or {} do
		local name = Rules.fromSave(saved)
		if name then table.insert(s.stored, name) end
	end
	for habitat, placed in data.decor or {} do
		local plot = island.Habitats:FindFirstChild(habitat)
		for spot, name in placed do
			if plot and plot.DecorSpots:FindFirstChild("Spot" .. spot) and Rules.decorations[name] then setDecor(s, habitat, spot, name) end
		end
	end
	profile.session, profile.last = s, slot
	sessions[player] = s
	publishAnimals(player)
	payAway(player, data.seen)
	publishGifts(player)
	guide(player)
	player:SetAttribute("Slot", slot)
	Notify:FireClient(player, if profile.save.status ~= "ready" then saveOffMessage(profile.save.status)
		elseif previous then "Now playing Island " .. slot
		else "Island " .. slot .. " is ready: cross the bridge with your name")
end

local function startSession(player)
	local function stillHere() return player.Parent ~= nil and not closing end
	local data, saveSession = saves:load(player.UserId, stillHere, function()
		Notify:FireClient(player, "Finishing your last save...")
	end)
	if not stillHere() then
		saves:save(saveSession, nil, true) -- free the lock, keep the stored progress
		return
	end
	data = data or {}
	-- versions 1 and 2 stored a single island, which becomes the first slot
	local slots = data.slots or { ["1"] = if data.units then {
		coins = data.coins, units = data.units,
		carryCount = data.carryCount, carryValue = data.carryValue,
	} else nil }
	profiles[player] = { save = saveSession, slots = slots, last = data.last or 1, shop = data.shop or {}, receipts = data.receipts or {}, nextSwitch = 0,
		daily = data.daily or { count = 0, last = 0 },
		guide = data.guide or (if next(slots) then guideDone() else {}) } -- not for those who played before it existed
	sendShop(player)
	sendMenu(player)
end

local function onJoin(player)
	if profiles[player] or joining[player] then return end
	joining[player] = true
	pending += 1
	local success, err = pcall(startSession, player)
	pending -= 1
	joining[player] = nil
	if not success then warn("Join failed: " .. tostring(err)) end
end

local function onLeave(player)
	local profile = profiles[player]
	if not profile then return end
	-- free the island first: the final save can take a while
	profiles[player], sessions[player] = nil, nil
	clearDrops(player)
	if profile.session then
		Visitors.clear(profile.session)
		removeIsland(profile.session.island)
	end
	pending += 1
	saves:save(profile.save, function() return saveData(profile) end, true)
	pending -= 1
end

local function inventorySize(player)
	return if Passes.has(player, "Inventory") then Config.BigInventorySize else Config.InventorySize
end

-- Gives a coin pack bought with Robux. Yields, and returns whether it is saved. Each purchase is
-- remembered, so a receipt that Roblox repeats does not pay twice.
local function giveCoins(player, pack, purchaseId)
	while player.Parent and not closing and not sessions[player] do task.wait(0.5) end -- still choosing an island
	local profile, s = profiles[player], sessions[player]
	if not profile or not s or profile.save.status ~= "ready" then return false end
	if not table.find(profile.receipts, purchaseId) then
		table.insert(profile.receipts, purchaseId)
		if #profile.receipts > 100 then table.remove(profile.receipts, 1) end
		s.coins += pack.coins
		Notify:FireClient(player, "+" .. pack.coins .. " coins. Thank you!")
		publish(player)
	end
	return saves:save(profile.save, function() return saveData(profile) end)
end

local function buyCoins(player, key)
	local profile = profiles[player]
	if not profile or not profile.session then return end
	if profile.save.status ~= "ready" then
		Notify:FireClient(player, saveOffMessage(profile.save.status))
		return
	end
	CoinPacks.prompt(player, key)
end

local function pay(player, s, cost)
	if s.coins < cost then
		Notify:FireClient(player, "You need " .. (cost - s.coins) .. " more coins")
		return false
	end
	s.coins -= cost
	return true
end

local function isNear(player, position)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	return root ~= nil and (root.Position - position).Magnitude <= Config.ShopRange
end

-- Adds a new animal, which the caller checked fits somewhere, and tells the player.
local function receive(player, s, name, text)
	if not addAnimal(s, name) then text ..= " It is in your inventory: the " .. Rules.animals[name].habitat .. " is full" end
	Notify:FireClient(player, text)
	publishAnimals(player)
	guide(player, "Buy")
end

local function claimGift(player)
	local profile, s = profiles[player], sessions[player]
	if not profile or not s then return end
	local daily = profile.daily
	if os.time() < daily.last + Config.GiftHours * 3600 then return end
	local gift, level = Config.Gifts[daily.count % #Config.Gifts + 1], Config.Levels[s.level]
	if gift.animal and #s.stored >= inventorySize(player) then
		Notify:FireClient(player, "Your inventory is full: make room for your gift")
		return
	end
	daily.count += 1
	daily.last = os.time()
	publishGifts(player)
	if gift.animal then
		local names = Rules.ofRarity(level.giftRarity)
		local name = names[rng:NextInteger(1, #names)]
		receive(player, s, name, "Your gift: " .. name .. " (" .. Config.Rarities[level.giftRarity].name .. ")!")
		return
	end
	local coins, tickets = (gift.coins or 0) * level.gift, (gift.tickets or 0) * s.level
	s.coins += coins
	s.tickets += tickets
	Notify:FireClient(player, "Your gift: +" .. (if gift.coins then coins .. " coins!" else tickets .. " tickets!"))
	publish(player)
end

local function buyAnimal(player, name)
	local profile, s = profiles[player], sessions[player]
	if not s or type(name) ~= "string" or not Rules.animals[name] then return end
	if not isNear(player, shopPos) then return end
	if (stockLeft(profile)[name] or 0) < 1 then
		Notify:FireClient(player, name .. " is out of stock")
		sendShop(player)
		return
	end
	if #s.stored >= inventorySize(player) and not Rules.hasRoom(unitNames(s), name, s.sizes) then
		Notify:FireClient(player, "Your inventory is full: sell an animal first")
		return
	end
	if not pay(player, s, Rules.price(name)) then return end
	local bought = profile.shop.bought
	bought[name] = (bought[name] or 0) + 1
	receive(player, s, name, "New animal: " .. name .. "!")
	sendShop(player)
end

local function storeAnimal(player, name)
	local s = sessions[player]
	if not s or type(name) ~= "string" then return end
	if #s.stored >= inventorySize(player) then
		Notify:FireClient(player, "Your inventory is full: sell an animal first")
	elseif removeUnit(s, name) then
		table.insert(s.stored, name)
		publishAnimals(player)
	end
end

local function placeAnimal(player, name)
	local s = sessions[player]
	local position = s and table.find(s.stored, name)
	if not position then return end
	if not Rules.hasRoom(unitNames(s), name, s.sizes) then
		Notify:FireClient(player, "Your " .. Rules.animals[name].habitat .. " is full: store one, or expand it at its sign")
		return
	end
	table.remove(s.stored, position)
	addAnimal(s, name)
	publishAnimals(player)
end

-- Sells from the inventory first, so the zoo only changes when it has to.
local function sellAnimal(player, name)
	local s = sessions[player]
	if not s or type(name) ~= "string" or not Rules.animals[name] or not isNear(player, marketPos) then return end
	if #s.units + #s.stored <= 1 then -- without animals there is no way to earn coins
		Notify:FireClient(player, "You can not sell your last animal")
		return
	end
	local position = table.find(s.stored, name)
	if position then table.remove(s.stored, position)
	elseif not removeUnit(s, name) then return end
	s.coins += Rules.sellPrice(name)
	Notify:FireClient(player, "Sold " .. name .. " for " .. Rules.sellPrice(name) .. " coins")
	publishAnimals(player)
end

-- The session and habitat of a player who can change this habitat now: their own, and close to its sign.
local function atSign(player, habitat)
	local s = sessions[player]
	if not s or type(habitat) ~= "string" then return end
	local plot = s.island.Habitats:FindFirstChild(habitat)
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not plot or not root or (root.Position - plot.DecorSign.Board.Position).Magnitude > Config.DecorRange then return end
	return s, plot
end

local function decorating(player, name, habitat)
	local s = atSign(player, habitat)
	if not s or type(name) ~= "string" or not Rules.decorations[name] then return end
	return s, s.decor[habitat] or {}
end

-- size: the one the player saw, so two quick taps never pay for two
local function expandHabitat(player, size, habitat)
	local s, plot = atSign(player, habitat)
	if not s or size ~= s.sizes[habitat] or not Config.Expansions[size + 1] then return end
	if not pay(player, s, Config.Expansions[size + 1]) then return end
	s.sizes[habitat] = size + 1
	Expand.set(plot, size + 1)
	for spot, name in s.decor[habitat] or {} do setDecor(s, habitat, spot, name) end -- the spots at the back moved
	Notify:FireClient(player, "Your " .. habitat .. " is bigger: +" .. Config.ExpandAnimals .. " animals, +" .. Config.ExpandBerries .. " berries")
	publish(player)
end


local function decorate(player, name, habitat)
	local s, placed = decorating(player, name, habitat)
	if not s then return end
	local spot
	for i = Config.DecorPerHabitat, 1, -1 do
		if not placed[tostring(i)] then spot = tostring(i) end
	end
	local missing = Rules.decorations[name].price - s.tickets
	if not spot then
		Notify:FireClient(player, "Your " .. habitat .. " has no room for more decorations")
	elseif missing > 0 then
		Notify:FireClient(player, "You need " .. missing .. " more tickets")
	else
		s.tickets -= Rules.decorations[name].price
		setDecor(s, habitat, spot, name)
		Notify:FireClient(player, name .. " placed in your " .. habitat)
		updateLevel(player)
		publish(player)
		guide(player, "Tickets", "Decorate")
	end
end

local function undecorate(player, name, habitat)
	local s, placed = decorating(player, name, habitat)
	if not s then return end
	for i = Config.DecorPerHabitat, 1, -1 do -- the last one placed first
		if placed[tostring(i)] == name then
			setDecor(s, habitat, tostring(i), nil)
			s.tickets += Rules.refund(name)
			Notify:FireClient(player, name .. " removed: +" .. Rules.refund(name) .. " tickets")
			updateLevel(player)
			publish(player)
			return
		end
	end
end

local function buyEgg(player)
	local s = sessions[player]
	if not s then return end
	if #s.stored >= inventorySize(player) then
		Notify:FireClient(player, "Your inventory is full: sell an animal first")
		return
	end
	if not pay(player, s, Config.EggPrice) then return end
	local tier = Rules.hatch(rng:NextNumber(0, 100))
	local names = Rules.ofRarity(tier)
	local pick = names[rng:NextInteger(1, #names)] -- all the same odds, as the player's odds list says
	receive(player, s, pick, "Hatched: " .. pick .. " (" .. Config.Rarities[tier].name .. ")!")
end

Action.OnServerEvent:Connect(function(player, action, value, habitat)
	if action == "menu" then sendMenu(player)
	elseif action == "select" then selectSlot(player, value)
	elseif action == "buy" then buyAnimal(player, value)
	elseif action == "sell" then sellAnimal(player, value)
	elseif action == "store" then storeAnimal(player, value)
	elseif action == "place" then placeAnimal(player, value)
	elseif action == "decorate" then decorate(player, value, habitat)
	elseif action == "undecorate" then undecorate(player, value, habitat)
	elseif action == "expand" then expandHabitat(player, value, habitat)
	elseif action == "claimGift" then claimGift(player)
	elseif action == "skipGuide" then skipGuide(player)
	elseif action == "buyCoins" then buyCoins(player, value)
	elseif action == "testPass" then Passes.test(player, value) end
end)

local function addPrompt(part, name, objectText, actionText)
	local p = part:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt")
	p.Name = name p.ObjectText = objectText p.ActionText = actionText
	p.RequiresLineOfSight = false p.MaxActivationDistance = 10 p.HoldDuration = 0.2
	p.Parent = part
	return p
end
addPrompt(Hub.EggStore.BuyPrompt, "eggPrompt", "Animal Egg", "Hatch: " .. Config.EggPrice .. " coins").Triggered:Connect(buyEgg)
addPrompt(Hub.ExplorerShop.ShopPrompt, "shopPrompt", "Explorer Shop", "Open") -- the client opens the list

addPrompt(Hub.AnimalMarket.MarketPrompt, "marketPrompt", "Animal Market", "Sell animals") -- the client opens the list

Passes.start()
CoinPacks.start(giveCoins)
Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do task.spawn(onJoin, player) end
game:BindToClose(function()
	closing = true
	for player in table.clone(profiles) do task.spawn(onLeave, player) end
	while pending > 0 do task.wait() end
end)

local function makeDrop(player, unit, most)
	local count = 0
	for _, d in drops:GetChildren() do
		if d:GetAttribute("OwnerId") == player.UserId then count += 1 end
	end
	if count >= most then return end
	local angle = rng:NextNumber(0, 2 * math.pi)
	local pos = Wander.at(unit, workspace:GetServerTimeNow()) + Vector3.new(math.cos(angle), 0, math.sin(angle)) * rng:NextNumber(2.5, 4) + Vector3.yAxis
	local d = Instance.new("Part") d.Name = "Berry" d.Shape = Enum.PartType.Ball d.Size = Vector3.one * 1.4
	d.Position = pos d.Anchored = true d.CanCollide = false d.Material = Enum.Material.Neon
	d.Color = Config.Rarities[Rules.animals[unit.name].rarity].color
	d:SetAttribute("OwnerId", player.UserId)
	d:SetAttribute("Born", os.clock())
	d:SetAttribute("Value", Rules.berryValue(unit.name))
	d.Parent = drops
end

local function flat(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end

local lastSave, lastPeriod = os.clock(), shopPeriod()
while true do
	task.wait(0.15)
	for player, s in sessions do
		local limit, more = basket(player, s)
		for _, unit in s.units do
			if os.clock() >= unit.nextDrop then
				unit.nextDrop += Rules.dropSeconds(unit.name)
				makeDrop(player, unit, Config.MaxDropsPerPlot + more)
			end
		end
		Wander.update(s.units, workspace:GetServerTimeNow())
		local earned, visited = Visitors.update(s, unitNames(s))
		if visited then
			s.tickets += if Passes.has(player, "Tickets") then earned * 2 else earned
			publish(player)
			if s.tickets >= Config.Decorations[1].price then guide(player, "Tickets") end
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local here = if root and humanoid and humanoid.Health > 0 then root.Position else nil
		if here then
			-- set here, so it also covers respawns and passes that start or end while playing
			local speed = if Passes.has(player, "Speed") then Config.FastWalkSpeed else Config.WalkSpeed
			if humanoid.WalkSpeed ~= speed then humanoid.WalkSpeed = speed end
		end
		local changed = false
		player:SetAttribute("CarryLimit", limit)
		local autoCollect = Passes.has(player, "Collect")
		for _, d in drops:GetChildren() do
			if s.carryCount >= limit or not here and not autoCollect then break end
			if d:GetAttribute("OwnerId") ~= player.UserId then continue end
			if here and flat(d.Position, here) <= Config.PickupRadius
				or autoCollect and os.clock() - d:GetAttribute("Born") >= Config.AutoCollectSeconds then
				s.carryCount += 1
				s.carryValue += d:GetAttribute("Value")
				d:Destroy()
				changed = true
			end
		end
		if changed and s.carryCount >= Config.GuideBerries then guide(player, "Collect") end
		if here and s.carryCount > 0 and flat(sellPos, here) <= Config.SellRadius then
			-- only berries count double: refunds would make buying and selling free
			local double = Passes.has(player, "Coins")
			local earnings = if double then s.carryValue * 2 else s.carryValue
			s.coins += earnings
			Notify:FireClient(player, "Sold " .. s.carryCount .. " berries for " .. earnings .. " coins" .. (if double then " (x2)" else ""))
			s.carryCount, s.carryValue = 0, 0
			guide(player, "Collect", "Sell")
			changed = true
		end
		if changed then publish(player) end
	end
	if shopPeriod() ~= lastPeriod then
		lastPeriod = shopPeriod()
		for player in profiles do
			sendShop(player)
			Notify:FireClient(player, "The Explorer Shop has new animals!")
		end
	end
	if os.clock() - lastSave >= Config.AutosaveSeconds then
		lastSave = os.clock()
		-- also for players still in the menu, to keep their lock alive
		for player, profile in profiles do task.spawn(autosave, player, profile) end
	end
end

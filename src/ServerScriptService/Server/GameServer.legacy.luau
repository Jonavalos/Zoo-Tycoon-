local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rules = require(script.Parent.Rules)
local Saves = require(script.Parent.Saves)
local Notify = RS.Shared.Notify
-- what the client can ask for: "menu", "select" with a save slot, or "buy" with an animal
local Action = Instance.new("RemoteEvent") Action.Name = "Action" Action.Parent = RS.Shared
-- tells the client what each save slot holds, which opens the island menu
local Slots = Instance.new("RemoteEvent") Slots.Name = "Slots" Slots.Parent = RS.Shared
-- tells the client what is left in the shop and when it restocks
local Shop = Instance.new("RemoteEvent") Shop.Name = "Shop" Shop.Parent = RS.Shared
local World = workspace:WaitForChild("World")
local Islands, Hub = World.Islands, World.Hub
local IslandTemplate = game:GetService("ServerStorage").IslandTemplate
local Animals = RS.Animals
local sellPos = Hub.SellRing.SellZone.Position
local shopPos = Hub.ExplorerShop.ShopPrompt.Position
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
end

-- Animal models live in ReplicatedStorage.Animals and can be replaced there without code changes:
-- pivot on the ground, facing forward (-Z).
local function buildUnit(plot, index, name)
	local rarity = Config.Rarities[Rules.animals[name].rarity]
	local slot = plot.UnitSlots["Slot" .. index]
	local model = Animals[name]:Clone()
	model:PivotTo(CFrame.lookAt(slot.Position, slot.Position + plot.Floor.CFrame.LookVector))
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
	model.Parent = plot.Units
	return model
end

local function unitNames(s)
	local names = {}
	for i, unit in s.units do names[i] = unit.name end
	return names
end

-- Puts an animal in its habitat. Returns the outcome of Rules.place and the name of a replaced animal.
local function addAnimal(s, name)
	local outcome, position = Rules.place(unitNames(s), name)
	if outcome == "full" then return outcome end
	local habitat = Rules.animals[name].habitat
	local plot = s.island.Habitats[habitat]
	local replaced = position and s.units[position]
	local index = replaced and replaced.index
	if replaced then
		replaced.model:Destroy()
	else
		local used = {}
		for _, unit in s.units do
			if Rules.animals[unit.name].habitat == habitat then used[unit.index] = true end
		end
		index = 1
		while used[index] do index += 1 end
	end
	s.units[position or #s.units + 1] = {
		name = name, index = index, model = buildUnit(plot, index, name), nextDrop = os.clock() + Rules.dropSeconds(name),
	}
	return outcome, replaced and replaced.name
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
	return { version = 4, last = profile.last, slots = allSlots(profile), shop = profile.shop }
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
		list[i] = slot and { coins = slot.coins, units = #slot.units } or false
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
	local stock = Rules.stock(period)
	for name, amount in profile.shop.bought do
		if stock[name] then stock[name] = math.max(0, stock[name] - amount) end
	end
	return stock
end

local function sendShop(player)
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
	for _, plot in island.Habitats:GetChildren() do
		local folder = plot:FindFirstChild("Units") or Instance.new("Folder")
		folder.Name = "Units" folder:ClearAllChildren() folder.Parent = plot
	end
	local data = profile.slots[tostring(slot)] or {}
	local s = {
		slot = slot, island = island, units = {}, coins = data.coins or Config.StartCoins,
		carryCount = data.carryCount or 0, carryValue = data.carryValue or 0,
	}
	for _, saved in data.units or { Config.StarterAnimal } do
		local name = Rules.fromSave(saved)
		if name then addAnimal(s, name) end
	end
	profile.session, profile.last = s, slot
	sessions[player] = s
	island.Entry.Board.Sign.Text.Text = player.DisplayName .. "'s Island " .. slot
	publish(player)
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
	profiles[player] = { save = saveSession, slots = slots, last = data.last or 1, shop = data.shop or {}, nextSwitch = 0 }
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
	if profile.session then removeIsland(profile.session.island) end
	pending += 1
	saves:save(profile.save, function() return saveData(profile) end, true)
	pending -= 1
end

local function pay(player, s, cost)
	if s.coins < cost then
		Notify:FireClient(player, "You need " .. (cost - s.coins) .. " more coins")
		return false
	end
	s.coins -= cost
	return true
end

local function announce(player, text, outcome, replaced)
	if outcome == "swapped" then text ..= " It replaced your " .. replaced end
	Notify:FireClient(player, text)
end

local function buyAnimal(player, name)
	local profile, s = profiles[player], sessions[player]
	if not s or type(name) ~= "string" or not Rules.animals[name] then return end
	local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	if not root or (root.Position - shopPos).Magnitude > Config.ShopRange then return end
	if (stockLeft(profile)[name] or 0) < 1 then
		Notify:FireClient(player, name .. " is out of stock")
		sendShop(player)
		return
	end
	if Rules.place(unitNames(s), name) == "full" then
		Notify:FireClient(player, "Your " .. Rules.animals[name].habitat .. " is full of equal or better animals")
		return
	end
	if not pay(player, s, Rules.price(name)) then return end
	local bought = profile.shop.bought
	bought[name] = (bought[name] or 0) + 1
	announce(player, "New animal: " .. name .. "!", addAnimal(s, name))
	publish(player)
	sendShop(player)
end

local function buyEgg(player)
	local s = sessions[player]
	if not s or not pay(player, s, Config.EggPrice) then return end
	local tier = Rules.hatch(rng:NextNumber(0, 100))
	local names = Rules.ofRarity(tier)
	rng:Shuffle(names)
	-- of the animals with this rarity, prefer one that has room
	local pick = names[1]
	for _, wanted in { "swapped", "added" } do
		for _, name in names do
			if Rules.place(unitNames(s), name) == wanted then pick = name break end
		end
	end
	local text = "Hatched: " .. pick .. " (" .. Config.Rarities[tier].name .. ")!"
	local outcome, replaced = addAnimal(s, pick)
	if outcome == "full" then text ..= " Its habitat is full of equal or better animals" end
	announce(player, text, outcome, replaced)
	publish(player)
end

Action.OnServerEvent:Connect(function(player, action, value)
	if action == "menu" then sendMenu(player)
	elseif action == "select" then selectSlot(player, value)
	elseif action == "buy" then buyAnimal(player, value) end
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

Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do task.spawn(onJoin, player) end
game:BindToClose(function()
	closing = true
	for player in table.clone(profiles) do task.spawn(onLeave, player) end
	while pending > 0 do task.wait() end
end)

local function makeDrop(player, unit)
	local count = 0
	for _, d in drops:GetChildren() do
		if d:GetAttribute("OwnerId") == player.UserId then count += 1 end
	end
	if count >= Config.MaxDropsPerPlot then return end
	local pos = unit.model:GetPivot() * CFrame.new(rng:NextNumber(-3, 3), 1, rng:NextNumber(-5.5, -3.5))
	local d = Instance.new("Part") d.Name = "Berry" d.Shape = Enum.PartType.Ball d.Size = Vector3.one * 1.4
	d.Position = pos.Position d.Anchored = true d.CanCollide = false d.Material = Enum.Material.Neon
	d.Color = Config.Rarities[Rules.animals[unit.name].rarity].color
	d:SetAttribute("OwnerId", player.UserId)
	d:SetAttribute("Value", Rules.berryValue(unit.name))
	d.Parent = drops
end

local function flat(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end

local lastSave, lastPeriod = os.clock(), shopPeriod()
while true do
	task.wait(0.15)
	for player, s in sessions do
		for _, unit in s.units do
			if os.clock() >= unit.nextDrop then
				unit.nextDrop += Rules.dropSeconds(unit.name)
				makeDrop(player, unit)
			end
		end
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not root or not humanoid or humanoid.Health <= 0 then continue end
		local changed = false
		for _, d in drops:GetChildren() do
			if s.carryCount >= Config.CarryLimit then break end
			if d:GetAttribute("OwnerId") == player.UserId and flat(d.Position, root.Position) <= Config.PickupRadius then
				s.carryCount += 1
				s.carryValue += d:GetAttribute("Value")
				d:Destroy()
				changed = true
			end
		end
		if s.carryCount > 0 and flat(sellPos, root.Position) <= Config.SellRadius then
			s.coins += s.carryValue
			Notify:FireClient(player, "Sold " .. s.carryCount .. " berries for " .. s.carryValue .. " coins")
			s.carryCount, s.carryValue = 0, 0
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

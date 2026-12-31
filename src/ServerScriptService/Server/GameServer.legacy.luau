local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Notify = RS.Shared.Notify
local World = workspace:WaitForChild("World")
local Plots, Hub = World.Plots, World.Hub
local sellPos = Hub.SellRing.SellZone.Position
local drops = Instance.new("Folder") drops.Name = "Drops" drops.Parent = workspace

local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, Config.DataStoreName)
if not ok then store = nil end
local sessions = {}
local rng = Random.new()
local bodyColors = { [1] = Color3.fromRGB(60, 200, 185), [2] = Color3.fromRGB(70, 150, 235), [3] = Color3.fromRGB(255, 190, 50) }

local function price(base, session)
	return math.floor(base * Config.PriceGrowth ^ math.max(#session.units - 1, 0))
end

local function publish(player)
	local s = sessions[player]
	if not s then return end
	player:SetAttribute("Coins", s.coins)
	player:SetAttribute("Carry", s.carryCount)
	player:SetAttribute("Units", #s.units)
	player:SetAttribute("EggPrice", price(Config.EggPrice, s))
	player:SetAttribute("UnitPrice", price(Config.UnitPrice, s))
end

-- placeholder unit until the Aggy mesh arrives in the visuals step
local function buildUnit(plot, index, value)
	local slot = plot.UnitSlots["Slot" .. index]
	local front = plot.Floor.CFrame.LookVector
	local base = CFrame.lookAt(slot.Position, slot.Position + front)
	local model = Instance.new("Model") model.Name = "Unit" .. index
	model:SetAttribute("Value", value)
	local function blob(name, size, offset, color)
		local p = Instance.new("Part") p.Name = name p.Size = size p.CFrame = base * offset p.Color = color
		p.Anchored = true p.CanCollide = false p.Material = Enum.Material.SmoothPlastic
		local m = Instance.new("SpecialMesh") m.MeshType = Enum.MeshType.Sphere m.Parent = p
		p.Parent = model
		return p
	end
	local body = bodyColors[value] or bodyColors[1]
	model.PrimaryPart = blob("Body", Vector3.new(4, 4.6, 4), CFrame.new(0, 2.6, 0), body)
	blob("Belly", Vector3.new(2.8, 2.8, 1), CFrame.new(0, 2, -1.7), Color3.fromRGB(255, 210, 170))
	blob("Snout", Vector3.new(2.6, 1.4, 1.8), CFrame.new(0, 3.4, -2), body)
	for side = -1, 1, 2 do
		blob("Eye", Vector3.new(1, 1.2, 0.6), CFrame.new(side * 0.9, 4.3, -1.6), Color3.fromRGB(30, 30, 35))
		blob("Foot", Vector3.new(1.4, 0.8, 1.8), CFrame.new(side * 1.1, 0.4, -0.4), body)
	end
	blob("Tail", Vector3.new(1.6, 1.6, 3), CFrame.new(0, 1.2, 2.4), body)
	model.Parent = plot.Units
end

local function addUnit(player, value)
	local s = sessions[player]
	table.insert(s.units, value)
	buildUnit(s.plot, #s.units, value)
	publish(player)
end

local function setSign(plot, text)
	plot.Entrance.Board.Sign.Text.Text = text
end

local function freePlot()
	for i = 1, #Plots:GetChildren() do
		local plot = Plots["Plot" .. i]
		if not plot:GetAttribute("OwnerId") then return plot end
	end
end

local function load(player)
	if not store then return nil, false end
	for attempt = 1, 3 do
		local success, data = pcall(store.GetAsync, store, "User_" .. player.UserId)
		if success then return data, true end
		warn("Load failed (attempt " .. attempt .. "): " .. tostring(data))
		task.wait(attempt)
	end
	return nil, false
end

local function save(player)
	local s = sessions[player]
	-- never overwrite saved progress if it could not be loaded
	if not s or not s.canSave then return end
	local data = { version = 1, coins = s.coins, units = table.clone(s.units), carryCount = s.carryCount, carryValue = s.carryValue }
	local success, err = pcall(store.UpdateAsync, store, "User_" .. player.UserId, function()
		return data, { player.UserId }
	end)
	if not success then warn("Save failed: " .. tostring(err)) end
end

local function onJoin(player)
	if sessions[player] then return end
	local data, canSave = load(player)
	if not player.Parent or sessions[player] then return end
	local plot = freePlot()
	if not plot then
		Notify:FireClient(player, "All habitats are taken on this server")
		return
	end
	plot:SetAttribute("OwnerId", player.UserId)
	local folder = Instance.new("Folder") folder.Name = "Units" folder.Parent = plot
	local s = {
		plot = plot, canSave = canSave, units = {}, nextDrop = os.clock() + Config.DropInterval,
		coins = data and data.coins or Config.StartCoins,
		carryCount = data and data.carryCount or 0,
		carryValue = data and data.carryValue or 0,
	}
	sessions[player] = s
	player:SetAttribute("Habitat", plot:GetAttribute("Theme"))
	setSign(plot, player.DisplayName .. "'s " .. plot:GetAttribute("Theme"))
	local saved = data and data.units or { Config.ShopUnitValue }
	for i = 1, math.min(#saved, Config.MaxUnits) do
		addUnit(player, saved[i])
	end
	publish(player)
	if not canSave then
		Notify:FireClient(player, "Saving is off for this session")
	end
end

local function onLeave(player)
	local s = sessions[player]
	if not s then return end
	save(player)
	sessions[player] = nil
	s.plot.Units:Destroy()
	for _, d in drops:GetChildren() do
		if d:GetAttribute("OwnerId") == player.UserId then d:Destroy() end
	end
	setSign(s.plot, s.plot:GetAttribute("Theme") .. " Habitat")
	s.plot:SetAttribute("OwnerId", nil)
end

local function buy(player, kind)
	local s = sessions[player]
	if not s then return end
	if #s.units >= Config.MaxUnits then
		Notify:FireClient(player, "Your habitat is full (" .. Config.MaxUnits .. "/" .. Config.MaxUnits .. ")")
		return
	end
	local cost = price(kind == "egg" and Config.EggPrice or Config.UnitPrice, s)
	if s.coins < cost then
		Notify:FireClient(player, "You need " .. (cost - s.coins) .. " more coins")
		return
	end
	s.coins -= cost
	local value = Config.ShopUnitValue
	if kind == "egg" then
		local roll, total = rng:NextNumber(0, 100), 0
		for _, outcome in Config.EggOutcomes do
			total += outcome.chance
			value = outcome.value
			if roll <= total then break end
		end
	end
	addUnit(player, value)
	Notify:FireClient(player, (kind == "egg" and "Your egg hatched" or "New Aggy") .. "! It earns " .. value .. " per drop")
end

local function addPrompt(part, objectText, kind)
	local p = part:FindFirstChildOfClass("ProximityPrompt") or Instance.new("ProximityPrompt")
	p.Name = kind .. "Prompt" p.ObjectText = objectText p.ActionText = "Buy"
	p.RequiresLineOfSight = false p.MaxActivationDistance = 10 p.HoldDuration = 0.2
	p.Parent = part
	p.Triggered:Connect(function(player) buy(player, kind) end)
end
addPrompt(Hub.EggStore.BuyPrompt, "Aggy Egg", "egg")
addPrompt(Hub.ExplorerShop.ShopPrompt, "Aggy", "unit")

Players.PlayerAdded:Connect(onJoin)
Players.PlayerRemoving:Connect(onLeave)
for _, player in Players:GetPlayers() do task.spawn(onJoin, player) end
game:BindToClose(function()
	local pending = 0
	for player in sessions do
		pending += 1
		task.spawn(function() save(player) pending -= 1 end)
	end
	while pending > 0 do task.wait() end
end)

local function makeDrop(player, s, index)
	local count = 0
	for _, d in drops:GetChildren() do
		if d:GetAttribute("OwnerId") == player.UserId then count += 1 end
	end
	if count >= Config.MaxDropsPerPlot then return end
	local unit = s.plot.Units:FindFirstChild("Unit" .. index)
	if not unit then return end
	local pos = unit.PrimaryPart.CFrame * CFrame.new(rng:NextNumber(-3, 3), -1.6, rng:NextNumber(-5.5, -3.5))
	local d = Instance.new("Part") d.Name = "Berry" d.Shape = Enum.PartType.Ball d.Size = Vector3.one * 1.4
	d.Position = pos.Position d.Anchored = true d.CanCollide = false d.Material = Enum.Material.Neon
	d.Color = bodyColors[s.units[index]] or bodyColors[1]
	d:SetAttribute("OwnerId", player.UserId)
	d:SetAttribute("Value", s.units[index])
	d.Parent = drops
end

local function flat(a, b) return Vector3.new(a.X - b.X, 0, a.Z - b.Z).Magnitude end

local lastSave = os.clock()
while true do
	task.wait(0.15)
	for player, s in sessions do
		if os.clock() >= s.nextDrop then
			s.nextDrop = os.clock() + Config.DropInterval
			for i = 1, #s.units do makeDrop(player, s, i) end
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
	if os.clock() - lastSave >= Config.AutosaveSeconds then
		lastSave = os.clock()
		for player in sessions do task.spawn(save, player) end
	end
end

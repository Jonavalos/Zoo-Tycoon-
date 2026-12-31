local Players = game:GetService("Players")
local DataStoreService = game:GetService("DataStoreService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Rules = require(script.Parent.Rules)
local Saves = require(script.Parent.Saves)
local Notify = RS.Shared.Notify
-- what the client can ask for: "merge" or "combine"
local Action = Instance.new("RemoteEvent") Action.Name = "Action" Action.Parent = RS.Shared
local World = workspace:WaitForChild("World")
local Plots, Hub = World.Plots, World.Hub
local sellPos = Hub.SellRing.SellZone.Position
local drops = Instance.new("Folder") drops.Name = "Drops" drops.Parent = workspace

local ok, store = pcall(DataStoreService.GetDataStore, DataStoreService, Config.DataStoreName)
if not ok then store = nil end
local saves = Saves.new(store)
local sessions = {}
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
	player:SetAttribute("EggPrice", Rules.price(Config.EggPrice, #s.units))
	player:SetAttribute("UnitPrice", Rules.price(Config.UnitPrice, #s.units))
	player:SetAttribute("MergeTier", Rules.mergeable(s.units) or 0)
	player:SetAttribute("Multiplier", Rules.multiplier(s.combines))
	player:SetAttribute("NextMultiplier", Rules.multiplier(s.combines + 1))
	player:SetAttribute("CombineCost", Rules.combineCost(s.combines))
end

-- placeholder unit until the Aggy mesh arrives in the visuals step
local function buildUnit(plot, index, tier)
	local rarity = Config.Rarities[tier]
	local slot = plot.UnitSlots["Slot" .. index]
	local front = plot.Floor.CFrame.LookVector
	local base = CFrame.lookAt(slot.Position, slot.Position + front)
	local model = Instance.new("Model") model.Name = "Unit" .. index
	model:SetAttribute("Tier", tier)
	local function blob(name, size, offset, color)
		local p = Instance.new("Part") p.Name = name p.Size = size p.CFrame = base * offset p.Color = color
		p.Anchored = true p.CanCollide = false p.Material = Enum.Material.SmoothPlastic
		local m = Instance.new("SpecialMesh") m.MeshType = Enum.MeshType.Sphere m.Parent = p
		p.Parent = model
		return p
	end
	local body = rarity.color
	model.PrimaryPart = blob("Body", Vector3.new(4, 4.6, 4), CFrame.new(0, 2.6, 0), body)
	blob("Belly", Vector3.new(2.8, 2.8, 1), CFrame.new(0, 2, -1.7), Color3.fromRGB(255, 210, 170))
	blob("Snout", Vector3.new(2.6, 1.4, 1.8), CFrame.new(0, 3.4, -2), body)
	for side = -1, 1, 2 do
		blob("Eye", Vector3.new(1, 1.2, 0.6), CFrame.new(side * 0.9, 4.3, -1.6), Color3.fromRGB(30, 30, 35))
		blob("Foot", Vector3.new(1.4, 0.8, 1.8), CFrame.new(side * 1.1, 0.4, -0.4), body)
	end
	blob("Tail", Vector3.new(1.6, 1.6, 3), CFrame.new(0, 1.2, 2.4), body)
	local tag = Instance.new("BillboardGui") tag.Name = "Rarity" tag.Size = UDim2.fromScale(6, 1.2)
	tag.StudsOffset = Vector3.new(0, 3.6, 0) tag.MaxDistance = 70 tag.Parent = model.PrimaryPart
	local text = Instance.new("TextLabel") text.Size = UDim2.fromScale(1, 1) text.BackgroundTransparency = 1
	text.Text = rarity.name text.TextColor3 = rarity.color text.TextStrokeTransparency = 0.3
	text.Font = Enum.Font.FredokaOne text.TextScaled = true text.Parent = tag
	model.Parent = plot.Units
end

local function setUnits(player, units)
	local s = sessions[player]
	s.units = units
	s.plot.Units:ClearAllChildren()
	for i, tier in units do buildUnit(s.plot, i, tier) end
	publish(player)
end

local function clearDrops(player)
	for _, d in drops:GetChildren() do
		if d:GetAttribute("OwnerId") == player.UserId then d:Destroy() end
	end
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

local saveOffMessages = {
	locked = "Your progress is still open on another server. Saving is off: rejoin in a few minutes",
	lost = "Your progress was opened on another server. Saving is off: please rejoin",
}
local function notifySaveOff(player, status)
	Notify:FireClient(player, saveOffMessages[status] or "Saving is off for this session")
end

local function snapshot(s)
	return {
		version = 2, coins = s.coins, units = table.clone(s.units), combines = s.combines,
		carryCount = s.carryCount, carryValue = s.carryValue,
	}
end

local function autosave(player, s)
	if s.save.status ~= "ready" then return end
	saves:save(s.save, function() return snapshot(s) end)
	if s.save.status == "lost" and sessions[player] == s then notifySaveOff(player, "lost") end
end

local function startSession(player)
	local function stillHere() return player.Parent ~= nil and not closing end
	local data, saveSession = saves:load(player.UserId, stillHere, function()
		Notify:FireClient(player, "Finishing your last save...")
	end)
	local plot = stillHere() and freePlot()
	if not plot then
		saves:save(saveSession, nil, true) -- free the lock, keep the stored progress
		if stillHere() then Notify:FireClient(player, "All habitats are taken on this server") end
		return
	end
	plot:SetAttribute("OwnerId", player.UserId)
	local folder = Instance.new("Folder") folder.Name = "Units" folder.Parent = plot
	local s = {
		plot = plot, save = saveSession, units = {}, nextDrop = os.clock() + Config.DropInterval,
		coins = data and data.coins or Config.StartCoins,
		combines = data and data.combines or 0,
		carryCount = data and data.carryCount or 0,
		carryValue = data and data.carryValue or 0,
	}
	sessions[player] = s
	player:SetAttribute("Habitat", plot:GetAttribute("Theme"))
	setSign(plot, player.DisplayName .. "'s " .. plot:GetAttribute("Theme"))
	-- version 1 stored coins per drop (1 to 3), which read as the first three rarities
	local saved, units = data and data.units or { Config.ShopTier }, {}
	for i = 1, math.min(#saved, Config.MaxUnits) do
		units[i] = math.clamp(saved[i], 1, #Config.Rarities)
	end
	setUnits(player, units)
	if saveSession.status ~= "ready" then notifySaveOff(player, saveSession.status) end
end

local function onJoin(player)
	if sessions[player] or joining[player] then return end
	joining[player] = true
	pending += 1
	local success, err = pcall(startSession, player)
	pending -= 1
	joining[player] = nil
	if not success then warn("Join failed: " .. tostring(err)) end
end

local function onLeave(player)
	local s = sessions[player]
	if not s then return end
	-- free the habitat first: the final save can take a while
	sessions[player] = nil
	s.plot.Units:Destroy()
	clearDrops(player)
	setSign(s.plot, s.plot:GetAttribute("Theme") .. " Habitat")
	s.plot:SetAttribute("OwnerId", nil)
	pending += 1
	saves:save(s.save, function() return snapshot(s) end, true)
	pending -= 1
end

local function buy(player, kind)
	local s = sessions[player]
	if not s then return end
	if #s.units >= Config.MaxUnits and Rules.mergeable(s.units) then
		Notify:FireClient(player, "Your habitat is full: merge your matching Aggys first")
		return
	end
	local cost = Rules.price(kind == "egg" and Config.EggPrice or Config.UnitPrice, #s.units)
	if s.coins < cost then
		Notify:FireClient(player, "You need " .. (cost - s.coins) .. " more coins")
		return
	end
	local tier = if kind == "egg" then Rules.hatch(rng:NextNumber(0, 100)) else Config.ShopTier
	local units, outcome, other = Rules.add(s.units, tier)
	if outcome == "discarded" and kind ~= "egg" then
		Notify:FireClient(player, "Your habitat is full of better Aggys")
		return
	end
	s.coins -= cost
	setUnits(player, units)
	local message = (kind == "egg" and "Hatched: " or "New Aggy: ") .. Config.Rarities[tier].name .. "!"
	if outcome == "merged" then
		message ..= " Merged into " .. Config.Rarities[other + 1].name
	elseif outcome == "swapped" then
		message ..= " It replaced your " .. Config.Rarities[other].name
	elseif outcome == "discarded" then
		message ..= " Your habitat is full of better Aggys"
	end
	Notify:FireClient(player, message)
end

local function merge(player)
	local s = sessions[player]
	local tier = s and Rules.mergeable(s.units)
	if not tier then return end
	setUnits(player, Rules.merge(s.units, tier))
	Notify:FireClient(player, "Merged into " .. Config.Rarities[tier + 1].name .. "!")
end

local function combine(player)
	local s = sessions[player]
	if not s then return end
	local cost = Rules.combineCost(s.combines)
	if s.coins < cost then
		Notify:FireClient(player, "Combine needs " .. (cost - s.coins) .. " more coins")
		return
	end
	s.combines += 1
	s.coins, s.carryCount, s.carryValue = Config.StartCoins, 0, 0
	clearDrops(player)
	setUnits(player, { Config.ShopTier }) -- always leave a starter unit
	Notify:FireClient(player, "Combined! Every sale now pays x" .. Rules.multiplier(s.combines))
	autosave(player, s)
end

Action.OnServerEvent:Connect(function(player, action)
	if action == "merge" then merge(player) elseif action == "combine" then combine(player) end
end)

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
	closing = true
	for player in table.clone(sessions) do task.spawn(onLeave, player) end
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
	local rarity = Config.Rarities[s.units[index]]
	local pos = unit.PrimaryPart.CFrame * CFrame.new(rng:NextNumber(-3, 3), -1.6, rng:NextNumber(-5.5, -3.5))
	local d = Instance.new("Part") d.Name = "Berry" d.Shape = Enum.PartType.Ball d.Size = Vector3.one * 1.4
	d.Position = pos.Position d.Anchored = true d.CanCollide = false d.Material = Enum.Material.Neon
	d.Color = rarity.color
	d:SetAttribute("OwnerId", player.UserId)
	d:SetAttribute("Value", rarity.value)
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
			local earned = math.floor(s.carryValue * Rules.multiplier(s.combines))
			s.coins += earned
			Notify:FireClient(player, "Sold " .. s.carryCount .. " berries for " .. earned .. " coins")
			s.carryCount, s.carryValue = 0, 0
			changed = true
		end
		if changed then publish(player) end
	end
	if os.clock() - lastSave >= Config.AutosaveSeconds then
		lastSave = os.clock()
		for player, s in sessions do task.spawn(autosave, player, s) end
	end
end

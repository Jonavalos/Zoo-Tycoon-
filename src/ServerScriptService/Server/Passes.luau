-- Upgrades bought with Robux. Ownership is asked to Roblox and never saved, because it can end
-- (free trials, refunds). Each player's attributes, such as "PassSpeed", only inform their screen.
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local Passes = {}
local REFRESH_SECONDS = 60
local BOUGHT_SECONDS = 300 -- after a purchase, time in which an outdated "not owned" is ignored
local owned = {}  -- player -> key -> true
local bought = {} -- player -> key -> time of the purchase

-- Never yields, so the game loop can use it.
function Passes.has(player, key)
	return owned[player] ~= nil and owned[player][key] == true
end

local function set(player, key, value)
	owned[player][key] = value or nil
	player:SetAttribute("Pass" .. key, value or nil)
end

local function refresh(player)
	for _, pass in Config.Passes do
		if pass.id == 0 then continue end
		-- if Roblox does not answer, keep what was known
		local success, owns = pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, pass.id)
		if not owned[player] then return end -- left while waiting
		local recent = os.clock() - (bought[player][pass.key] or -math.huge) < BOUGHT_SECONDS
		if success and (owns or not recent) then set(player, pass.key, owns) end
	end
end

-- Studio only: turns on or off an upgrade that has no game pass yet.
function Passes.test(player, key)
	if not RunService:IsStudio() or not owned[player] then return end
	for _, pass in Config.Passes do
		if pass.key == key and pass.id == 0 then set(player, key, not Passes.has(player, key)) end
	end
end

local function onJoin(player)
	if owned[player] then return end
	owned[player], bought[player] = {}, {}
	refresh(player)
end

function Passes.start()
	Players.PlayerAdded:Connect(onJoin)
	Players.PlayerRemoving:Connect(function(player) owned[player], bought[player] = nil, nil end)
	for _, player in Players:GetPlayers() do task.spawn(onJoin, player) end
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, id, success)
		if not success or not owned[player] then return end
		for _, pass in Config.Passes do
			if pass.id == id then
				bought[player][pass.key] = os.clock()
				set(player, pass.key, true)
				RS.Shared.Notify:FireClient(player, pass.name .. " is active. Thank you!")
			end
		end
	end)
	task.spawn(function()
		while true do
			task.wait(REFRESH_SECONDS)
			for player in table.clone(owned) do task.spawn(refresh, player) end
		end
	end)
end

return Passes

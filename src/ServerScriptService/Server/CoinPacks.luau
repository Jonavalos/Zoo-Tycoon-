-- Coins bought with Robux. Roblox repeats a receipt until it is answered with PurchaseGranted,
-- so the coins are only confirmed once they are saved.
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local PolicyService = game:GetService("PolicyService")
local RunService = game:GetService("RunService")
local RS = game:GetService("ReplicatedStorage")
local Config = require(RS.Shared.Config)
local CoinPacks = {}
local give

-- Coins can buy eggs, which are random: some countries do not allow paying for that.
-- The attribute tells the player's screen whether to show the packs.
local allowed = {}
local function checkPolicy(player)
	for attempt = 1, 3 do
		local success, policy = pcall(PolicyService.GetPolicyInfoForPlayerAsync, PolicyService, player)
		if player.Parent == nil then return end
		if success then
			allowed[player] = not policy.ArePaidRandomItemsRestricted or nil
			player:SetAttribute("CoinPacks", allowed[player])
			return
		end
		task.wait(2 ^ attempt)
	end
end

function CoinPacks.prompt(player, key)
	if not allowed[player] then return end
	for _, pack in Config.CoinPacks do
		if pack.key ~= key then continue end
		if pack.id ~= 0 then MarketplaceService:PromptProductPurchase(player, pack.id)
		elseif RunService:IsStudio() then give(player, pack, HttpService:GenerateGUID(false)) end
	end
end

-- giveCoins(player, pack, purchaseId) yields and returns whether the coins are saved.
function CoinPacks.start(giveCoins)
	give = giveCoins
	MarketplaceService.ProcessReceipt = function(receipt)
		local player = Players:GetPlayerByUserId(receipt.PlayerId)
		for _, pack in Config.CoinPacks do
			if player and pack.id ~= 0 and pack.id == receipt.ProductId and give(player, pack, receipt.PurchaseId) then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
		end
		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	Players.PlayerAdded:Connect(checkPolicy)
	Players.PlayerRemoving:Connect(function(player) allowed[player] = nil end)
	for _, player in Players:GetPlayers() do task.spawn(checkPolicy, player) end
end

return CoinPacks

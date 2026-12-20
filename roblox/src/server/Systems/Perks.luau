--!strict
-- Les pass achetés (Game Pass). Le serveur demande à Roblox, garde la réponse, et la met à
-- jour quand le joueur achète un pass en jeu. Un pass dont l'identifiant vaut 0 n'existe pas
-- encore : personne ne l'a.

local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared").Config)

local PASSES = Config.PASSES :: { [string]: number }

local Perks = {}

local owned: { [Player]: { [string]: boolean } } = {}
local changedCallbacks: { (Player) -> () } = {}

local function owns(player: Player, passId: number): boolean
	if passId == 0 then
		return false
	end
	for attempt = 1, 3 do
		local ok, result =
			pcall(MarketplaceService.UserOwnsGamePassAsync, MarketplaceService, player.UserId, passId)
		if ok then
			return result == true
		end
		task.wait(attempt)
	end
	return false
end

function Perks.of(player: Player): { [string]: boolean }
	return owned[player] or {}
end

function Perks.onChanged(fn: (Player) -> ())
	table.insert(changedCallbacks, fn)
end

local function fire(player: Player)
	for _, fn in changedCallbacks do
		task.spawn(fn, player)
	end
end

local function load(player: Player)
	local perks: { [string]: boolean } = {}
	for id, passId in PASSES do
		perks[id] = owns(player, passId)
	end
	if player.Parent == Players then
		owned[player] = perks
		fire(player)
	end
end

-- Le joueur demande à acheter un pass : Roblox affiche sa fenêtre d'achat.
function Perks.prompt(player: Player, id: string)
	local passId = PASSES[id]
	if typeof(passId) == "number" and passId ~= 0 then
		MarketplaceService:PromptGamePassPurchase(player, passId)
	end
end

function Perks.start()
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(function(player)
		owned[player] = nil
	end)
	MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, passId, purchased)
		if not purchased or owned[player] == nil then
			return
		end
		for id, pid in PASSES do
			if pid == passId then
				owned[player][id] = true
				fire(player)
			end
		end
	end)
end

return Perks

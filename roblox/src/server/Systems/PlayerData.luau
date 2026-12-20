--!strict
-- Sauvegarde des joueurs avec ProfileStore (loleris, licence Apache 2.0, dans Vendor/) :
-- verrou de session (un seul serveur écrit une sauvegarde à la fois), sauvegarde automatique,
-- réessais, et sauvegarde à la fermeture du serveur. On ne touche jamais à DataStoreService
-- directement.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local ProfileStore = require(script.Parent.Parent.Vendor.ProfileStore)
local Shared = ReplicatedStorage:WaitForChild("Shared")
local Atelier = require(Shared.Rules.Atelier)
local Config = require(Shared.Config)
local Types = require(Shared.Rules.Types)

type State = Types.State

local PlayerData = {}

-- La sauvegarde d'un joueur qui n'a jamais joué. La graine est tirée à sa première connexion.
local TEMPLATE: any = Atelier.newState(1)

-- En test dans Studio sans accès aux API, ProfileStore bascule tout seul sur une sauvegarde
-- factice ; on peut aussi la forcer ici.
local USE_MOCK = false

local store = ProfileStore.New(Config.STORE_NAME, TEMPLATE)
if USE_MOCK and RunService:IsStudio() then
	store = store.Mock
end

local profiles: { [Player]: any } = {}
local loadedCallbacks: { (Player, State) -> () } = {}
local releasingCallbacks: { (Player, State) -> () } = {}

function PlayerData.get(player: Player): State?
	local p = profiles[player]
	return if p ~= nil then p.Data :: State else nil
end

-- Appelé quand la sauvegarde d'un joueur est prête.
function PlayerData.onLoaded(fn: (Player, State) -> ())
	table.insert(loadedCallbacks, fn)
end

-- Appelé juste avant que la sauvegarde d'un joueur soit relâchée (départ, fermeture).
function PlayerData.onReleasing(fn: (Player, State) -> ())
	table.insert(releasingCallbacks, fn)
end

local function load(player: Player)
	local profile = store:StartSessionAsync("Player_" .. player.UserId, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})
	if profile == nil then
		-- Roblox n'a pas répondu, ou le joueur est déjà parti : on ne joue jamais sans sauvegarde.
		if player.Parent == Players then
			player:Kick("Ta sauvegarde n'a pas pu être chargée. Reviens dans un instant.")
		end
		return
	end
	profile:AddUserId(player.UserId) -- RGPD : permet d'effacer les données sur demande
	profile:Reconcile() -- ajoute les nouveaux champs aux vieilles sauvegardes

	profile.OnSessionEnd:Connect(function()
		profiles[player] = nil
		if player.Parent == Players then
			player:Kick("Ta partie a été ouverte ailleurs. Reviens dans un instant.")
		end
	end)

	if player.Parent ~= Players then
		profile:EndSession()
		return
	end
	profiles[player] = profile
	for _, fn in loadedCallbacks do
		task.spawn(fn, player, profile.Data :: State)
	end
end

local function release(player: Player)
	local profile = profiles[player]
	if profile == nil then
		return
	end
	for _, fn in releasingCallbacks do
		local ok, err = pcall(fn, player, profile.Data :: State)
		if not ok then
			warn("[PlayerData] " .. tostring(err))
		end
	end
	profiles[player] = nil
	profile:EndSession()
end

function PlayerData.start()
	for _, player in Players:GetPlayers() do
		task.spawn(load, player)
	end
	Players.PlayerAdded:Connect(load)
	Players.PlayerRemoving:Connect(release)
end

return PlayerData

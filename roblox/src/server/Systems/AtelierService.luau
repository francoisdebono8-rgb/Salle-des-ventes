--!strict
-- Le serveur de l'atelier : reçoit les actions des joueurs, les vérifie, les passe aux règles
-- (Atelier.apply) et renvoie au joueur les événements et l'état visible. Il fait aussi avancer
-- le temps (revenus du mur, horloge de Vautrin) chaque seconde.
--
-- Le client ne décide de rien : il demande. Tout ce qui arrive par le réseau est vérifié ici
-- (type, taille, débit), puis encore par les règles.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Atelier = require(Shared.Rules.Atelier)
local View = require(Shared.Rules.View)
local Types = require(Shared.Rules.Types)
local Config = require(Shared.Config)
local Net = require(Shared.Net)
local PlayerData = require(script.Parent.PlayerData)
local Perks = require(script.Parent.Perks)

type State = Types.State
type Event = Types.Event

local AtelierService = {}

-- Les actions qu'un joueur a le droit d'envoyer, et les champs qu'elles portent.
local ALLOWED: { [string]: boolean } = {
	choose_place = true,
	buy_lot = true,
	refresh_etal = true,
	scrub = true,
	sell = true,
	hang = true,
	unhang = true,
	buy_tool = true,
	pay_vautrin = true,
}
-- Les actions dont le résultat change beaucoup l'écran : on renvoie tout l'état visible.
local FULL_VIEW: { [string]: boolean } = {
	choose_place = true,
	buy_lot = true,
	refresh_etal = true,
	sell = true,
	hang = true,
	unhang = true,
	buy_tool = true,
	pay_vautrin = true,
}

type Budget = { second: number, actions: number, cells: number }
local budgets: { [Player]: Budget } = {}

local function ctxFor(player: Player): Types.Context
	return { now = os.time(), perks = Perks.of(player) }
end

local function send(player: Player, s: State, events: { Event }, full: boolean)
	local ctx = ctxFor(player)
	local out: { Event } = {}
	for _, e in events do
		table.insert(out, View.event(s, e, ctx))
	end
	Net.update():FireClient(player, out, if full then View.state(s, ctx) else nil)
end

-- Vrai si le joueur reste sous le débit autorisé.
local function withinBudget(player: Player, cells: number): boolean
	local now = os.clock()
	local b = budgets[player]
	if b == nil or now - b.second >= 1 then
		b = { second = now, actions = 0, cells = 0 }
		budgets[player] = b
	end
	b.actions += 1
	b.cells += cells
	return b.actions <= Config.MAX_ACTIONS_PER_SECOND and b.cells <= Config.MAX_SCRUB_CELLS_PER_SECOND
end

-- Ne garde que des champs simples et attendus ; tout le reste est jeté.
local function sanitize(raw: unknown): Types.Action?
	if typeof(raw) ~= "table" then
		return nil
	end
	local t = (raw :: any).type
	if typeof(t) ~= "string" or not ALLOWED[t] then
		return nil
	end
	local a: Types.Action = { type = t }
	local r = raw :: any
	if typeof(r.i) == "number" then
		a.i = r.i
	end
	if typeof(r.id) == "string" and #r.id <= 32 then
		a.id = r.id
	end
	if typeof(r.tool) == "string" and #r.tool <= 16 then
		a.tool = r.tool
	end
	if t == "scrub" then
		if typeof(r.cells) ~= "table" then
			return nil
		end
		local cells: { number } = {}
		for k, c in r.cells do
			if typeof(k) ~= "number" or k > Atelier.MAX_CELLS_PER_SCRUB then
				return nil
			end
			if typeof(c) == "number" then
				table.insert(cells, c)
			end
		end
		a.cells = cells
	end
	return a
end

local function onAction(player: Player, raw: unknown)
	local s = PlayerData.get(player)
	if s == nil then
		return
	end
	local a = sanitize(raw)
	if a == nil then
		return
	end
	local cells = if a.cells then #(a.cells :: { number }) else 0
	if not withinBudget(player, cells) then
		return
	end
	local events = Atelier.apply(s, a, ctxFor(player))
	send(player, s, events, FULL_VIEW[a.type] == true or (events[1] ~= nil and events[1].type == "rejected"))
end

local function onLoaded(player: Player, s: State)
	local events = Atelier.apply(s, { type = "login", seed = player.UserId + os.time() }, ctxFor(player))
	send(player, s, events, true)
end

local function tickAll(dt: number)
	for _, player in Players:GetPlayers() do
		local s = PlayerData.get(player)
		if s ~= nil then
			local events = Atelier.apply(s, { type = "tick", dt = dt }, ctxFor(player))
			-- Le compteur d'argent bouge chaque seconde ; l'état complet seulement si Vautrin passe.
			local full = #events > 0
			local money: Event = { type = "money", money = math.floor(s.money) }
			table.insert(events, money)
			send(player, s, events, full)
		end
	end
end

-- Branché avant que les sauvegardes commencent à charger (voir init.server.luau).
function AtelierService.init()
	PlayerData.onLoaded(onLoaded)
	Perks.onChanged(function(player)
		local s = PlayerData.get(player)
		if s ~= nil then
			send(player, s, { { type = "perks" } }, true)
		end
	end)
end

function AtelierService.start()
	Net.action().OnServerEvent:Connect(onAction)
	Players.PlayerRemoving:Connect(function(player)
		budgets[player] = nil
	end)
	-- Le client peut demander à acheter un pass ; le serveur n'en ouvre que de connus.
	Net.action().OnServerEvent:Connect(function(player, raw)
		if
			typeof(raw) == "table"
			and (raw :: any).type == "buy_pass"
			and typeof((raw :: any).id) == "string"
		then
			Perks.prompt(player, (raw :: any).id)
		end
	end)
	local last = os.clock()
	while true do
		task.wait(Config.TICK)
		local now = os.clock()
		tickAll(now - last)
		last = now
	end
end

return AtelierService

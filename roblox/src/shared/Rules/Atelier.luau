--!strict
-- Les règles de l'atelier : le seul endroit qui modifie l'état d'un joueur.
--
--     Atelier.apply(état, action, contexte) -> { événements }
--
-- Logique pure : aucune Instance, aucun service Roblox, aucun hasard hors de Rng. Le serveur
-- appelle apply(), le client ne fait que rejouer les événements. Repris de core/atelier.gd.
--
-- 1. Acheter une toile encrassée sur l'étal (indices : cadre, provenance, couches de crasse).
-- 2. La frotter couche par couche : poussière, vernis jauni, repeint (il faut le scalpel).
-- 3. Révélée à 85 % : croûte, belle toile ou chef-d'œuvre. Finir jusqu'à 100 % augmente sa valeur.
-- 4. La vendre au marchand, ou l'accrocher au mur : la galerie rapporte chaque seconde.
-- 5. Vautrin passe quand son horloge arrive au bout. S'il manque de l'argent, il décroche une toile.

local Balance = require("./Balance")
local Rng = require("./Rng")
local Types = require("./Types")
local Paintings = require("../Content/Paintings")

type State = Types.State
type Lot = Types.Lot
type Easel = Types.Easel
type Framed = Types.Framed
type Event = Types.Event
type Action = Types.Action
type Context = Types.Context

local Atelier = {}

Atelier.VERSION = 1
Atelier.CELLS = Balance.GRID_W * Balance.GRID_H
-- Une action de frottage ne peut pas toucher plus de cases que ça (le serveur limite aussi le débit).
Atelier.MAX_CELLS_PER_SCRUB = 64

local function push(ev: { Event }, e: Event)
	table.insert(ev, e)
end

local function no(reason: string): { Event }
	return { { type = "rejected", reason = reason } }
end

local function perk(ctx: Context, id: string): boolean
	local perks = ctx.perks
	return perks ~= nil and perks[id] == true
end

local function round(x: number, step: number): number
	return math.floor(x / step + 0.5) * step
end

-- --- Nouvelle sauvegarde ------------------------------------------------------------------

function Atelier.newState(seed: number): State
	local s: State = {
		version = Atelier.VERSION,
		money = Balance.START_MONEY,
		rng = Rng.new(seed),
		place = 1,
		unlocked = { true, false, false },
		tools = {},
		etal = {},
		easel = nil,
		wall = {},
		wallSlots = Balance.WALL_SLOTS,
		lastRefresh = 0,
		debt = {
			index = 1,
			amount = Balance.DEBTS[1].amount,
			left = Balance.DEBTS[1].seconds,
			started = false,
			free = false,
		},
		stats = { cleaned = 0, masterpieces = 0, sold = 0, bestSale = 0, seized = 0, earned = 0 },
		lastSeen = 0,
	}
	Atelier.fillEtal(s)
	return s
end

-- --- L'étal -------------------------------------------------------------------------------

function Atelier.makeLot(s: State): Lot
	local L = Balance.PLACES[s.place]
	local r = s.rng
	local p1, p2, p3 = L.p[1], L.p[2], L.p[3]
	if s.tools.loupe then
		p3 *= 1.5
		p2 *= 1.2
	end
	local roll = Rng.float(r) * (p1 + p2 + p3)
	local tier = if roll < p3 then 2 elseif roll < p3 + p2 then 1 else 0
	local fi = math.clamp(math.floor(tier + Rng.range(r, -1.1, 1.3) + 0.5), 0, 3)
	local provTier = if Rng.chance(r, 0.65) then tier else Rng.int(r, 0, 2)
	local prov = Rng.pick(r, Balance.PROVENANCES[provTier + 1])
	local maxLayers = L.maxLayers
	if s.tools.scalpel then
		maxLayers = 3
	end
	local layers = Rng.int(r, 1, maxLayers)
	local price = round(L.base * (0.7 + fi * 0.35 + provTier * 0.25) * (if layers == 3 then 0.8 else 1.0), 5)
	local lot: Lot = {
		tier = tier,
		frame = Balance.FRAMES[fi + 1],
		prov = prov,
		layers = layers,
		price = math.max(5, price),
		pid = "",
		minor = "",
		val = 0,
		est = { 0, 0 },
		artSeed = Rng.int(r, 1, 999999),
		landscape = Rng.chance(r, 0.5),
	}
	local mult = L.mult
	if tier == 2 then
		lot.pid = Rng.pick(r, Paintings.ids)
		lot.val = round(Rng.range(r, 4500, 8500) * (1 + (mult - 1) * 0.35), 50)
	elseif tier == 1 then
		lot.minor = Rng.pick(r, Balance.MINORS)
		lot.val = round(Rng.range(r, 260, 640) * mult, 10)
	else
		lot.val = round(Rng.range(r, 25, 85) * mult, 5)
	end
	local est = ({ { 20, 200 }, { 150, 900 }, { 2000, 9000 } })[tier + 1]
	lot.est = { round(est[1] * mult, 10), round(est[2] * mult, 10) }
	return lot
end

function Atelier.fillEtal(s: State)
	while #s.etal < Balance.ETAL_SIZE do
		table.insert(s.etal, Atelier.makeLot(s))
	end
end

-- Ce qu'il manque pour enlever toutes les couches d'un lot ("" si rien).
function Atelier.missingTool(s: State, lot: Lot): string
	for k = 1, lot.layers do
		local need = Balance.LAYERS[k].needs
		if need ~= "" and not s.tools[need] then
			return need
		end
	end
	return ""
end

local function choosePlace(s: State, i: number): { Event }
	if Balance.PLACES[i] == nil then
		return no("lieu_inconnu")
	end
	local ev: { Event } = {}
	if not s.unlocked[i] then
		local cost = Balance.PLACES[i].unlock
		if s.money < cost then
			return no("pas_assez_d_argent")
		end
		s.money -= cost
		s.unlocked[i] = true
		push(ev, { type = "place_unlocked", i = i, money = s.money })
	end
	if s.place ~= i then
		s.place = i
		table.clear(s.etal)
		Atelier.fillEtal(s)
		push(ev, { type = "place_changed", i = i, etal = table.clone(s.etal) })
	end
	return ev
end

local function refreshEtal(s: State, ctx: Context): { Event }
	if ctx.now - s.lastRefresh < Balance.REFRESH_COOLDOWN then
		return no("trop_tot")
	end
	s.lastRefresh = ctx.now
	table.clear(s.etal)
	Atelier.fillEtal(s)
	return { { type = "etal_refreshed", etal = table.clone(s.etal) } }
end

local function newEasel(lot: Lot): Easel
	return {
		lot = lot,
		layer = table.create(Atelier.CELLS, 0),
		pass = table.create(Atelier.CELLS, 0),
		clean = 0,
		dmg = 0,
		revealed = false,
	}
end

local function buyLot(s: State, i: number): { Event }
	if s.easel ~= nil then
		return no("chevalet_occupe")
	end
	local lot = s.etal[i]
	if lot == nil then
		return no("pas_de_lot")
	end
	local missing = Atelier.missingTool(s, lot)
	if missing ~= "" then
		return { { type = "rejected", reason = "il_faut_un_outil", tool = missing } }
	end
	if s.money < lot.price then
		return no("pas_assez_d_argent")
	end
	s.money -= lot.price
	table.remove(s.etal, i)
	s.easel = newEasel(lot)
	Atelier.fillEtal(s)
	return { { type = "lot_bought", i = i, lot = lot, money = s.money, etal = table.clone(s.etal) } }
end

-- --- Le nettoyage -------------------------------------------------------------------------

-- L'outil en main est-il permis ? (le chiffon toujours, les autres une fois achetés)
function Atelier.canHold(s: State, tool: string): boolean
	for _, t in Balance.HAND_TOOLS do
		if t.id == tool then
			return t.owned == "" or s.tools[t.owned] == true
		end
	end
	return false
end

-- Passages pour enlever la couche k avec cet outil (0 = l'outil n'y fait rien).
function Atelier.passesFor(tool: string, k: number): number
	local row = Balance.PASSES[tool]
	return if row then row[k] or 0 else 0
end

-- Rayon de la brosse de cet outil, en cases.
function Atelier.brushRadius(s: State, tool: string): number
	if tool == "chiffon" and s.tools.eponge then
		return Balance.BRUSH.eponge
	end
	return Balance.BRUSH[tool] or Balance.BRUSH.chiffon
end

-- L'outil qui convient le mieux à une couche (pour guider le joueur).
function Atelier.bestToolFor(s: State, k: number): string
	local best, bestPasses = "", math.huge
	for _, t in Balance.HAND_TOOLS do
		local n = Atelier.passesFor(t.id, k)
		if n > 0 and n < bestPasses and Atelier.canHold(s, t.id) then
			best, bestPasses = t.id, n
		end
	end
	return best
end

function Atelier.cleanShare(e: Easel): number
	return e.clean / Atelier.CELLS
end

-- Valeur d'une toile sur le chevalet : dégâts du solvant retirés, finition ajoutée.
function Atelier.easelValue(e: Easel): number
	local finish =
		math.clamp((Atelier.cleanShare(e) - Balance.REVEAL_SHARE) / (1 - Balance.REVEAL_SHARE), 0, 1)
	return math.floor(e.lot.val * (1 - e.dmg / 100) * (1 + Balance.FINISH_BONUS * finish) + 0.5)
end

function Atelier.dealerPrice(value: number, ctx: Context): number
	local p = math.floor(value * Balance.DEALER_SHARE + 0.5)
	if perk(ctx, "x2") then
		p *= 2
	end
	return p
end

local function scrub(s: State, cells: { any }, tool: string, ctx: Context): { Event }
	local e = s.easel
	if e == nil then
		return no("rien_a_frotter")
	end
	if #cells > Atelier.MAX_CELLS_PER_SCRUB then
		return no("trop_de_cases")
	end
	if not Atelier.canHold(s, tool) then
		return no("outil_absent")
	end
	local n = Atelier.CELLS
	local layers = e.lot.layers
	local harsh = Balance.HARSH[tool] == true
	-- Triplets (case, couches enlevées, passages dans la couche en cours) des cases touchées.
	local changed: { number } = {}
	local ev: { Event } = {}
	local newly, useless, uselessLayer = 0, 0, 0
	for _, c in cells do
		if type(c) ~= "number" or c ~= c or c % 1 ~= 0 or c < 1 or c > n then
			continue
		end
		local done = e.layer[c]
		if done < layers then
			local k = done + 1
			local need = Atelier.passesFor(tool, k)
			if need == 0 then
				useless += 1
				uselessLayer = k
				continue
			end
			e.pass[c] += 1
			if e.pass[c] >= need then
				e.layer[c] = k
				e.pass[c] = 0
				if k == layers then
					e.clean += 1
					newly += 1
				end
			end
			table.insert(changed, c)
			table.insert(changed, e.layer[c])
			table.insert(changed, e.pass[c])
		elseif harsh then
			-- Insister sur une case propre avec un outil dur abîme la peinture.
			e.pass[c] += 1
			local over = e.pass[c] - Balance.SOLVENT_OVERSCRUB
			if over > 0 and over % Balance.DAMAGE_EVERY == 0 and e.dmg < Balance.DAMAGE_MAX then
				e.dmg = math.min(Balance.DAMAGE_MAX, e.dmg + Balance.DAMAGE_STEP)
				push(ev, { type = "damaged", cell = c, dmg = e.dmg, tool = tool })
			end
		end
	end
	if #changed > 0 then
		local first: Event =
			{ type = "scrubbed", changed = changed, share = Atelier.cleanShare(e), tool = tool }
		if e.revealed then
			-- Une fois révélée, la finition se voit sur le cartel.
			first.value = Atelier.easelValue(e)
		end
		table.insert(ev, 1, first)
	elseif useless > 0 then
		push(ev, {
			type = "wrong_tool",
			tool = tool,
			layer = uselessLayer,
			best = Atelier.bestToolFor(s, uselessLayer),
		})
	end
	if newly > 0 and not e.revealed and Atelier.cleanShare(e) >= Balance.REVEAL_SHARE then
		e.revealed = true
		s.stats.cleaned += 1
		if e.lot.tier == 2 then
			s.stats.masterpieces += 1
		end
		local value = Atelier.easelValue(e)
		push(ev, {
			type = "revealed",
			tier = e.lot.tier,
			pid = e.lot.pid,
			minor = e.lot.minor,
			value = value,
			dealer = Atelier.dealerPrice(value, ctx),
		})
	end
	return ev
end

-- --- Décider ------------------------------------------------------------------------------

function Atelier.wallSlots(s: State, ctx: Context): number
	return s.wallSlots + (if perk(ctx, "galerie") then 4 else 0)
end

local function frame(e: Easel): Framed
	local l = e.lot
	return {
		tier = l.tier,
		pid = l.pid,
		minor = l.minor,
		val = Atelier.easelValue(e),
		frame = l.frame,
		artSeed = l.artSeed,
		landscape = l.landscape,
	}
end

local function earn(s: State, amount: number)
	s.money += amount
	s.stats.earned += amount
end

local function sell(s: State, ctx: Context): { Event }
	local e = s.easel
	if e == nil or not e.revealed then
		return no("pas_revele")
	end
	local price = Atelier.dealerPrice(Atelier.easelValue(e), ctx)
	earn(s, price)
	s.stats.sold += 1
	s.stats.bestSale = math.max(s.stats.bestSale, price)
	s.easel = nil
	local ev: { Event } = { { type = "sold", price = price, money = s.money } }
	if not s.debt.started then
		s.debt.started = true
		push(ev, { type = "vautrin_arrives", amount = s.debt.amount, left = s.debt.left })
	end
	return ev
end

local function hang(s: State, ctx: Context): { Event }
	local e = s.easel
	if e == nil or not e.revealed then
		return no("pas_revele")
	end
	if #s.wall >= Atelier.wallSlots(s, ctx) then
		return no("mur_plein")
	end
	local f = frame(e)
	table.insert(s.wall, f)
	s.easel = nil
	return { { type = "hung", item = f, slot = #s.wall, income = Atelier.income(s, ctx) } }
end

local function unhang(s: State, i: number, ctx: Context): { Event }
	local f = s.wall[i]
	if f == nil then
		return no("pas_de_toile")
	end
	table.remove(s.wall, i)
	local price = Atelier.dealerPrice(f.val, ctx)
	earn(s, price)
	s.stats.sold += 1
	s.stats.bestSale = math.max(s.stats.bestSale, price)
	return { { type = "unhung", i = i, price = price, money = s.money, income = Atelier.income(s, ctx) } }
end

-- Ce que rapporte le mur, en francs par seconde.
function Atelier.income(s: State, ctx: Context): number
	local total, chefs = 0, 0
	for _, f in s.wall do
		total += f.val
		if f.tier == 2 then
			chefs += 1
		end
	end
	local rate = total * Balance.WALL_INCOME * (1 + chefs * Balance.WALL_CHEF_BONUS)
	if perk(ctx, "x2") then
		rate *= 2
	end
	return rate
end

local function buyTool(s: State, id: string): { Event }
	for _, t in Balance.TOOLS do
		if t.id == id then
			if s.tools[id] then
				return no("deja_la")
			end
			if s.money < t.price then
				return no("pas_assez_d_argent")
			end
			s.money -= t.price
			s.tools[id] = true
			local ev: { Event } = { { type = "tool_bought", id = id, money = s.money } }
			if id == "loupe" or id == "scalpel" then
				table.clear(s.etal)
				Atelier.fillEtal(s)
				push(ev, { type = "etal_refreshed", etal = table.clone(s.etal) })
			end
			return ev
		end
	end
	return no("outil_inconnu")
end

-- --- Le temps : revenus du mur et horloge de Vautrin --------------------------------------

local function nextDebt(s: State, ev: { Event })
	local d = s.debt
	d.index += 1
	local nd = Balance.DEBTS[d.index]
	if nd == nil then
		d.free = true
		push(ev, { type = "free", money = s.money })
	else
		d.amount = nd.amount
		d.left = nd.seconds
		push(ev, { type = "next_debt", index = d.index, amount = d.amount, left = d.left })
	end
end

local function vautrin(s: State, ev: { Event })
	local d = s.debt
	if s.money >= d.amount then
		s.money -= d.amount
		push(ev, { type = "vautrin_paid", amount = d.amount, money = s.money })
		nextDebt(s, ev)
		return
	end
	if #s.wall > 0 then
		-- Il décroche la toile la plus chère, garde ton argent et efface la dette.
		local best = 1
		for i, f in s.wall do
			if f.val > s.wall[best].val then
				best = i
			end
		end
		local f = table.remove(s.wall, best) :: Framed
		s.stats.seized += 1
		push(ev, { type = "vautrin_seizes", i = best, item = f, amount = d.amount })
		nextDebt(s, ev)
		return
	end
	-- Rien à prendre : il vide tes poches et repasse plus tôt, avec des intérêts.
	local taken = s.money
	s.money = 0
	d.amount = math.floor((d.amount - taken) * (1 + Balance.DEBT_INTEREST) + 0.5)
	d.left = Balance.DEBT_RETRY_SECONDS
	push(ev, { type = "vautrin_takes", taken = taken, amount = d.amount, left = d.left })
end

local function payVautrin(s: State): { Event }
	local d = s.debt
	if d.free then
		return no("plus_de_dette")
	end
	if s.money < d.amount then
		return no("pas_assez_d_argent")
	end
	s.money -= d.amount
	d.started = true
	local ev: { Event } = { { type = "vautrin_paid", amount = d.amount, money = s.money, early = true } }
	nextDebt(s, ev)
	return ev
end

local function tick(s: State, dt: any, ctx: Context): { Event }
	if type(dt) ~= "number" or dt ~= dt or dt <= 0 then
		return no("duree_invalide")
	end
	dt = math.min(dt, 5) -- le serveur appelle chaque seconde ; jamais de grand saut
	s.lastSeen = ctx.now
	local ev: { Event } = {}
	local inc = Atelier.income(s, ctx) * dt
	if inc > 0 then
		earn(s, inc)
	end
	local d = s.debt
	if d.started and not d.free then
		local before = d.left
		d.left = math.max(0, d.left - dt)
		if before > Balance.DEBT_WARN_SECONDS and d.left <= Balance.DEBT_WARN_SECONDS then
			push(ev, { type = "vautrin_near", left = d.left, amount = d.amount })
		end
		if d.left <= 0 then
			vautrin(s, ev)
		end
	end
	return ev
end

-- À la connexion : ce que la galerie a rapporté pendant l'absence (moins, et plafonné).
-- La toute première connexion tire une graine propre au joueur (la sauvegarde neuve est un modèle
-- commun à tous).
local function login(s: State, seed: any, ctx: Context): { Event }
	local ev: { Event } = {}
	if s.lastSeen == 0 and s.stats.cleaned == 0 and type(seed) == "number" then
		s.rng = Rng.new(seed)
		table.clear(s.etal)
		Atelier.fillEtal(s)
	elseif s.lastSeen > 0 then
		local away = math.clamp(ctx.now - s.lastSeen, 0, Balance.OFFLINE_CAP)
		local gain = math.floor(Atelier.income(s, ctx) * away * Balance.OFFLINE_SHARE)
		if gain > 0 then
			earn(s, gain)
			push(ev, { type = "offline_income", gain = gain, away = away, money = s.money })
		end
	end
	s.lastSeen = ctx.now
	return ev
end

-- --- Point d'entrée -----------------------------------------------------------------------

function Atelier.apply(s: State, a: Action, ctx: Context): { Event }
	local t = a.type
	local ev: { Event }
	if t == "choose_place" then
		ev = choosePlace(s, tonumber(a.i) or -1)
	elseif t == "buy_lot" then
		ev = buyLot(s, tonumber(a.i) or -1)
	elseif t == "refresh_etal" then
		ev = refreshEtal(s, ctx)
	elseif t == "scrub" then
		ev = if type(a.cells) == "table"
			then scrub(s, a.cells :: { any }, tostring(a.tool or "chiffon"), ctx)
			else no("cases_invalides")
	elseif t == "sell" then
		ev = sell(s, ctx)
	elseif t == "hang" then
		ev = hang(s, ctx)
	elseif t == "unhang" then
		ev = unhang(s, tonumber(a.i) or -1, ctx)
	elseif t == "buy_tool" then
		ev = buyTool(s, tostring(a.id))
	elseif t == "pay_vautrin" then
		ev = payVautrin(s)
	elseif t == "tick" then
		ev = tick(s, a.dt, ctx)
	elseif t == "login" then
		ev = login(s, a.seed, ctx)
	else
		ev = no("action_inconnue")
	end
	return ev
end

return Atelier

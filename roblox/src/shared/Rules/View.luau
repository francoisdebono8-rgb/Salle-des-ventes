--!strict
-- Ce que le client a le droit de voir. Une toile encrassée ne dit rien de sa vraie qualité :
-- sinon un tricheur lirait la valeur dans la mémoire du client et n'achèterait que des
-- chefs-d'œuvre. La loupe (ou la lampe dorée) donne seulement la fourchette d'estimation.

local Atelier = require("./Atelier")
local Balance = require("./Balance")
local Types = require("./Types")

type State = Types.State
type Lot = Types.Lot
type Event = Types.Event
type Context = Types.Context

local View = {}

export type PublicLot = {
	frame: string,
	prov: string,
	layers: number,
	price: number,
	artSeed: number,
	landscape: boolean,
	est: { number }?,
	hint: number?, -- qualité devinée (lampe dorée) : 0, 1 ou 2
	missingTool: string,
}

function View.lot(s: State, lot: Lot, ctx: Context): PublicLot
	local perks = ctx.perks
	local lamp = perks ~= nil and perks.lampe == true
	return {
		frame = lot.frame,
		prov = lot.prov,
		layers = lot.layers,
		price = lot.price,
		artSeed = lot.artSeed,
		landscape = lot.landscape,
		est = if s.tools.loupe or lamp then table.clone(lot.est) else nil,
		hint = if lamp then lot.tier else nil,
		missingTool = Atelier.missingTool(s, lot),
	}
end

function View.etal(s: State, ctx: Context): { PublicLot }
	local out = {}
	for _, lot in s.etal do
		table.insert(out, View.lot(s, lot, ctx))
	end
	return out
end

function View.easel(s: State, ctx: Context): { [string]: any }?
	local e = s.easel
	if e == nil then
		return nil
	end
	local v: { [string]: any } = {
		lot = View.lot(s, e.lot, ctx),
		layer = table.clone(e.layer),
		pass = table.clone(e.pass),
		clean = e.clean,
		dmg = e.dmg,
		revealed = e.revealed,
		-- La toile achetée se dévoile case par case : son image est envoyée dès l'achat.
		-- Aucun avantage à tricher, elle est déjà payée.
		art = e.lot.pid,
	}
	if e.revealed then
		v.tier = e.lot.tier
		v.pid = e.lot.pid
		v.minor = e.lot.minor
		v.value = Atelier.easelValue(e)
		v.dealer = Atelier.dealerPrice(v.value, ctx)
	end
	return v
end

-- Les outils à frotter : possédés ou non, et leur rayon de brosse (en cases).
function View.hand(s: State): { { [string]: any } }
	local out: { { [string]: any } } = {}
	for _, t in Balance.HAND_TOOLS do
		local item: { [string]: any } = {
			id = t.id,
			name = t.name,
			owned = Atelier.canHold(s, t.id),
			radius = Atelier.brushRadius(s, t.id),
		}
		table.insert(out, item)
	end
	return out
end

-- Tout l'état visible, envoyé à la connexion et après chaque action importante.
function View.state(s: State, ctx: Context): { [string]: any }
	return {
		money = math.floor(s.money),
		income = Atelier.income(s, ctx),
		place = s.place,
		unlocked = table.clone(s.unlocked),
		tools = table.clone(s.tools),
		etal = View.etal(s, ctx),
		easel = View.easel(s, ctx),
		wall = table.clone(s.wall),
		wallSlots = Atelier.wallSlots(s, ctx),
		debt = table.clone(s.debt),
		stats = table.clone(s.stats),
		hand = View.hand(s),
		perks = if ctx.perks then table.clone(ctx.perks) else {},
	}
end

-- Un événement sans les informations cachées (valeur des lots non révélés).
local HIDDEN_LOT_EVENTS = { lot_bought = true }
local ETAL_EVENTS = { lot_bought = true, place_changed = true, etal_refreshed = true }

function View.event(s: State, e: Event, ctx: Context): Event
	if not (HIDDEN_LOT_EVENTS[e.type] or ETAL_EVENTS[e.type]) then
		return e
	end
	local out = table.clone(e)
	if HIDDEN_LOT_EVENTS[e.type] and e.lot then
		out.lot = View.lot(s, e.lot :: Lot, ctx)
	end
	if ETAL_EVENTS[e.type] and e.etal then
		out.etal = View.etal(s, ctx)
	end
	return out
end

return View

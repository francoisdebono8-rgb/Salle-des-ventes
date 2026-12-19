class_name RunState
extends RefCounted
## L'état complet d'une partie. Tout ce qui décrit la partie tient ici, et seulement ici.
## Sauvegarder = to_dict(). Charger = from_dict().

## SATURDAY est ajouté en fin d'énumération pour ne pas casser les sauvegardes existantes.
enum Day { CATALOGUE, INSPECTION, AUCTION, APPRAISAL, GALLERY, SUNDAY, BANKRUPT, SATURDAY }

const DAY_NAMES := {
	Day.CATALOGUE: "Lundi", Day.INSPECTION: "Mardi", Day.AUCTION: "Mercredi",
	Day.APPRAISAL: "Jeudi", Day.GALLERY: "Vendredi", Day.SATURDAY: "Samedi", Day.SUNDAY: "Dimanche",
	Day.BANKRUPT: "Faillite",
}

var run_seed: int = 0
var rng: SeededRng
var week: int = 1
var day: Day = Day.CATALOGUE
var city_tier: int = 1
var money: int = 0
var reputation: int = 0
var tools: Array[StringName] = []
var frames: int = 4
## Actions d'inspection gagnées aux Puces (l'étudiant des Beaux-Arts).
var inspection_bonus: int = 0
## Objets achetés aux Puces cette semaine (un exemplaire de chaque par samedi).
var shop_bought: Array[StringName] = []
var next_uid: int = 1

## Lots de la semaine (catalogue).
var lots: Array[Lot] = []
var reroll_count: int = 0
var inspection_left: int = 0

## Enchères : index du lot en cours dans auction_queue, prix, meneur.
var auction_queue: Array[int] = []   # uids des lots cochés
var auction_index: int = 0
var auction_price: int = 0
var auction_leader: StringName = &""
var auction_rivals: Array[StringName] = []
var auction_rival_max: Dictionary = {}  # rival id -> plafond secret

## Collection du joueur et accrochage (uids, -1 = cadre vide).
var collection: Array[Lot] = []
var gallery: Array[int] = []

## Demande annoncée pour le vendredi suivant.
var demand_tag: StringName = &""

## Statistiques de la partie.
var total_sales: int = 0
var fakes_bought: int = 0
var fakes_spotted: int = 0
var best_sale: int = 0

func find_lot(uid: int) -> Lot:
	for l in lots:
		if l.uid == uid: return l
	for l in collection:
		if l.uid == uid: return l
	return null

func current_auction_lot() -> Lot:
	if auction_index < 0 or auction_index >= auction_queue.size():
		return null
	return find_lot(auction_queue[auction_index])

func selected_lots() -> Array[Lot]:
	var out: Array[Lot] = []
	for l in lots:
		if l.selected: out.append(l)
	return out

## rng_state est écrit en texte : un entier 64 bits perd des chiffres en JSON.
func to_dict() -> Dictionary:
	return {
		"version": 2, "seed": run_seed,
		"inspection_bonus": inspection_bonus, "shop_bought": shop_bought.map(func(t): return String(t)), "rng_state": str(rng.state), "week": week, "day": day,
		"city_tier": city_tier, "money": money, "reputation": reputation,
		"tools": tools.map(func(t): return String(t)), "frames": frames, "next_uid": next_uid,
		"lots": lots.map(func(l): return l.to_dict()),
		"reroll_count": reroll_count, "inspection_left": inspection_left,
		"auction_queue": auction_queue, "auction_index": auction_index,
		"auction_price": auction_price, "auction_leader": String(auction_leader),
		"auction_rivals": auction_rivals.map(func(t): return String(t)),
		"auction_rival_max": auction_rival_max.duplicate(),
		"collection": collection.map(func(l): return l.to_dict()),
		"gallery": gallery, "demand_tag": String(demand_tag),
		"total_sales": total_sales, "fakes_bought": fakes_bought,
		"fakes_spotted": fakes_spotted, "best_sale": best_sale,
	}

static func from_dict(d: Dictionary, db: ContentDB) -> RunState:
	var s := RunState.new()
	s.run_seed = int(d.seed)
	s.rng = SeededRng.new(s.run_seed)
	s.rng.state = String(d.rng_state).to_int()
	s.week = int(d.week)
	s.day = int(d.day) as Day
	s.city_tier = int(d.city_tier)
	s.money = int(d.money)
	s.reputation = int(d.reputation)
	for t in d.tools: s.tools.append(StringName(t))
	s.frames = int(d.frames)
	s.inspection_bonus = int(d.get("inspection_bonus", 0))
	for t in d.get("shop_bought", []): s.shop_bought.append(StringName(t))
	s.next_uid = int(d.next_uid)
	for ld in d.lots: s.lots.append(Lot.from_dict(ld, db))
	s.reroll_count = int(d.reroll_count)
	s.inspection_left = int(d.inspection_left)
	for u in d.auction_queue: s.auction_queue.append(int(u))
	s.auction_index = int(d.auction_index)
	s.auction_price = int(d.auction_price)
	s.auction_leader = StringName(d.auction_leader)
	for t in d.auction_rivals: s.auction_rivals.append(StringName(t))
	for k in d.auction_rival_max: s.auction_rival_max[StringName(k)] = int(d.auction_rival_max[k])
	for ld in d.collection: s.collection.append(Lot.from_dict(ld, db))
	for g in d.gallery: s.gallery.append(int(g))
	s.demand_tag = StringName(d.demand_tag)
	s.total_sales = int(d.total_sales)
	s.fakes_bought = int(d.fakes_bought)
	s.fakes_spotted = int(d.fakes_spotted)
	s.best_sale = int(d.best_sale)
	return s

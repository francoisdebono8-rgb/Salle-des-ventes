class_name AtelierState
extends RefCounted
## Toute la partie « L'atelier », sans un seul nœud. Sérialisable en JSON.

var seed: int = 0
var rng: SeededRng
var money: int = 0
var place: int = 0
var unlocked: Array = [true, false, false]
var tools: Array = []            # ids des outils achetés
var etal: Array = []             # lots à vendre sur l'étal
var easel: Dictionary = {}       # la toile sur le chevalet (lot + progrès du nettoyage)
var crate: Array = []            # toiles gardées pour la vente du samedi
var wall: Array = []             # ids des chefs-d'œuvre accrochés
var sale: Dictionary = {}        # la vente en cours (le joueur tient le marteau)
var debt_index: int = 0
var debt_time: float = 0.0
var outcome: String = ""         # "", "libre", "ferme"
var missing: int = 0
var stats: Dictionary = {"cleaned": 0, "masterpieces": 0, "sold": 0, "best_sale": 0, "seized": 0}

func has_tool(id: String) -> bool:
	return tools.has(id)

func to_dict() -> Dictionary:
	return {"v": 1, "seed": seed, "rng_state": str(rng.state), "money": money, "place": place,
		"unlocked": unlocked, "tools": tools, "etal": etal, "easel": easel, "crate": crate, "wall": wall,
		"sale": sale, "debt_index": debt_index, "debt_time": debt_time, "outcome": outcome,
		"missing": missing, "stats": stats}

static func from_dict(d: Dictionary) -> AtelierState:
	var s := AtelierState.new()
	s.seed = int(d.seed)
	s.rng = SeededRng.new(s.seed)
	s.rng.state = String(d.rng_state).to_int()
	s.money = int(d.money)
	s.place = int(d.place)
	s.debt_index = int(d.debt_index)
	s.missing = int(d.get("missing", 0))
	s.debt_time = float(d.debt_time)
	s.outcome = String(d.get("outcome", ""))
	for k in ["unlocked", "tools", "etal", "crate", "wall"]:
		s.set(k, RunState._ints(d.get(k, [])))
	for k in ["easel", "sale", "stats"]:
		s.set(k, RunState._ints(d.get(k, {})))
	return s

class_name RunState
extends RefCounted
## Toute la partie en cours, sans un seul nœud. Sérialisable en JSON (sauvegarde).
## Les lots, les rivaux et la collection sont des dictionnaires de types simples
## (String, int, float, bool) pour passer tels quels dans le JSON.

const PHASES := ["expo", "vente", "vernissage", "dimanche", "cafe", "fin"]

var seed: int = 0
var rng: SeededRng
var week: int = 1
var phase: String = "expo"
var money: int = 0
var reputation: int = 3
var debt: int = 0
var tools: Array = []            # "uv", "loupe", "radio"
var relations: Array = []        # ids de RelationData
var collection: Array = []       # {pid, fake, known}
var lots: Array = []             # voir Rules._make_lot
var theme: String = ""           # thème du salon (un tag de toile)
var grand_rule: String = ""      # "" ou la règle de la Grande Vente
var expo_time: float = 0.0
var sale_index: int = 0
var sale: Dictionary = {}        # l'enchère en cours
var purses: Dictionary = {}      # bourse de la semaine par rival
var hung: Array = []             # index de collection accrochés samedi
var receipt: int = 0             # recette du dernier vernissage
var cafe_offer: Array = []       # ids proposés au Café
var outcome: String = ""         # "", "gagne", "saisie", "discredit"
var missing: int = 0             # combien il manquait à la saisie
var stats: Dictionary = {"fakes_found": 0, "fakes_bought": 0, "bought": 0, "best_receipt": 0, "bluffs": 0, "sold": 0}
var event: String = ""           # l'événement de la semaine (id d'EventData) ou ""
var frames: int = 5              # cadres au mur de la galerie (5, plus l'atelier de l'oncle)
var rep_max: int = 3             # cachets de réputation au départ
var perks: Array = []            # améliorations de l'atelier actives pour cette partie

func has_relation(id: String) -> bool:
	return relations.has(id)

func current_lot() -> Dictionary:
	if sale_index < 0 or sale_index >= lots.size():
		return {}
	return lots[sale_index]

func hangable(i: int, can_dress_fakes: bool) -> bool:
	if i < 0 or i >= collection.size():
		return false
	var c: Dictionary = collection[i]
	return not (c.fake and c.known) or can_dress_fakes

func to_dict() -> Dictionary:
	# rng_state est écrit en texte : un entier 64 bits perd des chiffres en JSON.
	return {
		"v": 2, "seed": seed, "rng_state": str(rng.state), "week": week, "phase": phase,
		"money": money, "reputation": reputation, "debt": debt, "tools": tools,
		"relations": relations, "collection": collection, "lots": lots, "theme": theme,
		"grand_rule": grand_rule, "expo_time": expo_time, "sale_index": sale_index,
		"sale": sale, "purses": purses, "hung": hung, "receipt": receipt,
		"cafe_offer": cafe_offer, "outcome": outcome, "missing": missing, "stats": stats,
		"event": event, "frames": frames, "rep_max": rep_max, "perks": perks,
	}

static func from_dict(d: Dictionary) -> RunState:
	var s := RunState.new()
	s.seed = int(d.seed)
	s.rng = SeededRng.new(s.seed)
	s.rng.state = String(d.rng_state).to_int()
	for k in ["phase", "theme", "grand_rule", "outcome", "event"]:
		s.set(k, String(d.get(k, "")))
	for k in ["week", "money", "reputation", "debt", "sale_index", "receipt", "missing"]:
		s.set(k, int(d.get(k, 0)))
	s.expo_time = float(d.get("expo_time", 0.0))
	s.frames = int(d.get("frames", 5))
	s.rep_max = int(d.get("rep_max", 3))
	for k in ["tools", "relations", "collection", "lots", "hung", "cafe_offer", "perks"]:
		s.set(k, _ints(d.get(k, [])))
	s.sale = _ints(d.get("sale", {}))
	s.purses = _ints(d.get("purses", {}))
	var st: Dictionary = _ints(d.get("stats", {}))
	for k in st:
		s.stats[k] = st[k]
	return s

## Le JSON rend tous les nombres en float : on remet en int ceux qui sont entiers.
static func _ints(v: Variant) -> Variant:
	match typeof(v):
		TYPE_FLOAT:
			return int(v) if v == floor(v) and absf(v) < 1e15 else v
		TYPE_ARRAY:
			return v.map(func(x): return _ints(x))
		TYPE_DICTIONARY:
			var out := {}
			for k in v:
				out[k] = _ints(v[k])
			return out
	return v

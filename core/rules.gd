class_name Rules
extends RefCounted
## Le seul point d'entrée qui modifie la partie : apply(état, action) -> événements.
## La semaine tient en 3 temps (exposition, vente, vernissage), puis Vautrin et le Café.

var db: ContentDB
var bal: Balance

func _init(content: ContentDB, balance: Balance) -> void:
	db = content
	bal = balance

func new_run(run_seed: int) -> RunState:
	var s := RunState.new()
	s.seed = run_seed
	s.rng = SeededRng.new(run_seed)
	s.money = bal.start_money
	s.reputation = bal.start_reputation
	s.tools = bal.starting_tools.map(func(t): return String(t))
	_start_week(s)
	return s

func apply(s: RunState, a: Dictionary) -> Array[Dictionary]:
	var t: String = a.get("type", "")
	match t:
		"probe", "expo_tick", "end_expo":
			if s.phase != "expo": return _no("pas_exposition")
			return Expo.apply(self, s, a)
		"hold", "release", "sale_tick":
			if s.phase != "vente": return _no("pas_vente")
			return Sale.apply(self, s, a)
		"hang", "open_doors":
			if s.phase != "vernissage": return _no("pas_vernissage")
			return Vernissage.apply(self, s, a)
		"vautrin":
			if s.phase != "dimanche": return _no("pas_dimanche")
			return _sunday(s)
		"recruit", "buy_radio", "leave_cafe":
			if s.phase != "cafe": return _no("pas_cafe")
			return _cafe(s, a)
	return _no("action_inconnue")

func _no(reason: String) -> Array[Dictionary]:
	return [{"type": "rejected", "reason": reason}]

# --- Effets des relations ---------------------------------------------------------

func relation(id: String) -> RelationData:
	return db.relations.get(StringName(id))

## Somme des « amount » des relations recrutées d'un type donné (0 si aucune).
func rel_sum(s: RunState, kind: String, param: String = "") -> float:
	var total := 0.0
	for id in s.relations:
		var r := relation(id)
		if r and String(r.kind) == kind and (param == "" or String(r.param) == param):
			total += r.amount
	return total

func rel_has(s: RunState, kind: String) -> bool:
	for id in s.relations:
		var r := relation(id)
		if r and String(r.kind) == kind:
			return true
	return false

func lens_radius(s: RunState) -> float:
	return bal.lens_radius * (1.0 + rel_sum(s, "lampe_large"))

func hit_radius(s: RunState) -> float:
	return bal.hit_radius * (1.0 + rel_sum(s, "lampe_large") * 0.5)

func tool_allowed(s: RunState, tool: String) -> bool:
	if not s.tools.has(tool):
		return false
	return not (tool == "uv" and s.grand_rule == "panne")

# --- Semaine ----------------------------------------------------------------------

func _start_week(s: RunState) -> void:
	s.phase = "expo"
	s.debt = int(round(bal.debt_for_week(s.week) * (1.0 - rel_sum(s, "traite_moins")) / bal.debt_rounding)) * bal.debt_rounding
	s.grand_rule = ""
	if bal.is_grand_sale(s.week):
		s.grand_rule = "whitcomb" if s.week < bal.weeks else "panne"
	s.expo_time = bal.expo_seconds + rel_sum(s, "chrono_plus")
	s.theme = String(s.rng.pick(_theme_pool()))
	s.purses.clear()
	for r in db.sorted_values(db.rivals):
		var p: int = bal.rival_purse_start + bal.rival_purse_per_week * (s.week - 1)
		if s.grand_rule == "whitcomb" and String(r.id) == "americain":
			p *= 3
		s.purses[String(r.id)] = p
	s.lots.clear()
	var n := bal.grand_sale_lots if s.grand_rule != "" else bal.lots_per_week
	var owned := s.collection.map(func(c): return c.pid)
	var pool := db.sorted_values(db.paintings).filter(func(p): return not owned.has(String(p.id)))
	s.rng.shuffle(pool)
	var forced_fake := []
	if pool.size() < n:
		var extra := db.sorted_values(db.paintings).filter(func(p): return owned.has(String(p.id)))
		s.rng.shuffle(extra)
		forced_fake = extra.slice(0, n - pool.size())
	var share := bal.fake_share_for_week(s.week)
	var fakes_this_week := 0
	for i in n:
		var p: PaintingData = pool[i] if i < pool.size() else forced_fake[i - pool.size()]
		var fake := i >= pool.size() or s.rng.chance(share)
		s.lots.append(_make_lot(s, p, fake))
		if fake: fakes_this_week += 1
	# Au moins un faux par semaine : l'œil doit toujours servir.
	if fakes_this_week == 0:
		var k := s.rng.randi_range(0, n - 1)
		s.lots[k] = _make_lot(s, db.painting(StringName(s.lots[k].pid)), true)
	s.sale_index = 0
	s.sale = {}
	s.hung = []
	s.receipt = 0
	s.cafe_offer = []

func _theme_pool() -> Array:
	var tags := {}
	for p in db.sorted_values(db.paintings):
		tags[String(p.subject)] = true
		tags[String(p.color)] = true
	var out := tags.keys()
	out.sort()
	return out

func _make_lot(s: RunState, p: PaintingData, fake: bool) -> Dictionary:
	var lot := {"pid": String(p.id), "fake": fake, "quality": 0, "defects": [],
		"estimate": p.base_value, "marked": false, "looked": false,
		"sold_to": "", "price": 0}
	if fake:
		var forgers := db.sorted_values(db.forgers).filter(func(f): return f.min_tier <= p.tier)
		# Le Corbeau (défauts à la radio seulement) n'apparaît qu'à partir de la semaine 3.
		if s.week < 3:
			forgers = forgers.filter(func(f): return f.quality < 5)
		var f: ForgeryProfile = s.rng.pick(forgers)
		lot.quality = f.quality
		var pool := Array(f.defect_pool).map(func(d): return String(d))
		s.rng.shuffle(pool)
		var count := s.rng.randi_range(f.min_defects, mini(f.max_defects, pool.size()))
		for i in maxi(1, count):
			var kind: String = pool[i]
			lot.defects.append({"kind": kind, "tool": String(Defects.tool_for(StringName(kind))),
				"x": snappedf(s.rng.randf_range(0.18, 0.82), 0.001),
				"y": snappedf(s.rng.randf_range(0.18, 0.82), 0.001), "found": false})
	return lot

# --- Dimanche et Café ---------------------------------------------------------------

func _sunday(s: RunState) -> Array[Dictionary]:
	if s.money < s.debt:
		s.missing = s.debt - s.money
		s.outcome = "saisie"
		s.phase = "fin"
		return [{"type": "seized", "missing": s.missing, "debt": s.debt}]
	s.money -= s.debt
	var ev: Array[Dictionary] = [{"type": "debt_paid", "debt": s.debt, "money": s.money}]
	if s.week >= bal.weeks:
		s.outcome = "gagne"
		s.phase = "fin"
		ev.append({"type": "victory", "money": s.money})
		return ev
	s.phase = "cafe"
	var offer := db.sorted_values(db.relations).filter(func(r): return not s.relations.has(String(r.id)))
	s.rng.shuffle(offer)
	s.cafe_offer = offer.slice(0, bal.cafe_offers).map(func(r): return String(r.id))
	ev.append({"type": "cafe_opened", "offer": s.cafe_offer.duplicate()})
	return ev

func _cafe(s: RunState, a: Dictionary) -> Array[Dictionary]:
	match a.type:
		"recruit":
			var id: String = a.get("id", "")
			if not s.cafe_offer.has(id): return _no("pas_propose")
			if s.relations.size() >= bal.relation_slots: return _no("table_pleine")
			var r := relation(id)
			if s.money < r.price: return _no("pas_assez_d_argent")
			s.money -= r.price
			s.relations.append(id)
			s.cafe_offer.erase(id)
			return [{"type": "recruited", "id": id, "money": s.money}]
		"buy_radio":
			if s.tools.has("radio"): return _no("deja_la")
			if s.money < bal.radio_price: return _no("pas_assez_d_argent")
			s.money -= bal.radio_price
			s.tools.append("radio")
			return [{"type": "tool_bought", "tool": "radio", "money": s.money}]
		"leave_cafe":
			s.week += 1
			_start_week(s)
			return [{"type": "week_started", "week": s.week, "debt": s.debt, "grand_rule": s.grand_rule}]
	return _no("action_inconnue")

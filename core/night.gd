class_name Night
extends RefCounted
## LE CŒUR DU JEU (v2) : une soirée de vente.
## Les lots passent un par un. Pour chacun : examiner (outils limités), puis enchérir en
## MAINTENANT le bouton (le prix monte, les rivaux lâchent) ou passer. Le verdict tombe
## tout de suite : vrai ou faux, gain ou perte. Fin de soirée : payer Vautrin ou faillite.
## Une seule porte d'entrée : apply(action) -> événements. Aucun affichage ici.

enum Phase { EXAMINE, BIDDING, VERDICT, SHOP, GAME_OVER }

const START_MONEY := 6000
const FIRST_DEBT := 2000
const DEBT_GROWTH := 1.3
const LOTS_PER_NIGHT := 7
const FAKE_SHARE := 0.3
const OPENING := 0.35
const TICK := 0.04              # le prix monte de 4 % de l'estimation par cran
const AVOID_BONUS := 300        # bonus quand on écarte un faux qu'on a démasqué
const RESALE := 1.4            # tu revends à ta clientèle 40 % au-dessus de la valeur de marché
const BASE_CHARGES := {&"loupe": 3, &"uv": 2, &"radio": 0}

var db: ContentDB
var rng: SeededRng
var run_seed := 0

var night := 1
var money := START_MONEY
var debt := FIRST_DEBT
var streak := 0
var phase: Phase = Phase.EXAMINE
var perks: Array[StringName] = []
var charges := {}
var lots: Array[Lot] = []
var index := 0
var next_uid := 1
var insured_used := false
var shop_offer: Array[StringName] = []
var debt_discount := 0.0

# Enchère en cours
var price := 0
var rivals: Array[StringName] = []
var rival_cap := {}
var active_rivals: Array[StringName] = []

# Statistiques
var best_night := 0
var fakes_spotted := 0
var fakes_bought := 0
var deals := 0

func _init(content: ContentDB, seed_value: int) -> void:
	db = content
	run_seed = seed_value
	rng = SeededRng.new(seed_value)
	_start_night()

# --- Lecture -----------------------------------------------------------------

func lot() -> Lot:
	return lots[index] if index < lots.size() else null

func multiplier() -> float:
	var step := 0.5 if perks.has(&"series") else 0.25
	return 1.0 + step * streak

func lots_left() -> int:
	return lots.size() - index

func step_price() -> int:
	var l := lot()
	return maxi(50, int(round(l.estimate * TICK / 50.0)) * 50) if l else 50

# --- Actions -----------------------------------------------------------------

func apply(a: Dictionary) -> Array[Dictionary]:
	var t: String = a.get("type", "")
	match [phase, t]:
		[Phase.EXAMINE, "examine"]: return _examine(StringName(a.tool))
		[Phase.EXAMINE, "pass"]: return _pass()
		[Phase.EXAMINE, "start_bid"]: return _start_bid()
		[Phase.BIDDING, "tick"]: return _tick()
		[Phase.BIDDING, "release"]: return _release()
		[Phase.VERDICT, "next"]: return _next()
		[Phase.SHOP, "pick"]: return _pick(int(a.index))
	return [{"type": "rejected", "phase": phase, "action": t}]

func _examine(tool: StringName) -> Array[Dictionary]:
	var l := lot()
	if charges.get(tool, 0) <= 0:
		return [{"type": "rejected", "reason": "plus_de_charges", "tool": tool}]
	if l.used_tool(tool):
		return [{"type": "rejected", "reason": "deja_examine", "tool": tool}]
	charges[tool] -= 1
	l.inspected_tools.append(tool)
	var ev: Array[Dictionary] = [{"type": "examined", "tool": tool, "left": charges[tool]}]
	var found := false
	for d in l.defects:
		if Defects.tool_for(d) == tool:
			found = true
			l.found_defects.append(d)
			ev.append({"type": "suspect", "tool": tool, "defect": d, "text": Defects.TEXT[d]})
	if not found:
		ev.append({"type": "clean", "tool": tool})
		if perks.has(&"flair") and l.is_fake and l.found_defects.is_empty():
			ev.append({"type": "flair"})
	return ev

func _pass() -> Array[Dictionary]:
	var l := lot()
	l.sold_to = &"passe"
	var ev: Array[Dictionary] = [{"type": "passed"}]
	if l.is_fake and not l.found_defects.is_empty():
		streak += 1
		fakes_spotted += 1
		var bonus := int(AVOID_BONUS * multiplier())
		money += bonus
		ev.append({"type": "verdict", "fake": true, "outcome": "evite", "delta": bonus, "value": 0, "streak": streak})
	elif l.is_fake:
		ev.append({"type": "verdict", "fake": true, "outcome": "evite_par_chance", "delta": 0, "value": 0, "streak": streak})
	else:
		ev.append({"type": "verdict", "fake": false, "outcome": "rate", "delta": 0, "value": l.true_value, "streak": streak})
	phase = Phase.VERDICT
	return ev

func _start_bid() -> Array[Dictionary]:
	var l := lot()
	price = int(round(l.estimate * OPENING / 50.0)) * 50
	if price > money:
		return [{"type": "rejected", "reason": "pas_assez_d_argent", "needed": price}]
	var pool := db.sorted_values(db.rivals)
	rng.shuffle(pool)
	rivals.clear()
	rival_cap.clear()
	var n := 2 + (1 if night >= 3 else 0)
	for i in mini(n, pool.size()):
		var r: RivalData = pool[i]
		var ratio := rng.randf_range(0.55, 1.0)
		for tag in r.favourite_tags:
			if l.painting.tags().has(tag):
				ratio += 0.15
				break
		if l.is_fake and rng.chance(r.eye * float(6 - l.forger_quality) / 5.0):
			ratio = rng.randf_range(0.3, 0.5)   # il a flairé le faux : il lâchera tôt
		if perks.has(&"charme"):
			ratio *= 0.9
		rivals.append(r.id)
		rival_cap[r.id] = int(l.estimate * ratio)
	active_rivals = rivals.duplicate()
	phase = Phase.BIDDING
	return [{"type": "bid_started", "price": price, "rivals": rivals.duplicate()}]

## Un cran d'enchère pendant que le joueur maintient le bouton.
func _tick() -> Array[Dictionary]:
	var next := price + step_price()
	if next > money:
		return _release()   # plus d'argent : on lâche de force
	price = next
	var ev: Array[Dictionary] = [{"type": "price", "price": price}]
	for r in active_rivals.duplicate():
		if rival_cap[r] < price:
			active_rivals.erase(r)
			ev.append({"type": "rival_out", "rival": r, "left": active_rivals.size()})
	if active_rivals.is_empty():
		ev.append_array(_won())
	return ev

## Le joueur lâche : un rival encore en lice emporte le lot.
func _release() -> Array[Dictionary]:
	var l := lot()
	var winner: StringName = active_rivals[0] if not active_rivals.is_empty() else &""
	l.sold_to = winner
	phase = Phase.VERDICT
	var ev: Array[Dictionary] = [{"type": "lost", "rival": winner, "price": price}]
	if l.is_fake:
		ev.append({"type": "verdict", "fake": true, "outcome": "rival_piege", "delta": 0, "value": 0, "streak": streak})
	else:
		ev.append({"type": "verdict", "fake": false, "outcome": "rate", "delta": 0, "value": l.true_value, "streak": streak})
	return ev

func _won() -> Array[Dictionary]:
	var l := lot()
	l.sold_to = &"player"
	l.price_paid = price
	phase = Phase.VERDICT
	var ev: Array[Dictionary] = [{"type": "won", "price": price}]
	if l.is_fake:
		fakes_bought += 1
		streak = 0
		var loss := price
		if perks.has(&"assurance") and not insured_used:
			insured_used = true
			loss = 0
			ev.append({"type": "insured"})
		money -= loss
		ev.append({"type": "verdict", "fake": true, "outcome": "achete_faux", "delta": -loss, "value": 0, "streak": streak})
	else:
		var gain := int(l.true_value * RESALE) - price
		if gain > 0:
			streak += 1
			deals += 1
			gain = int(gain * multiplier())
		else:
			streak = 0
		money += gain
		ev.append({"type": "verdict", "fake": false, "outcome": "bonne_affaire" if gain > 0 else "trop_cher",
			"delta": gain, "value": l.true_value, "streak": streak})
	return ev

func _next() -> Array[Dictionary]:
	index += 1
	if index < lots.size():
		phase = Phase.EXAMINE
		return [{"type": "next_lot", "index": index}]
	# Fin de soirée : Vautrin passe.
	var ev: Array[Dictionary] = [{"type": "night_over", "money": money, "debt": debt}]
	if money < debt:
		phase = Phase.GAME_OVER
		ev.append({"type": "bankrupt", "night": night})
		return ev
	money -= debt
	best_night = night
	ev.append({"type": "debt_paid", "amount": debt, "money": money})
	shop_offer = Perks.offer(rng, perks)
	phase = Phase.SHOP
	ev.append({"type": "shop", "offer": shop_offer.duplicate()})
	return ev

func _pick(i: int) -> Array[Dictionary]:
	if i < 0 or i >= shop_offer.size():
		return [{"type": "rejected", "reason": "choix_inconnu"}]
	var p: StringName = shop_offer[i]
	perks.append(p)
	if p == &"delai":
		debt_discount = 0.2
	night += 1
	_start_night()
	return [{"type": "perk", "perk": p}, {"type": "night_started", "night": night, "debt": debt}]

# --- Préparation d'une soirée ------------------------------------------------

func _start_night() -> void:
	var raw := FIRST_DEBT * pow(DEBT_GROWTH, night - 1) * (1.0 - debt_discount)
	debt = int(round(raw / 100.0)) * 100
	debt_discount = 0.0
	insured_used = false
	charges = BASE_CHARGES.duplicate()
	charges[&"loupe"] += 2 * perks.count(&"loupe_plus")
	charges[&"uv"] += 2 * perks.count(&"uv_plus")
	charges[&"radio"] += perks.count(&"radio")
	var n := LOTS_PER_NIGHT + perks.count(&"reseau")
	var pool := db.paintings_for_tier(99)
	rng.shuffle(pool)
	var forgers := db.sorted_values(db.forgers)
	lots.clear()
	for i in n:
		var p: PaintingData = pool[i % pool.size()]
		var l := Lot.new()
		l.uid = next_uid
		next_uid += 1
		l.painting = p
		var value := p.base_value * rng.randf_range(0.8, 1.3)
		l.estimate = int(round(value * rng.randf_range(0.85, 1.15) / 50.0)) * 50
		if rng.chance(FAKE_SHARE + 0.03 * (night - 1)):
			var f: ForgeryProfile = forgers[mini(rng.randi_range(0, mini(night, forgers.size()) - 1), forgers.size() - 1)]
			l.is_fake = true
			l.forger_id = f.id
			l.forger_quality = f.quality
			var dp := f.defect_pool.duplicate()
			rng.shuffle(dp)
			for k in mini(rng.randi_range(f.min_defects, f.max_defects), dp.size()):
				l.defects.append(dp[k])
			l.true_value = 0
		else:
			l.true_value = int(round(value / 50.0)) * 50
		lots.append(l)
	index = 0
	streak = 0
	phase = Phase.EXAMINE

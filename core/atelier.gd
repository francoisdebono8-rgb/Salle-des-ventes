class_name Atelier
extends RefCounted
## La boucle « L'atelier » : le seul point d'entrée qui modifie la partie,
## apply(état, action) -> événements.
##
## 1. Choisir un lot encrassé sur l'étal (indices : cadre, provenance, crasse).
## 2. Le frotter pour révéler la toile (croûte, belle toile ou chef-d'œuvre).
## 3. Décider : le brocanteur paie tout de suite, la caisse attend la vente, le mur donne du prestige.
## 4. La vente : le joueur tient le marteau ; les rivaux tremblent avant de lâcher.
## 5. Vautrin passe quand l'aiguille touche le rouge ; s'il manque de l'argent, il décroche une toile.

const TIERS := ["croute", "belle", "chef"]

var db: ContentDB
var bal: AtelierBalance

func _init(content: ContentDB, balance: AtelierBalance) -> void:
	db = content
	bal = balance

func new_run(run_seed: int) -> AtelierState:
	var s := AtelierState.new()
	s.seed = run_seed
	s.rng = SeededRng.new(run_seed)
	s.money = bal.start_money
	s.unlocked = [true, false, false]
	s.debt_index = 0
	s.debt_time = bal.debts[0].seconds
	_fill_etal(s)
	return s

func apply(s: AtelierState, a: Dictionary) -> Array[Dictionary]:
	if s.outcome != "":
		return _no("partie_finie")
	var t: String = a.get("type", "")
	match t:
		"choose_place": return _choose_place(s, int(a.get("i", -1)))
		"buy_lot": return _buy_lot(s, int(a.get("i", -1)))
		"scrub": return _scrub(s, a.get("cells", []))
		"place": return _place(s, String(a.get("to", "")))
		"buy_tool": return _buy_tool(s, String(a.get("id", "")))
		"open_sale": return _open_sale(s)
		"sale_tick": return _sale_tick(s)
		"hammer": return _hammer(s)
		"next_lot": return _next_lot(s)
		"bid": return _bid(s)
		"buy_tick": return _buy_tick(s)
		"tick": return _tick(s, float(a.get("dt", 0.0)))
	return _no("action_inconnue")

func _no(reason: String) -> Array[Dictionary]:
	return [{"type": "rejected", "reason": reason}]

# --- Étal ---------------------------------------------------------------------------------

func place_data(s: AtelierState) -> Dictionary:
	return bal.places[s.place]

func _fill_etal(s: AtelierState) -> void:
	while s.etal.size() < bal.etal_size:
		s.etal.append(make_lot(s))

func make_lot(s: AtelierState) -> Dictionary:
	var L := place_data(s)
	var p: Array = (L.p as Array).duplicate()
	if s.has_tool("loupe"):
		p[2] *= 1.5
		p[1] *= 1.2
	var tot: float = p[0] + p[1] + p[2]
	var r := s.rng.randf() * tot
	var tier := 2 if r < p[2] else (1 if r < p[2] + p[1] else 0)
	var fi := clampi(roundi(tier + s.rng.randf_range(-1.1, 1.3)), 0, 3)
	var prov_tier := tier if s.rng.chance(0.65) else s.rng.randi_range(0, 2)
	var prov: String = s.rng.pick(Array(bal.provenances[prov_tier]))
	var dirt := s.rng.randi_range(1, 3)
	var price := int(round(L.base * (0.7 + fi * 0.35 + prov_tier * 0.25) * (0.8 if dirt == 3 else 1.0) / 5.0)) * 5
	var mult: float = L.mult
	var lot := {"tier": tier, "frame": bal.frames[fi], "prov": prov, "dirt": dirt, "price": price,
		"pid": "", "minor": "", "val": 0, "art_seed": s.rng.randi_range(1, 999999),
		"landscape": s.rng.chance(0.5)}
	match tier:
		2:
			var ids := db.paintings.keys()
			ids.sort()
			lot.pid = String(s.rng.pick(ids))
			lot.val = int(round(s.rng.randf_range(4500, 8500) * (1.0 + (mult - 1.0) * 0.35) / 50.0)) * 50
		1:
			lot.minor = s.rng.pick(Array(bal.minors))
			lot.val = int(round(s.rng.randf_range(260, 640) * mult / 10.0)) * 10
		_:
			lot.val = int(round(s.rng.randf_range(25, 85) * mult / 5.0)) * 5
	var est: Array = [[20, 200], [150, 900], [2000, 9000]][tier]
	lot["est"] = [int(round(est[0] * mult / 10.0)) * 10, int(round(est[1] * mult / 10.0)) * 10]
	return lot

func _choose_place(s: AtelierState, i: int) -> Array[Dictionary]:
	if i < 0 or i >= bal.places.size(): return _no("lieu_inconnu")
	var ev: Array[Dictionary] = []
	if not s.unlocked[i]:
		var cost: int = bal.places[i].unlock
		if s.money < cost: return _no("pas_assez_d_argent")
		s.money -= cost
		s.unlocked[i] = true
		ev.append({"type": "place_unlocked", "i": i, "money": s.money})
	if s.place != i:
		s.place = i
		s.etal.clear()
		_fill_etal(s)
		ev.append({"type": "place_changed", "i": i, "etal": s.etal.duplicate(true)})
	return ev

func _buy_lot(s: AtelierState, i: int) -> Array[Dictionary]:
	if not s.easel.is_empty(): return _no("chevalet_occupe")
	if i < 0 or i >= s.etal.size(): return _no("pas_de_lot")
	var lot: Dictionary = s.etal[i]
	if s.money < lot.price: return _no("pas_assez_d_argent")
	s.money -= lot.price
	s.etal.remove_at(i)
	var cells := bal.grid_w * bal.grid_h
	var g := []
	g.resize(cells)
	g.fill(0)
	s.easel = lot.duplicate(true)
	s.easel.merge({"grid": g, "hits": g.duplicate(), "cleaned": 0, "dmg": 0, "revealed": false})
	_fill_etal(s)
	return [{"type": "lot_bought", "i": i, "lot": lot, "money": s.money, "new_lot": s.etal[s.etal.size() - 1]}]

# --- Nettoyage ------------------------------------------------------------------------------

func brush_radius(s: AtelierState) -> float:
	if s.has_tool("solvant"): return bal.brush_radius[2]
	if s.has_tool("eponge"): return bal.brush_radius[1]
	return bal.brush_radius[0]

func _strength(s: AtelierState) -> float:
	var a: float = bal.scrub_strength[clampi(int(s.easel.get("dirt", 1)) - 1, 0, 2)]
	return minf(0.95, a * (1.5 if s.has_tool("solvant") else 1.0))

## Passages nécessaires pour qu'une case soit propre.
func passes_needed(s: AtelierState) -> int:
	return roundi(1.2 / _strength(s)) + 1

func value_of(c: Dictionary) -> int:
	return int(round(c.val * (1.0 - float(c.get("dmg", 0)) / 100.0)))

func _scrub(s: AtelierState, cells: Array) -> Array[Dictionary]:
	if s.easel.is_empty() or s.easel.revealed: return _no("rien_a_frotter")
	var e := s.easel
	var need := passes_needed(s)
	var n: int = bal.grid_w * bal.grid_h
	var ev: Array[Dictionary] = []
	var newly := 0
	for c in cells:
		var i := int(c)
		if i < 0 or i >= n: continue
		e.hits[i] += 1
		if e.grid[i] < need:
			e.grid[i] += 1
			if e.grid[i] == need:
				e.cleaned += 1
				newly += 1
		elif s.has_tool("solvant") and e.hits[i] > need + bal.solvent_overscrub and e.hits[i] % 6 == 0 and e.dmg < bal.damage_max:
			e.dmg += bal.damage_step
			ev.append({"type": "damaged", "cell": i, "dmg": e.dmg})
	if newly > 0:
		ev.append({"type": "cleaned", "share": float(e.cleaned) / n})
	if float(e.cleaned) / n > bal.reveal_share:
		e.revealed = true
		s.stats.cleaned += 1
		if e.tier == 2: s.stats.masterpieces += 1
		ev.append({"type": "revealed", "tier": e.tier, "pid": e.pid, "minor": e.minor, "value": value_of(e),
			"on_wall": s.wall.has(e.pid), "dealer": dealer_price(e)})
	return ev

# --- Décider --------------------------------------------------------------------------------

func dealer_price(c: Dictionary) -> int:
	return int(round(value_of(c) * bal.dealer_share))

func can_hang(s: AtelierState) -> bool:
	return not s.easel.is_empty() and s.easel.revealed and s.easel.tier == 2 \
		and not s.wall.has(s.easel.pid) and s.wall.size() < bal.wall_size

func _place(s: AtelierState, to: String) -> Array[Dictionary]:
	if s.easel.is_empty() or not s.easel.revealed: return _no("pas_revele")
	var c := s.easel
	var ev: Array[Dictionary] = []
	match to:
		"dealer":
			var p := dealer_price(c)
			s.money += p
			ev.append({"type": "sold_to_dealer", "price": p, "money": s.money})
		"crate":
			if s.crate.size() >= bal.crate_size: return _no("caisse_pleine")
			s.crate.append(_keep(c))
			ev.append({"type": "crated", "index": s.crate.size() - 1, "lot": s.crate.back()})
		"wall":
			if not can_hang(s): return _no("pas_accrochable")
			s.wall.append(c.pid)
			ev.append({"type": "hung", "pid": c.pid, "prestige": prestige(s)})
			var set_id := set_of(c.pid)
			if set_id != "" and set_complete(s, set_id):
				ev.append({"type": "set_complete", "set": set_id, "name": set_name(set_id)})
		_:
			return _no("destination_inconnue")
	s.easel = {}
	return ev

## Ce qu'on garde d'une toile une fois nettoyée (sans la grille du nettoyage).
func _keep(c: Dictionary) -> Dictionary:
	return {"tier": c.tier, "pid": c.pid, "minor": c.minor, "val": value_of(c), "frame": c.frame,
		"art_seed": c.art_seed, "landscape": c.landscape, "dmg": 0}

func set_of(pid: String) -> String:
	var p := db.painting(StringName(pid))
	if p == null or p.artist == null: return ""
	for st in bal.sets:
		if (st.artists as Array).has(String(p.artist.id)):
			return st.id
	return ""

func set_name(id: String) -> String:
	for st in bal.sets:
		if st.id == id: return st.name
	return id

func set_members(id: String) -> Array:
	var out := []
	for st in bal.sets:
		if st.id == id:
			for pid in db.sorted_values(db.paintings):
				if (st.artists as Array).has(String(pid.artist.id)):
					out.append(String(pid.id))
	return out

func set_complete(s: AtelierState, id: String) -> bool:
	var m := set_members(id)
	return not m.is_empty() and m.all(func(pid): return s.wall.has(pid))

## Bonus des enchères dû au mur : chaque chef-d'œuvre, plus chaque série complète.
func prestige(s: AtelierState) -> float:
	var b := s.wall.size() * bal.wall_bonus
	for st in bal.sets:
		if set_complete(s, st.id):
			b += bal.set_bonus
	return b

func _buy_tool(s: AtelierState, id: String) -> Array[Dictionary]:
	for t in bal.tools:
		if t.id == id:
			if s.has_tool(id): return _no("deja_la")
			if s.money < t.price: return _no("pas_assez_d_argent")
			s.money -= t.price
			s.tools.append(id)
			var ev: Array[Dictionary] = [{"type": "tool_bought", "id": id, "money": s.money}]
			if id == "loupe":
				s.etal.clear()
				_fill_etal(s)
				ev.append({"type": "etal_refreshed", "etal": s.etal.duplicate(true)})
			return ev
	return _no("outil_inconnu")

# --- La vente : le joueur tient le marteau ------------------------------------------------------

func _open_sale(s: AtelierState) -> Array[Dictionary]:
	if not s.sale.is_empty(): return _no("vente_en_cours")
	var buys := []
	for k in bal.buy_lots:
		var lot := make_lot(s)
		lot.won = true
		buys.append(lot)
	s.sale = {"queue": s.crate.duplicate(true), "i": -1, "total": 0, "state": "", "price": 0, "bidders": [],
		"buys": buys, "bi": -1, "spent": 0, "mode": "sell"}
	s.crate.clear()
	var ev: Array[Dictionary] = [{"type": "sale_opened", "count": s.sale.queue.size()}]
	ev.append_array(_next_lot(s))
	return ev

func _next_lot(s: AtelierState) -> Array[Dictionary]:
	if s.sale.is_empty(): return _no("pas_de_vente")
	if s.sale.state in ["run", "buy"]: return _no("lot_en_cours")
	if s.sale.get("mode", "sell") == "buy": return _next_buy(s)
	s.sale.i += 1
	if s.sale.i >= s.sale.queue.size():
		return _next_buy(s)
	var c: Dictionary = s.sale.queue[s.sale.i]
	var v := value_of(c)
	var pr := prestige(s)
	var n := 4 if s.has_tool("crieur") else 3
	var bidders := []
	for k in n:
		var b: Dictionary = bal.bidders[k]
		bidders.append({"id": b.id, "name": b.name, "number": b.number,
			"limit": int(v * s.rng.randf_range(bal.rival_min, bal.rival_max) * (1.0 + pr)),
			"out": false, "trembling": false})
	s.sale.bidders = bidders
	s.sale.v = v
	s.sale.price = int(round(v * bal.sale_open_share))
	s.sale.state = "run"
	return [{"type": "lot_up", "index": s.sale.i, "count": s.sale.queue.size(), "lot": c, "price": s.sale.price,
		"value": v, "dealer": int(round(v * bal.dealer_share)), "bidders": bidders.duplicate(true)}]

func _sale_tick(s: AtelierState) -> Array[Dictionary]:
	if s.sale.is_empty() or s.sale.state != "run": return _no("pas_d_enchere")
	var sale := s.sale
	sale.price = int(round(sale.price + sale.v * bal.sale_step_share + 5))
	var ev: Array[Dictionary] = [{"type": "price", "price": sale.price}]
	for b in sale.bidders:
		if b.out: continue
		if b.trembling and sale.price > b.limit:
			b.out = true
			b.trembling = false
			ev.append({"type": "bidder_out", "id": b.id, "price": sale.price})
		elif not b.trembling and sale.price > b.limit * bal.tremble_at:
			b.trembling = true
			ev.append({"type": "bidder_trembles", "id": b.id})
	var left: int = sale.bidders.filter(func(x): return not x.out).size()
	if left == 0:
		var c: Dictionary = sale.queue[sale.i]
		c.val = int(round(c.val * bal.bought_in_share))
		s.crate.append(c)
		sale.state = "bought_in"
		ev.append({"type": "bought_in", "lot": c})
	return ev

func _hammer(s: AtelierState) -> Array[Dictionary]:
	if s.sale.is_empty() or s.sale.state != "run": return _no("pas_d_enchere")
	var sale := s.sale
	var active: Array = sale.bidders.filter(func(x): return not x.out)
	active.sort_custom(func(a, b): return a.limit > b.limit)
	var w: Dictionary = active[0]
	var price: int = sale.price
	s.money += price
	sale.total += price
	sale.state = "sold"
	s.stats.sold += 1
	s.stats.best_sale = maxi(s.stats.best_sale, price)
	var c: Dictionary = sale.queue[sale.i]
	return [{"type": "hammered", "winner": w.id, "name": w.name, "price": price, "money": s.money,
		"dealer": int(round(sale.v * bal.dealer_share)), "lot": c}]

# --- La vente : le joueur achète ---------------------------------------------------------------

func _next_buy(s: AtelierState) -> Array[Dictionary]:
	var sale := s.sale
	sale.mode = "buy"
	sale.bi += 1
	if sale.bi >= sale.buys.size():
		var total: int = sale.total
		var spent: int = sale.spent
		s.sale = {}
		return [{"type": "sale_over", "total": total, "spent": spent, "money": s.money}]
	var lot: Dictionary = sale.buys[sale.bi]
	sale.price = maxi(5, int(round(lot.price * bal.buy_open_share / 5.0)) * 5)
	sale.step = maxi(5, int(round(lot.price * bal.buy_step_share / 5.0)) * 5)
	sale.pote_limit = int(lot.price * s.rng.randf_range(bal.pote_min, bal.pote_max))
	sale.leader = "pote"
	sale.count = 0
	sale.state = "buy"
	return [{"type": "buy_up", "index": sale.bi, "count": sale.buys.size(), "lot": lot, "price": sale.price,
		"step": sale.step, "pote": bal.pote.name}]

## Tu lèves ta palette : le prix monte d'un pas et le compte repart de zéro.
func _bid(s: AtelierState) -> Array[Dictionary]:
	if s.sale.is_empty() or s.sale.get("state", "") != "buy": return _no("pas_d_achat")
	var sale := s.sale
	if sale.leader == "toi": return _no("deja_en_tete")
	if s.money < sale.price + sale.step: return _no("pas_assez_d_argent")
	sale.price += sale.step
	sale.leader = "toi"
	sale.count = 0
	return [{"type": "bid", "who": "toi", "price": sale.price}]

## Le commissaire-priseur compte : « une fois… deux fois… trois fois ». Ton pote peut relancer.
func _buy_tick(s: AtelierState) -> Array[Dictionary]:
	if s.sale.is_empty() or s.sale.get("state", "") != "buy": return _no("pas_d_achat")
	var sale := s.sale
	if sale.leader == "toi" and sale.price + sale.step <= sale.pote_limit and s.rng.chance(bal.pote_reply):
		sale.price += sale.step
		sale.leader = "pote"
		sale.count = 0
		return [{"type": "bid", "who": "pote", "price": sale.price}]
	sale.count += 1
	var ev: Array[Dictionary] = [{"type": "going", "n": sale.count, "leader": sale.leader}]
	if sale.count < 3: return ev
	var lot: Dictionary = sale.buys[sale.bi]
	sale.state = "bought" if sale.leader == "toi" else "lost"
	if sale.leader == "toi":
		s.money -= sale.price
		sale.spent += sale.price
		var won := lot.duplicate(true)
		won.price = 0
		# La toile achetée arrive au grenier : elle prend la première place de l'étal.
		if s.etal.size() >= bal.etal_size: s.etal.pop_back()
		s.etal.insert(0, won)
		ev.append({"type": "buy_won", "price": sale.price, "lot": won, "money": s.money})
	else:
		ev.append({"type": "buy_lost", "price": sale.price, "name": bal.pote.name})
	return ev

# --- Vautrin ----------------------------------------------------------------------------------

func debt(s: AtelierState) -> Dictionary:
	return bal.debts[mini(s.debt_index, bal.debts.size() - 1)]

func _tick(s: AtelierState, dt: float) -> Array[Dictionary]:
	if s.debt_index >= bal.debts.size(): return []
	var before := s.debt_time
	s.debt_time = maxf(0.0, s.debt_time - dt)
	var ev: Array[Dictionary] = []
	if floor(before) != floor(s.debt_time) and s.debt_time < 15.0:
		ev.append({"type": "clock_tick", "left": s.debt_time})
	if s.debt_time <= 0.0:
		ev.append_array(_vautrin(s))
	return ev

func _vautrin(s: AtelierState) -> Array[Dictionary]:
	var d := debt(s)
	var ev: Array[Dictionary] = []
	if s.money >= d.amount:
		s.money -= d.amount
		ev.append({"type": "vautrin_paid", "amount": d.amount, "money": s.money})
	elif s.wall.is_empty():
		s.missing = d.amount - s.money
		s.outcome = "ferme"
		return [{"type": "vautrin_closes", "missing": s.missing}]
	else:
		var pid: String = s.rng.pick(s.wall)
		s.wall.erase(pid)
		s.money = 0
		s.stats.seized += 1
		ev.append({"type": "vautrin_seizes", "pid": pid, "amount": d.amount, "money": s.money})
	s.debt_index += 1
	if s.debt_index >= bal.debts.size():
		s.outcome = "libre"
		ev.append({"type": "free", "money": s.money, "wall": s.wall.size()})
	else:
		s.debt_time = debt(s).seconds
		ev.append({"type": "next_debt", "index": s.debt_index, "amount": debt(s).amount, "seconds": s.debt_time})
	return ev

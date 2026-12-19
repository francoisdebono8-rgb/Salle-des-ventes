class_name Rules
extends RefCounted
## Le cerveau du jeu. Une seule porte d'entrée : apply(état, action) -> événements.
## Une action est une donnée : {"type": "bid"}, {"type": "inspect", "uid": 3, "tool": "uv"}…
## Aucune image, aucun son, aucune animation ici. L'affichage rejoue les événements.

var db: ContentDB
var bal: Balance

func _init(content: ContentDB, balance: Balance) -> void:
	db = content
	bal = balance

func new_run(run_seed: int) -> RunState:
	var s := RunState.new()
	s.run_seed = run_seed
	s.rng = SeededRng.new(run_seed)
	s.money = bal.start_money
	s.tools = bal.starting_tools.duplicate()
	s.frames = bal.frames_start
	s.gallery = []
	for i in s.frames: s.gallery.append(-1)
	WeekGenerator.generate(s, db, bal)
	return s

func apply(s: RunState, action: Dictionary) -> Array[Dictionary]:
	var t: String = action.get("type", "")
	match [s.day, t]:
		[RunState.Day.CATALOGUE, "toggle_lot"]: return _toggle_lot(s, int(action.uid))
		[RunState.Day.CATALOGUE, "reroll"]: return _reroll(s)
		[RunState.Day.CATALOGUE, "next_day"]: return _goto(s, RunState.Day.INSPECTION)
		[RunState.Day.INSPECTION, "inspect"]:
			return Inspection.use_tool(s, int(action.uid), StringName(action.tool))
		[RunState.Day.INSPECTION, "next_day"]: return _start_auction(s)
		[RunState.Day.AUCTION, "bid"]: return Auction.bid(s, bal)
		[RunState.Day.AUCTION, "hammer"]: return _hammer(s)
		[RunState.Day.APPRAISAL, "next_day"]: return _goto(s, RunState.Day.GALLERY)
		[RunState.Day.GALLERY, "hang"]: return _hang(s, int(action.uid), int(action.frame))
		[RunState.Day.GALLERY, "unhang"]: return _unhang(s, int(action.frame))
		[RunState.Day.GALLERY, "vernissage"]: return _vernissage(s)
		[RunState.Day.SATURDAY, "buy"]: return Shop.buy(s, db, bal, StringName(action.item))
		[RunState.Day.SATURDAY, "next_day"]: return _goto_sunday(s)
		[RunState.Day.SUNDAY, "pay"]: return _pay(s)
	return [{"type": "rejected", "reason": "action_impossible", "day": s.day, "action": t}]

# --- Lundi -------------------------------------------------------------------

func reroll_cost(s: RunState) -> int:
	return bal.reroll_base_cost + bal.reroll_cost_growth * s.reroll_count

func _toggle_lot(s: RunState, uid: int) -> Array[Dictionary]:
	var lot := s.find_lot(uid)
	if lot == null:
		return [{"type": "rejected", "reason": "lot_inconnu"}]
	if not lot.selected and s.selected_lots().size() >= bal.max_selected_lots:
		return [{"type": "rejected", "reason": "trop_de_lots", "max": bal.max_selected_lots}]
	lot.selected = not lot.selected
	return [{"type": "lot_toggled", "uid": uid, "selected": lot.selected}]

func _reroll(s: RunState) -> Array[Dictionary]:
	var cost := reroll_cost(s)
	if s.money < cost:
		return [{"type": "rejected", "reason": "pas_assez_d_argent", "needed": cost}]
	s.money -= cost
	s.reroll_count += 1
	var ev: Array[Dictionary] = [{"type": "money", "delta": -cost, "total": s.money}]
	ev.append_array(WeekGenerator.generate(s, db, bal))
	return ev

# --- Mercredi ----------------------------------------------------------------

func _start_auction(s: RunState) -> Array[Dictionary]:
	s.auction_queue.clear()
	for l in s.selected_lots():
		s.auction_queue.append(l.uid)
	s.auction_index = 0
	if s.auction_queue.is_empty():
		var ev := _goto(s, RunState.Day.AUCTION)
		ev.append_array(_goto(s, RunState.Day.APPRAISAL))
		ev.append_array(Appraisal.run(s))
		return ev
	var ev := _goto(s, RunState.Day.AUCTION)
	ev.append_array(Auction.open_lot(s, db, bal))
	return ev

func _hammer(s: RunState) -> Array[Dictionary]:
	var ev := Auction.hammer(s, db, bal)
	if s.current_auction_lot() != null:
		ev.append_array(Auction.open_lot(s, db, bal))
	else:
		ev.append_array(_goto(s, RunState.Day.APPRAISAL))
		ev.append_array(Appraisal.run(s))
	return ev

# --- Vendredi ----------------------------------------------------------------

func _hang(s: RunState, uid: int, frame: int) -> Array[Dictionary]:
	if frame < 0 or frame >= s.gallery.size():
		return [{"type": "rejected", "reason": "cadre_inconnu"}]
	var owned := false
	for l in s.collection:
		if l.uid == uid: owned = true
	if not owned:
		return [{"type": "rejected", "reason": "pas_a_toi"}]
	var prev := s.gallery.find(uid)
	if prev >= 0:
		s.gallery[prev] = s.gallery[frame]  # échange si on déplace
	s.gallery[frame] = uid
	return [{"type": "hung", "uid": uid, "frame": frame, "gallery": s.gallery.duplicate()}]

func _unhang(s: RunState, frame: int) -> Array[Dictionary]:
	if frame < 0 or frame >= s.gallery.size():
		return [{"type": "rejected", "reason": "cadre_inconnu"}]
	s.gallery[frame] = -1
	return [{"type": "unhung", "frame": frame, "gallery": s.gallery.duplicate()}]

func preview_has_paintings(s: RunState) -> bool:
	return s.gallery.any(func(u): return u >= 0)

func _vernissage(s: RunState) -> Array[Dictionary]:
	var result := GalleryScoring.score(s, bal)
	var ev: Array[Dictionary] = result.events
	var total: int = result.total
	var fakes := 0
	for l in result.sold:
		s.collection.erase(l)
		if l.is_fake: fakes += 1
	for i in s.gallery.size(): s.gallery[i] = -1
	s.money += total
	s.total_sales += total
	s.best_sale = maxi(s.best_sale, total)
	if fakes > 0:
		s.reputation -= fakes * bal.reputation_loss_per_fake
		ev.append({"type": "reputation", "delta": -fakes * bal.reputation_loss_per_fake, "total": s.reputation})
	elif total > 0:
		s.reputation += 1
		ev.append({"type": "reputation", "delta": 1, "total": s.reputation})
	ev.append({"type": "money", "delta": total, "total": s.money})
	ev.append_array(_goto(s, RunState.Day.SATURDAY))
	return ev

# --- Samedi ------------------------------------------------------------------

func _goto_sunday(s: RunState) -> Array[Dictionary]:
	s.shop_bought.clear()
	var ev := _goto(s, RunState.Day.SUNDAY)
	ev.append({"type": "debt_due", "amount": Economy.due(s, bal), "money": s.money})
	return ev

# --- Dimanche ----------------------------------------------------------------

func _pay(s: RunState) -> Array[Dictionary]:
	var ev := Economy.pay(s, bal)
	if s.day == RunState.Day.BANKRUPT:
		return ev
	s.week += 1
	s.reroll_count = 0
	ev.append_array(_goto(s, RunState.Day.CATALOGUE))
	ev.append_array(WeekGenerator.generate(s, db, bal))
	return ev

func _goto(s: RunState, d: RunState.Day) -> Array[Dictionary]:
	s.day = d
	return [{"type": "day_changed", "day": d, "week": s.week}]

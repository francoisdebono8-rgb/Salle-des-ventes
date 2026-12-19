class_name Sale
extends RefCounted
## Mercredi, la vente : enchère anglaise à palette maintenue.
## Tant qu'au moins deux enchérisseurs tiennent, le prix monte d'un pas à chaque tic.
## Le joueur tient sa palette (hold) ; s'il la baisse (release), il sort pour ce lot.
## Chaque rival a une limite secrète, trahie par sa cigarette (± bruit seedé).
## Quand plus personne ne relance : une fois, deux fois, trois fois… adjugé.

static func apply(r: Rules, s: RunState, a: Dictionary) -> Array[Dictionary]:
	if s.sale.is_empty(): return r._no("pas_de_lot")
	match a.type:
		"hold":
			if s.sale.player != "waiting": return r._no("deja_sorti" if s.sale.player == "out" else "deja_leve")
			if s.money < s.sale.price:
				return [{"type": "palette_forced", "reason": "pas_assez_d_argent", "money": s.money}]
			s.sale.player = "in"
			s.sale.going = 0
			return [{"type": "player_in", "price": s.sale.price}]
		"release":
			if s.sale.player != "in": return r._no("pas_leve")
			s.sale.player = "out"
			s.sale.going = 0
			var ev: Array[Dictionary] = [{"type": "player_out", "price": s.sale.price}]
			return ev
		"sale_tick":
			return _tick(r, s)
	return r._no("action_inconnue")

static func open_lot(r: Rules, s: RunState) -> Array[Dictionary]:
	if s.sale_index >= s.lots.size():
		s.sale = {}
		s.phase = "vernissage"
		return [{"type": "sale_over", "bought": s.lots.filter(func(l): return l.sold_to == "player").size()}]
	var lot: Dictionary = s.lots[s.sale_index]
	var p := r.db.painting(StringName(lot.pid))
	var est: int = lot.estimate
	var opening := r.bal.opening_for(est)
	var all := r.db.sorted_values(r.db.rivals)
	s.rng.shuffle(all)
	var count := r.bal.rivals_per_lot + (1 if s.grand_rule != "" else 0)
	var chosen := all.slice(0, mini(count, all.size()))
	if s.grand_rule == "whitcomb" and not chosen.any(func(x): return String(x.id) == "americain"):
		chosen[chosen.size() - 1] = r.db.rivals[&"americain"]
	var tags := p.tags()
	var rivals := []
	for rv: RivalData in chosen:
		var ratio := rv.max_ratio + r.bal.rival_ratio_per_week * (s.week - 1)
		for t in rv.favourite_tags:
			if tags.has(t):
				ratio += rv.taste_bonus
				break
		match rv.style:
			RivalData.Style.BLUFFEUR: ratio += s.rng.randf_range(-0.15, 0.2)
			RivalData.Style.OBSTINE: ratio += 0.1
		ratio += s.rng.randf_range(-0.08, 0.08)
		var sniffed := false
		if lot.fake:
			var flair := rv.eye * float(6 - int(lot.quality)) / 5.0
			sniffed = s.rng.chance(flair)
			if sniffed:
				ratio = 0.55
		var limit := int(est * ratio)
		if s.grand_rule == "whitcomb" and String(rv.id) == "americain":
			limit = maxi(limit, est * 2)
		var purse: int = s.purses.get(String(rv.id), 0)
		limit = mini(limit, purse)
		rivals.append({"id": String(rv.id), "name": rv.display_name, "limit": limit,
			"in": limit >= opening, "noise": snappedf(s.rng.randf_range(-1, 1) * r.bal.cigarette_noise, 0.001),
			"sniffed": sniffed})
	s.sale = {"price": opening, "opening": opening, "step": r.bal.step_for(est), "player": "waiting",
		"going": 0, "rivals": rivals, "leader": ""}
	_update_leader(s)
	return [{"type": "lot_opened", "index": s.sale_index, "count": s.lots.size(), "pid": lot.pid,
		"price": opening, "estimate": est, "rivals": rivals.map(func(x): return x.id)}]

static func _count(s: RunState) -> int:
	return s.sale.rivals.filter(func(x): return x.in).size()

static func _bidders(s: RunState) -> int:
	return _count(s) + (1 if s.sale.player == "in" else 0)

static func _update_leader(s: RunState) -> void:
	# Le meneur affiché : le joueur s'il tient, sinon le rival qui a le plus de marge.
	if s.sale.player == "in":
		s.sale.leader = "player"
		return
	var best := ""
	var best_limit := -1
	for x in s.sale.rivals:
		if x.in and x.limit > best_limit:
			best = x.id
			best_limit = x.limit
	s.sale.leader = best

static func _tick(r: Rules, s: RunState) -> Array[Dictionary]:
	var ev: Array[Dictionary] = []
	var sale := s.sale
	if _bidders(s) >= 2:
		var next: int = sale.price + sale.step
		# Le joueur ne peut pas dépasser l'argent en poche : la palette retombe seule.
		if sale.player == "in" and next > s.money:
			sale.player = "out"
			ev.append({"type": "palette_forced", "reason": "pas_assez_d_argent", "money": s.money})
		# Les rivaux dont la limite est dépassée lâchent. S'ils lâchent tous et que le joueur
		# n'est plus là, celui qui a la plus haute limite reste (il gagne au prix actuel).
		var dropping: Array = sale.rivals.filter(func(x): return x.in and x.limit < next)
		var staying: int = _count(s) - dropping.size()
		if staying == 0 and sale.player != "in" and not dropping.is_empty():
			dropping.sort_custom(func(a, b): return a.limit > b.limit or (a.limit == b.limit and a.id < b.id))
			dropping.pop_front()
		for x in dropping:
			x.in = false
			ev.append({"type": "rival_out", "id": x.id, "price": sale.price})
		if _bidders(s) >= 2:
			sale.price = next
			sale.going = 0
			_update_leader(s)
			ev.append({"type": "price", "price": next, "leader": sale.leader})
			return ev
	_update_leader(s)
	sale.going += 1
	if sale.going < r.bal.going_ticks:
		ev.append({"type": "going", "n": sale.going, "leader": sale.leader, "price": sale.price})
		return ev
	ev.append_array(_hammer(r, s))
	return ev

static func _hammer(r: Rules, s: RunState) -> Array[Dictionary]:
	var lot: Dictionary = s.lots[s.sale_index]
	var winner: String = s.sale.leader
	var price: int = s.sale.price if winner != "" else 0
	lot.sold_to = winner
	lot.price = price
	var ev: Array[Dictionary] = [{"type": "sold", "index": s.sale_index, "winner": winner, "price": price,
		"pid": lot.pid, "estimate": lot.estimate, "masterpiece": lot.estimate >= 7000}]
	if winner == "player":
		s.money -= price
		s.collection.append({"pid": lot.pid, "fake": lot.fake, "known": lot.marked})
		s.stats.bought += 1
		if lot.fake: s.stats.fakes_bought += 1
		ev.append({"type": "money", "money": s.money, "delta": -price})
	elif winner != "":
		s.purses[winner] = maxi(0, int(s.purses.get(winner, 0)) - price)
		# Bluff réussi : un rival a payé un faux, ou bien plus que l'estimation.
		if lot.fake or price > lot.estimate:
			s.stats.bluffs += 1
	s.sale_index += 1
	ev.append_array(open_lot(r, s))
	return ev

## Signal « avant » : la part de marge qui reste au rival, de 1 (détendu) à 0 (il va céder).
static func cigarette(s: RunState, rival: Dictionary) -> float:
	if not rival.in:
		return 0.0
	var span: float = maxf(1.0, float(rival.limit - s.sale.opening))
	var left := float(rival.limit - s.sale.price) / span
	return clampf(left + float(rival.noise), 0.0, 1.0)

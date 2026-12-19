class_name Auction
extends RefCounted
## Mercredi : un lot à la fois. Chaque rival a un plafond secret, calculé à l'ouverture
## à partir de ses goûts, de son style et de son flair pour les faux.
## Le joueur enchérit (+10 %) ; un seul rival répond à chaque fois ; le minuteur
## de l'affichage envoie « hammer » quand personne ne relance.

static func step(price: int, bal: Balance) -> int:
	return int(ceil(price * (1.0 + bal.bid_step) / 50.0)) * 50

## Plafond conseillé au joueur, avec ce qu'il sait (estimation, ses notes d'inspection).
## 0 = un défaut a été trouvé : ne pas monter.
static func advised_ceiling(lot: Lot, bal: Balance) -> int:
	if not lot.found_defects.is_empty():
		return 0
	var ratio := bal.advice_ratio_inspected if not lot.inspected_tools.is_empty() else bal.advice_ratio_blind
	return int(lot.estimate * ratio / 50.0) * 50

static func open_lot(s: RunState, db: ContentDB, bal: Balance) -> Array[Dictionary]:
	var lot := s.current_auction_lot()
	if lot == null:
		return []
	var all := db.sorted_values(db.rivals)
	s.rng.shuffle(all)
	s.auction_rivals.clear()
	s.auction_rival_max.clear()
	var tags := lot.painting.tags()
	for i in mini(bal.rivals_per_lot, all.size()):
		var r: RivalData = all[i]
		var ratio := r.max_ratio
		for t in r.favourite_tags:
			if tags.has(t):
				ratio += r.taste_bonus
				break
		match r.style:
			RivalData.Style.BLUFFEUR: ratio += s.rng.randf_range(-0.15, 0.2)
			RivalData.Style.OBSTINE: ratio += 0.1
		if lot.is_fake:
			var flair := r.eye * float(6 - lot.forger_quality) / 5.0
			if s.rng.chance(flair):
				ratio = 0.15
		var cap := mini(r.budget, int(lot.estimate * ratio))
		s.auction_rivals.append(r.id)
		s.auction_rival_max[r.id] = cap
	s.auction_price = int(round(lot.estimate * bal.opening_ratio / 50.0)) * 50
	s.auction_leader = &""
	return [{"type": "lot_opened", "uid": lot.uid, "price": s.auction_price,
		"rivals": s.auction_rivals.duplicate(), "index": s.auction_index,
		"count": s.auction_queue.size()}]

static func bid(s: RunState, bal: Balance) -> Array[Dictionary]:
	var lot := s.current_auction_lot()
	if lot == null:
		return [{"type": "rejected", "reason": "pas_de_lot"}]
	if s.auction_leader == &"player":
		return [{"type": "rejected", "reason": "deja_en_tete"}]
	var next := s.auction_price if s.auction_leader == &"" else step(s.auction_price, bal)
	if next > s.money:
		return [{"type": "rejected", "reason": "pas_assez_d_argent", "needed": next}]
	s.auction_price = next
	s.auction_leader = &"player"
	var ev: Array[Dictionary] = [{"type": "bid", "who": &"player", "price": next}]
	# Un seul rival répond : celui dont le plafond est le plus haut.
	var counter := step(next, bal)
	var best: StringName = &""
	var best_cap := -1
	for r in s.auction_rivals:
		var cap: int = s.auction_rival_max[r]
		if cap >= counter and cap > best_cap:
			best = r
			best_cap = cap
	if best != &"":
		s.auction_price = counter
		s.auction_leader = best
		ev.append({"type": "bid", "who": best, "price": counter})
	return ev

## Le marteau tombe : le meneur gagne. Sans meneur, les rivaux se départagent entre eux.
static func hammer(s: RunState, db: ContentDB, bal: Balance) -> Array[Dictionary]:
	var lot := s.current_auction_lot()
	if lot == null:
		return [{"type": "rejected", "reason": "pas_de_lot"}]
	if s.auction_leader == &"":
		var caps := []
		for r in s.auction_rivals:
			if s.auction_rival_max[r] >= s.auction_price:
				caps.append([s.auction_rival_max[r], r])
		caps.sort_custom(func(a, b): return a[0] > b[0] or (a[0] == b[0] and String(a[1]) < String(b[1])))
		if not caps.is_empty():
			s.auction_leader = caps[0][1]
			if caps.size() > 1:
				s.auction_price = maxi(s.auction_price, mini(caps[0][0], step(caps[1][0], bal)))
	lot.sold_to = s.auction_leader
	lot.price_paid = s.auction_price if s.auction_leader != &"" else 0
	var ev: Array[Dictionary] = [{"type": "hammer", "uid": lot.uid, "winner": lot.sold_to, "price": lot.price_paid}]
	if lot.sold_to == &"player":
		s.money -= lot.price_paid
		s.collection.append(lot)
		ev.append({"type": "money", "delta": -lot.price_paid, "total": s.money})
	s.auction_index += 1
	return ev

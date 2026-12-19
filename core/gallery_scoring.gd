class_name GalleryScoring
extends RefCounted
## Vendredi : le vernissage. Moteur de combos à deux nombres, comme Balatro :
## Valeur (francs) × Multi. Les cadres se déclenchent de gauche à droite.
## Chaque étape produit un événement avec les totaux en cours : l'affichage les rejoue
## un par un (note suivante de la gamme, compteur qui roule). Le total n'est jamais
## montré avant.

static func score(s: RunState, bal: Balance) -> Dictionary:
	var ev: Array[Dictionary] = []
	var hung: Array = []  # [index de cadre, Lot]
	for i in s.gallery.size():
		var uid := s.gallery[i]
		if uid >= 0:
			var l := s.find_lot(uid)
			if l: hung.append([i, l])
	var acc := {"value": 0.0, "multi": 1.0}
	for k in hung.size():
		_score_one(hung, k, acc, ev, true)
	if s.demand_tag != &"":
		for h in hung:
			if h[1].painting.tags().has(s.demand_tag):
				acc.multi += bal.demand_multi_bonus
				ev.append({"type": "demand_met", "tag": s.demand_tag, "add_multi": bal.demand_multi_bonus,
					"value": acc.value, "multi": acc.multi})
				break
	if s.reputation > 0:
		var rep_bonus := 0.1 * s.reputation
		acc.multi += rep_bonus
		ev.append({"type": "reputation_bonus", "add_multi": rep_bonus, "value": acc.value, "multi": acc.multi})
	var total := int(round(acc.value * acc.multi / 10.0)) * 10
	ev.append({"type": "vernissage_total", "value": acc.value, "multi": acc.multi, "total": total})
	return {"events": ev, "total": total, "sold": hung.map(func(h): return h[1])}

static func _score_one(hung: Array, k: int, acc: Dictionary, ev: Array[Dictionary], allow_retrigger: bool) -> void:
	var frame: int = hung[k][0]
	var lot: Lot = hung[k][1]
	acc.value += lot.true_value
	ev.append({"type": "painting_scored", "frame": frame, "uid": lot.uid, "add_value": lot.true_value,
		"value": acc.value, "multi": acc.multi})
	if lot.is_fake:
		return  # un faux n'active aucun effet
	for e in lot.painting.effects:
		if not _condition(e, hung, k):
			continue
		match e.op:
			GalleryEffect.Op.ADD_VALUE:
				acc.value += e.amount
			GalleryEffect.Op.ADD_MULTI:
				acc.multi += e.amount
			GalleryEffect.Op.MUL_MULTI:
				acc.multi *= e.amount
			GalleryEffect.Op.RETRIGGER_LEFT:
				if allow_retrigger and k > 0:
					ev.append({"type": "retrigger", "frame": frame, "target_frame": hung[k - 1][0],
						"label": e.label, "value": acc.value, "multi": acc.multi})
					_score_one(hung, k - 1, acc, ev, false)
				continue
		ev.append({"type": "effect", "frame": frame, "uid": lot.uid, "label": e.label, "op": e.op,
			"amount": e.amount, "value": acc.value, "multi": acc.multi})

static func _condition(e: GalleryEffect, hung: Array, k: int) -> bool:
	var lot: Lot = hung[k][1]
	match e.when:
		GalleryEffect.When.ALWAYS:
			return true
		GalleryEffect.When.IS_LEFTMOST:
			return k == 0
		GalleryEffect.When.IS_RIGHTMOST:
			return k == hung.size() - 1
		GalleryEffect.When.NEIGHBOUR_SHARES_TAG:
			var mine := _family(lot, e.tag)
			for n in [k - 1, k + 1]:
				if n >= 0 and n < hung.size() and hung[n][0] == hung[k][0] + (n - k):
					if _family(hung[n][1], e.tag) == mine:
						return true
			return false
		GalleryEffect.When.COUNT_TAG_AT_LEAST:
			var c := 0
			for h in hung:
				if h[1].painting.tags().has(e.tag): c += 1
			return c >= e.count
	return false

static func _family(lot: Lot, family: StringName) -> StringName:
	var p := lot.painting
	match family:
		&"movement": return p.artist.movement if p.artist else &""
		&"artist": return p.artist.id if p.artist else &""
		&"color": return p.color
		_: return p.subject

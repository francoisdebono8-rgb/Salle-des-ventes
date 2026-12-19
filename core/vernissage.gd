class_name Vernissage
extends RefCounted
## Samedi, le vernissage. Recette = cote × engouement, façon Balatro.
## Cote : somme des cotes des toiles accrochées. Engouement : 1 + bonus des combinaisons,
## puis multiplicateurs. Au plus 5 types de combinaisons (paire, école, rétrospective,
## thème, mur complet) pour rester lisible.
## Un faux non repéré accroché ne rapporte rien, coûte 1 de réputation et quitte la collection.

static func apply(r: Rules, s: RunState, a: Dictionary) -> Array[Dictionary]:
	match a.type:
		"hang":
			var idx: Array = a.get("indices", [])
			var dress := r.rel_has(s, "maquiller_faux")
			var clean := []
			for i in idx:
				var k := int(i)
				if not clean.has(k) and s.hangable(k, dress):
					clean.append(k)
			s.hung = clean.slice(0, s.frames)
			return [{"type": "hung", "indices": s.hung.duplicate()}]
		"open_doors":
			var res := score(r, s, s.hung)
			var ev: Array[Dictionary] = []
			ev.append_array(res.steps)
			s.receipt = res.receipt
			s.money += res.receipt
			s.reputation -= res.rep_loss
			s.stats.best_receipt = maxi(s.stats.best_receipt, res.receipt)
			# Les faux démasqués pendant la soirée quittent la collection.
			var burned: Array = res.burned
			burned.sort()
			burned.reverse()
			for i in burned:
				s.collection.remove_at(i)
			s.hung = []
			ev.append({"type": "receipt", "receipt": res.receipt, "cote": res.cote,
				"engouement": res.engouement, "money": s.money, "debt": s.debt,
				"reputation": s.reputation})
			if s.reputation <= 0:
				s.outcome = "discredit"
				s.phase = "fin"
				ev.append({"type": "discredited"})
			else:
				s.phase = "dimanche"
			return ev
	return r._no("action_inconnue")

## Calcul pur, sans modifier l'état (l'affichage s'en sert aussi pour l'aperçu).
static func score(r: Rules, s: RunState, hung: Array) -> Dictionary:
	var steps: Array[Dictionary] = []
	var cote := 0
	var bonus := 0.0
	var mult := 1.0
	var rep_loss := 0
	var burned := []
	var counted := []   # PaintingData des toiles qui comptent
	for i in hung:
		var c: Dictionary = s.collection[i]
		var p := r.db.painting(StringName(c.pid))
		if c.fake and not c.known:
			rep_loss += 1
			burned.append(i)
			steps.append({"type": "fake_revealed", "index": i, "pid": c.pid})
			continue
		if c.fake and c.known:
			rep_loss += 1   # maquillé par Brunel : il rapporte, mais ça se sait
			steps.append({"type": "fake_dressed", "index": i, "pid": c.pid})
		var v := int(r.bal.cote_of(p.base_value) * r.ev_amount(s, "cote", 1.0))
		cote += v
		counted.append(p)
		steps.append({"type": "cote", "index": i, "pid": c.pid, "value": v, "cote": cote})
	# Combinaisons.
	var by_artist := {}
	var by_school := {}
	for p: PaintingData in counted:
		var a := String(p.artist.id)
		by_artist[a] = by_artist.get(a, 0) + 1
		var m := String(p.artist.movement)
		by_school[m] = by_school.get(m, 0) + 1
	var pair := r.bal.pair_bonus + r.rel_sum(s, "paires_plus")
	for a in _sorted(by_artist):
		var n: int = by_artist[a]
		if n >= 2:
			bonus += pair * int(n / 2)
			steps.append({"type": "combo", "combo": "paire", "label": "Paire %s" % _artist_name(r, a), "add": pair * int(n / 2)})
		if n >= 3:
			bonus += r.bal.retro_bonus
			steps.append({"type": "combo", "combo": "retro", "label": "Rétrospective %s" % _artist_name(r, a), "add": r.bal.retro_bonus})
	for m in _sorted(by_school):
		if by_school[m] >= 3:
			bonus += r.bal.school_bonus
			steps.append({"type": "combo", "combo": "ecole", "label": "École : %s" % m.capitalize(), "add": r.bal.school_bonus})
	var themed := counted.filter(func(p): return p.tags().has(StringName(s.theme))).size()
	if themed > 0:
		var per := (r.bal.theme_bonus + r.rel_sum(s, "theme_plus")) * r.ev_amount(s, "theme_x2", 1.0)
		bonus += per * themed
		steps.append({"type": "combo", "combo": "theme", "label": "Thème du salon ×%d" % themed, "add": per * themed})
	# Relations.
	for id in s.relations:
		var rel := r.relation(id)
		if rel == null: continue
		match String(rel.kind):
			"engouement_par_peintre":
				var n: int = by_artist.get(String(rel.param), 0)
				if n > 0:
					bonus += rel.amount * n
					steps.append({"type": "combo", "combo": "relation", "relation": id, "label": rel.display_name, "add": rel.amount * n})
			"mur_complet_x2":
				if hung.size() >= s.frames and counted.size() >= s.frames:
					mult *= 1.0 + rel.amount
					steps.append({"type": "combo", "combo": "mur", "relation": id, "label": rel.display_name, "mul": 1.0 + rel.amount})
	var engouement := (1.0 + bonus) * mult
	var receipt := int(round(cote * engouement / 10.0)) * 10
	return {"steps": steps, "cote": cote, "engouement": engouement, "receipt": receipt,
		"rep_loss": rep_loss, "burned": burned}

static func _sorted(d: Dictionary) -> Array:
	var k := d.keys()
	k.sort()
	return k

static func _artist_name(r: Rules, id: String) -> String:
	var a: ArtistData = r.db.artists.get(StringName(id))
	return a.display_name.substr(a.display_name.find(" ") + 1) if a else id

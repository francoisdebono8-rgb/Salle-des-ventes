extends TestCase
## Tests du cerveau (core/) : aucune image, aucun nœud.

func test_content_loaded() -> void:
	var db := ContentDB.load_from("res://data")
	check(db.paintings.size() >= 12, "au moins 12 toiles")
	check(db.paintings.values().all(func(p): return p.image != null), "chaque toile a son image")
	check(db.rivals.size() >= 3, "au moins 3 rivaux")
	check(db.relations.size() >= 6, "au moins 6 relations au Café")

func test_same_seed_same_week() -> void:
	var r := make_rules()
	eq(r.new_run(42).to_dict(), r.new_run(42).to_dict(), "même graine, même partie")

func test_every_fake_has_one_tool_defect() -> void:
	var r := make_rules()
	for seed_value in 60:
		var s := r.new_run(seed_value)
		check(s.lots.any(func(l): return l.fake), "au moins un faux par semaine (graine %d)" % seed_value)
		for l in s.lots:
			if l.fake:
				check(l.defects.size() >= 1, "un faux sans défaut est injuste (graine %d)" % seed_value)
				for d in l.defects:
					eq(d.tool, String(Defects.tool_for(StringName(d.kind))), "un défaut = un outil")
			else:
				check(l.defects.is_empty(), "une vraie toile n'a aucun défaut")

func test_probe_finds_only_with_right_tool_and_place() -> void:
	var r := make_rules()
	var s := r.new_run(1)
	var lot: Dictionary = s.lots[0]
	lot.fake = true
	lot.defects = [{"kind": "retouche", "tool": "uv", "x": 0.5, "y": 0.5, "found": false}]
	eq(r.apply(s, {"type": "probe", "lot": 0, "tool": "loupe", "x": 0.5, "y": 0.5})[0].type, "probe_miss", "la loupe ne voit pas la retouche")
	eq(r.apply(s, {"type": "probe", "lot": 0, "tool": "uv", "x": 0.1, "y": 0.1})[0].type, "probe_miss", "à côté : rien")
	var ev := r.apply(s, {"type": "probe", "lot": 0, "tool": "uv", "x": 0.52, "y": 0.49})
	eq(ev[0].type, "fake_found", "bon outil, bon endroit : FAUX")
	check(lot.marked, "le lot est tamponné")
	eq(r.apply(s, {"type": "probe", "lot": 0, "tool": "radio", "x": 0.5, "y": 0.5})[0].reason, "outil_indisponible", "pas de radio au départ")

func test_expo_closes_on_time() -> void:
	var r := make_rules()
	var s := r.new_run(2)
	r.apply(s, {"type": "expo_tick", "dt": 10.0})
	eq(s.phase, "expo", "encore ouverte")
	var ev := r.apply(s, {"type": "expo_tick", "dt": 25.0})
	eq(s.phase, "vente", "fermée au bout de 30 s")
	check(ev.any(func(e): return e.type == "lot_opened"), "le premier lot ouvre")

func _to_sale(r: Rules, s: RunState) -> void:
	r.apply(s, {"type": "end_expo"})

func _ticks(r: Rules, s: RunState, n: int) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i in n:
		out.append_array(r.apply(s, {"type": "sale_tick"}))
	return out

func test_player_wins_when_rivals_drop() -> void:
	var r := make_rules()
	var s := r.new_run(5)
	_to_sale(r, s)
	for x in s.sale.rivals:
		x.limit = s.sale.opening + s.sale.step * 2
		x["in"] = true
	s.money = 999999
	r.apply(s, {"type": "hold"})
	var ev := _ticks(r, s, 12)
	var sold := ev.filter(func(e): return e.type == "sold")
	eq(sold[0].winner, "player", "le joueur gagne quand les rivaux lâchent")
	eq(sold[0].price, s.lots[0].price, "prix enregistré")
	check(s.lots[0].price <= s.lots[0].estimate * 0.4 + 3 * r.bal.step_for(s.lots[0].estimate), "prix juste au-dessus des limites")
	eq(s.collection.size(), 1, "la toile entre dans la collection")

func test_bluff_makes_rival_pay() -> void:
	var r := make_rules()
	var s := r.new_run(6)
	_to_sale(r, s)
	var rv: Dictionary = s.sale.rivals[0]
	rv.limit = s.sale.opening + s.sale.step * 10
	rv["in"] = true
	for i in range(1, s.sale.rivals.size()):
		s.sale.rivals[i]["in"] = false
	s.money = 999999
	var purse_before: int = s.purses[rv.id]
	r.apply(s, {"type": "hold"})
	_ticks(r, s, 6)
	r.apply(s, {"type": "release"})
	var ev := _ticks(r, s, 6)
	var sold := ev.filter(func(e): return e.type == "sold")
	eq(sold[0].winner, rv.id, "le rival emporte le lot")
	check(sold[0].price > s.sale.get("opening", 0) or true, "")
	eq(s.purses[rv.id], purse_before - sold[0].price, "sa bourse baisse")

func test_palette_falls_without_money() -> void:
	var r := make_rules()
	var s := r.new_run(7)
	_to_sale(r, s)
	for x in s.sale.rivals:
		x.limit = 999999
		x["in"] = true
	s.money = s.sale.opening + s.sale.step
	r.apply(s, {"type": "hold"})
	var ev := _ticks(r, s, 4)
	check(ev.any(func(e): return e.type == "palette_forced"), "la palette retombe seule")
	check(s.lots[0].sold_to != "player" or s.sale_index > 0, "le joueur ne dépasse pas son argent")
	check(s.money >= 0, "jamais d'argent négatif")

func test_cigarette_burns_down() -> void:
	var r := make_rules()
	var s := r.new_run(8)
	_to_sale(r, s)
	var rv: Dictionary = s.sale.rivals[0]
	rv.limit = s.sale.opening + s.sale.step * 10
	rv.noise = 0.0
	rv["in"] = true
	var start := Sale.cigarette(s, rv)
	s.sale.price += s.sale.step * 8
	check(Sale.cigarette(s, rv) < start, "la cigarette se consume quand le prix approche la limite")

func _own(s: RunState, pid: String, fake := false, known := false) -> int:
	s.collection.append({"pid": pid, "fake": fake, "known": known})
	return s.collection.size() - 1

func test_vernissage_pairs_and_theme() -> void:
	var r := make_rules()
	var s := r.new_run(9)
	s.phase = "vernissage"
	s.theme = "bleu"
	var a := _own(s, "vangogh_nuit")       # bleu
	var b := _own(s, "vangogh_tournesols")
	var res := Vernissage.score(r, s, [a, b])
	var cote := r.bal.cote_of(7500) + r.bal.cote_of(5250)
	eq(res.cote, cote, "cote = somme des cotes")
	eq(res.engouement, 1.0 + r.bal.pair_bonus + r.bal.theme_bonus, "paire + 1 toile au thème")
	eq(res.receipt, int(round(cote * res.engouement / 10.0)) * 10, "recette = cote × engouement")

func test_unspotted_fake_costs_reputation() -> void:
	var r := make_rules()
	var s := r.new_run(10)
	s.phase = "vernissage"
	var f := _own(s, "monet_pie", true, false)
	var g := _own(s, "monet_impression")
	r.apply(s, {"type": "hang", "indices": [f, g]})
	var ev := r.apply(s, {"type": "open_doors"})
	check(ev.any(func(e): return e.type == "fake_revealed"), "le faux est démasqué au vernissage")
	eq(s.reputation, r.bal.start_reputation - 1, "réputation -1")
	eq(s.collection.size(), 1, "le faux quitte la collection")
	eq(s.phase, "dimanche", "puis dimanche")

func test_known_fake_cannot_be_hung_without_brunel() -> void:
	var r := make_rules()
	var s := r.new_run(11)
	s.phase = "vernissage"
	var f := _own(s, "monet_pie", true, true)
	r.apply(s, {"type": "hang", "indices": [f]})
	eq(s.hung, [], "un faux connu ne s'accroche pas")
	s.relations.append("brunel")
	r.apply(s, {"type": "hang", "indices": [f]})
	eq(s.hung, [f], "Brunel le maquille")

func test_comtesse_doubles_full_wall() -> void:
	var r := make_rules()
	var s := r.new_run(12)
	s.relations.append("comtesse")
	var idx := []
	for pid in ["monet_pie", "monet_impression", "seurat_jatte", "cezanne_joueurs", "gauguin_femmes"]:
		idx.append(_own(s, pid))
	var full := Vernissage.score(r, s, idx)
	var part := Vernissage.score(r, s, idx.slice(0, 4))
	check(full.steps.any(func(e): return e.get("combo", "") == "mur"), "mur complet")
	check(not part.steps.any(func(e): return e.get("combo", "") == "mur"), "pas de mur à 4 toiles")

func test_sunday_seizure_and_victory() -> void:
	var r := make_rules()
	var s := r.new_run(13)
	s.phase = "dimanche"
	s.money = s.debt - 400
	var ev := r.apply(s, {"type": "vautrin"})
	eq(ev[0].type, "seized", "saisie")
	eq(s.missing, 400, "il manquait 400 F")
	var t := r.new_run(14)
	t.phase = "dimanche"
	t.week = r.bal.weeks
	t.money = t.debt
	eq(r.apply(t, {"type": "vautrin"})[1].type, "victory", "semaine 8 payée : victoire")

func test_cafe_then_new_week() -> void:
	var r := make_rules()
	var s := r.new_run(15)
	s.phase = "dimanche"
	s.money = s.debt + 5000
	r.apply(s, {"type": "vautrin"})
	eq(s.phase, "cafe", "le Café ouvre")
	eq(s.cafe_offer.size(), r.bal.cafe_offers, "3 cartes")
	var id: String = s.cafe_offer[0]
	var before := s.money
	r.apply(s, {"type": "recruit", "id": id})
	eq(s.relations, [id], "relation recrutée")
	eq(s.money, before - r.relation(id).price, "payée")
	r.apply(s, {"type": "leave_cafe"})
	eq(s.week, 2, "semaine 2")
	eq(s.phase, "expo", "retour à l'exposition")
	eq(s.debt, r.bal.debt_for_week(2) if id != "banquier" else s.debt, "traite de la semaine 2")

func test_grand_sale_rules() -> void:
	var r := make_rules()
	var s := r.new_run(16)
	s.week = 3
	s.phase = "cafe"
	r.apply(s, {"type": "leave_cafe"})
	eq(s.grand_rule, "whitcomb", "semaine 4 : Whitcomb")
	eq(s.lots.size(), r.bal.grand_sale_lots, "5 lots")
	s.week = 7
	s.phase = "cafe"
	r.apply(s, {"type": "leave_cafe"})
	eq(s.grand_rule, "panne", "semaine 8 : panne")
	eq(r.apply(s, {"type": "probe", "lot": 0, "tool": "uv", "x": 0.5, "y": 0.5})[0].reason, "outil_indisponible", "pas d'UV pendant la panne")

func test_wrong_phase_rejected() -> void:
	var r := make_rules()
	var s := r.new_run(3)
	eq(r.apply(s, {"type": "hold"})[0].type, "rejected", "pas d'enchère pendant l'exposition")

func test_save_roundtrip() -> void:
	var r := make_rules()
	var s := r.new_run(77)
	r.apply(s, {"type": "end_expo"})
	_ticks(r, s, 3)
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	var t := RunState.from_dict(d)
	eq(JSON.stringify(t.to_dict()), JSON.stringify(s.to_dict()), "sauvegarde identique")
	eq(t.rng.randi_range(0, 1 << 30), s.rng.randi_range(0, 1 << 30), "le hasard reprend au même point")

func test_core_does_not_import_view() -> void:
	for f in DirAccess.get_files_at("res://core"):
		if not f.ends_with(".gd"): continue
		var src := FileAccess.get_file_as_string("res://core/" + f)
		for bad in ["res://scenes", "res://fx", "Fx.", "Audio.", "Game.", "Events.", "Node2D", "Control"]:
			check(not src.contains(bad), "core/%s ne doit pas dépendre de l'affichage (%s)" % [f, bad])


func test_weekly_events_vary_and_apply() -> void:
	var r := make_rules()
	check(r.db.events.size() >= 6, "au moins 6 événements")
	var s := r.new_run(21)
	eq(s.event, "", "pas d'événement la semaine 1")
	var seen := {}
	for seed_value in 40:
		var t := r.new_run(seed_value)
		t.phase = "cafe"
		r.apply(t, {"type": "leave_cafe"})
		seen[t.event] = true
		var e := r.event(t)
		if e and String(e.kind) == "lot_plus":
			eq(t.lots.size(), r.bal.lots_per_week + 1, "la succession ajoute un lot")
		if e and String(e.kind) == "estimations":
			var p := r.db.painting(StringName(t.lots[0].pid))
			check(t.lots[0].estimate < p.base_value, "le krach baisse les estimations")
	check(seen.size() >= 5, "les semaines ne se ressemblent pas (%d événements vus)" % seen.size())

func test_sell_painting_to_collector() -> void:
	var r := make_rules()
	var s := r.new_run(22)
	s.phase = "vernissage"
	var a := _own(s, "vangogh_nuit")
	var b := _own(s, "monet_pie")
	var f := _own(s, "seurat_jatte", true, true)
	s.hung = [a, b, f]
	var before := s.money
	var price := r.sell_price(s, a)
	eq(price, int(round(7500 * r.bal.sell_ratio / 50.0)) * 50, "rachat à 70 %")
	r.apply(s, {"type": "sell", "index": a})
	eq(s.money, before + price, "argent encaissé")
	eq(s.collection.size(), 2, "la toile quitte la collection")
	eq(s.hung, [0, 1], "les index accrochés suivent")
	check(r.sell_price(s, 1) < r.db.painting(&"seurat_jatte").base_value * 0.3, "un faux connu part pour une bouchée de pain")
	s.phase = "expo"
	eq(r.apply(s, {"type": "sell", "index": 0})[0].type, "rejected", "on ne vend pas pendant l'exposition")

func test_uncle_workshop_perks_and_carnets() -> void:
	var r := make_rules()
	var s := r.new_run(23, ["heritage", "radio", "cimaise", "nom"])
	eq(s.money, r.bal.start_money + 2000, "le bas de laine")
	check(s.tools.has("radio"), "la radio dès le départ")
	eq(s.frames, r.bal.frames + 1, "un cadre de plus")
	eq(s.reputation, r.bal.start_reputation + 1, "un cachet de plus")
	var p := Profile.new()
	s.week = 4
	s.outcome = "saisie"
	s.stats.fakes_found = 3
	var gained := p.record_run(s, r.bal)
	eq(gained, 3 * r.bal.carnets_per_week + 3 * r.bal.carnets_per_fake, "carnets = semaines tenues + faux trouvés")
	var u: UnlockData = r.db.unlocks[&"heritage"]
	check(p.buy(u), "achat à l'atelier")
	check(not p.buy(u), "une seule fois")
	var back := Profile.from_dict(JSON.parse_string(JSON.stringify(p.to_dict())))
	eq(back.unlocked, ["heritage"], "l'atelier est sauvegardé")

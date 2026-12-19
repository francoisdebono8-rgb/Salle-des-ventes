extends TestCase

func test_content_loaded() -> void:
	var db := ContentDB.load_from("res://data")
	check(db.paintings.size() >= 12, "au moins 12 toiles")
	check(db.paintings.values().all(func(p): return p.image != null), "chaque toile a son image")
	check(db.rivals.size() >= 2, "au moins 2 rivaux")
	check(db.forgers.size() >= 1, "au moins un faussaire")

func test_same_seed_same_week() -> void:
	var r := make_rules()
	var a := r.new_run(42)
	var b := r.new_run(42)
	eq(a.lots.map(func(l): return [l.painting.id, l.is_fake, l.estimate]),
		b.lots.map(func(l): return [l.painting.id, l.is_fake, l.estimate]), "même graine, mêmes lots")

func test_every_fake_has_a_visible_defect() -> void:
	var r := make_rules()
	for seed_value in 50:
		var s := r.new_run(seed_value)
		for l in s.lots:
			if l.is_fake:
				check(l.defects.size() >= 1, "un faux sans défaut est injuste (graine %d)" % seed_value)

func test_tool_reveals_only_its_defects() -> void:
	var r := make_rules()
	var s := r.new_run(1)
	var lot := s.lots[0]
	lot.is_fake = true
	lot.defects.assign([&"signature", &"retouche"])
	r.apply(s, {"type": "toggle_lot", "uid": lot.uid})
	r.apply(s, {"type": "next_day"})
	var ev := r.apply(s, {"type": "inspect", "uid": lot.uid, "tool": "loupe"})
	eq(lot.found_defects, [&"signature"] as Array[StringName], "la loupe ne voit que la signature")
	check(ev.any(func(e): return e.type == "clue_found"), "événement clue_found")
	var again := r.apply(s, {"type": "inspect", "uid": lot.uid, "tool": "loupe"})
	eq(again[0].type, "rejected", "un outil ne s'utilise qu'une fois par lot")
	var uv := r.apply(s, {"type": "inspect", "uid": lot.uid, "tool": "uv"})
	eq(r.apply(s, {"type": "inspect", "uid": lot.uid, "tool": "radio"})[0].reason, "outil_manquant", "la radio n'est pas possédée au départ")

func test_selection_limit() -> void:
	var r := make_rules()
	var s := r.new_run(3)
	for l in s.lots:
		r.apply(s, {"type": "toggle_lot", "uid": l.uid})
	eq(s.selected_lots().size(), r.bal.max_selected_lots, "pas plus de lots que la limite")

func test_wrong_day_rejected() -> void:
	var r := make_rules()
	var s := r.new_run(3)
	eq(r.apply(s, {"type": "bid"})[0].type, "rejected", "pas d'enchère le lundi")

func test_auction_player_wins_when_rivals_capped() -> void:
	var r := make_rules()
	var s := r.new_run(5)
	var lot := s.lots[0]
	r.apply(s, {"type": "toggle_lot", "uid": lot.uid})
	r.apply(s, {"type": "next_day"})
	r.apply(s, {"type": "next_day"})
	eq(s.day, RunState.Day.AUCTION, "on est mercredi")
	for k in s.auction_rival_max: s.auction_rival_max[k] = 0
	s.money = 100000
	r.apply(s, {"type": "bid"})
	eq(s.auction_leader, &"player", "le joueur mène")
	var money_before := s.money
	r.apply(s, {"type": "hammer"})
	eq(lot.sold_to, &"player", "adjugé au joueur")
	eq(s.money, money_before - lot.price_paid, "l'argent est débité")
	eq(s.day, RunState.Day.APPRAISAL, "plus de lot : jeudi")

func test_rival_outbids_within_cap() -> void:
	var r := make_rules()
	var s := r.new_run(6)
	r.apply(s, {"type": "toggle_lot", "uid": s.lots[0].uid})
	r.apply(s, {"type": "next_day"})
	r.apply(s, {"type": "next_day"})
	var rid: StringName = s.auction_rivals[0]
	for k in s.auction_rival_max: s.auction_rival_max[k] = 0
	s.auction_rival_max[rid] = 999999
	s.money = 100000
	var ev := r.apply(s, {"type": "bid"})
	eq(s.auction_leader, rid, "le rival relance")
	eq(ev.size(), 2, "une enchère du joueur, une du rival")

func test_cannot_bid_beyond_money() -> void:
	var r := make_rules()
	var s := r.new_run(7)
	r.apply(s, {"type": "toggle_lot", "uid": s.lots[0].uid})
	r.apply(s, {"type": "next_day"})
	r.apply(s, {"type": "next_day"})
	s.money = 0
	eq(r.apply(s, {"type": "bid"})[0].reason, "pas_assez_d_argent", "refus sans argent")

func test_gallery_order_matters() -> void:
	var r := make_rules()
	var s := r.new_run(8)
	var db := r.db
	var a := _owned(s, db.paintings.values()[0])
	var b := _owned(s, db.paintings.values()[1])
	var e := GalleryEffect.new()
	e.op = GalleryEffect.Op.ADD_VALUE
	e.amount = 1000
	e.when = GalleryEffect.When.IS_LEFTMOST
	var p := a.painting.duplicate()
	p.effects.assign([e])
	a.painting = p
	var q := b.painting.duplicate()
	q.effects.clear()
	b.painting = q
	s.gallery = [a.uid, b.uid, -1, -1]
	s.demand_tag = &""
	var left: int = GalleryScoring.score(s, r.bal).total
	s.gallery = [b.uid, a.uid, -1, -1]
	var right: int = GalleryScoring.score(s, r.bal).total
	eq(left - right, 1000, "l'effet « à gauche » ne joue qu'à gauche")

func test_fake_triggers_no_effect() -> void:
	var r := make_rules()
	var s := r.new_run(9)
	var a := _owned(s, r.db.paintings.values()[3])
	a.is_fake = true
	a.true_value = 100
	s.gallery = [a.uid, -1, -1, -1]
	s.demand_tag = &""
	var res := GalleryScoring.score(s, r.bal)
	check(not res.events.any(func(e): return e.type == "effect"), "un faux n'active rien")
	eq(res.total, 100, "un faux ne vaut que sa valeur réelle")

func test_bankrupt_when_cannot_pay() -> void:
	var r := make_rules()
	var s := r.new_run(10)
	s.day = RunState.Day.SUNDAY
	s.money = 0
	var ev := r.apply(s, {"type": "pay"})
	eq(ev[0].type, "bankrupt", "faillite")
	eq(s.day, RunState.Day.BANKRUPT, "état faillite")

func test_pay_then_interest_and_new_week() -> void:
	var r := make_rules()
	var s := r.new_run(11)
	s.day = RunState.Day.SUNDAY
	var due := Economy.due(s, r.bal)
	s.money = due + 12000
	r.apply(s, {"type": "pay"})
	eq(s.week, 2, "semaine suivante")
	eq(s.money, 12000 + 2000, "intérêt : +1 000 F par tranche de 5 000 F")
	eq(s.day, RunState.Day.CATALOGUE, "retour au lundi")

func test_interest_capped() -> void:
	eq(Balance.new().interest_for(1000000), 5000, "plafond de 5 000 F")

func test_save_roundtrip() -> void:
	var r := make_rules()
	var s := r.new_run(12)
	r.apply(s, {"type": "toggle_lot", "uid": s.lots[1].uid})
	r.apply(s, {"type": "next_day"})
	var d := s.to_dict()
	var json := JSON.stringify(d)
	var back := RunState.from_dict(JSON.parse_string(json), r.db)
	eq(JSON.stringify(back.to_dict()), json, "sauvegarde puis chargement identiques")
	# Le hasard reprend au même endroit.
	eq(back.rng.randf(), s.rng.randf(), "le hasard reprend au même point")

func test_core_does_not_import_view() -> void:
	for f in DirAccess.get_files_at("res://core"):
		if not f.ends_with(".gd"): continue
		var src := FileAccess.get_file_as_string("res://core/" + f)
		for bad in ["res://scenes", "res://fx", "Fx.", "Audio.", "Game.", "Events.", "Node2D", "Control"]:
			check(not src.contains(bad), "core/%s ne doit pas dépendre de l'affichage (%s)" % [f, bad])

func _owned(s: RunState, p: PaintingData) -> Lot:
	var l := Lot.new()
	l.uid = s.next_uid
	s.next_uid += 1
	l.painting = p
	l.true_value = p.base_value
	l.appraised = true
	s.collection.append(l)
	return l

## Va jusqu'au samedi : vernissage vide, puis les Puces.
func _to_saturday(r: Rules, s: RunState) -> void:
	r.apply(s, {"type": "next_day"})   # lundi -> mardi
	r.apply(s, {"type": "next_day"})   # mardi -> (pas de lot) jeudi
	r.apply(s, {"type": "next_day"})   # jeudi -> vendredi
	r.apply(s, {"type": "vernissage"})

func test_saturday_between_gallery_and_sunday() -> void:
	var r := make_rules()
	var s := r.new_run(11)
	_to_saturday(r, s)
	eq(s.day, RunState.Day.SATURDAY, "après le vernissage, on va aux Puces")
	var ev := r.apply(s, {"type": "next_day"})
	eq(s.day, RunState.Day.SUNDAY, "après les Puces, Vautrin")
	check(ev.any(func(e): return e.type == "debt_due"), "la traite est annoncée en arrivant au dimanche")

func test_shop_radio_cadre_assistant() -> void:
	var r := make_rules()
	var s := r.new_run(12)
	s.money = 20000
	_to_saturday(r, s)
	eq(r.apply(s, {"type": "buy", "item": "radio"})[0].type, "bought", "la radio s'achète")
	check(s.tools.has(&"radio"), "la radio rejoint les outils")
	eq(r.apply(s, {"type": "buy", "item": "radio"})[0].reason, "deja_achete", "une seule radio")
	var frames := s.frames
	r.apply(s, {"type": "buy", "item": "cadre"})
	eq(s.frames, frames + 1, "un cadre de plus")
	eq(s.gallery.size(), s.frames, "la galerie a autant d'emplacements que de cadres")
	r.apply(s, {"type": "buy", "item": "assistant"})
	r.apply(s, {"type": "next_day"})
	r.apply(s, {"type": "pay"})
	eq(s.inspection_left, r.bal.inspection_actions + 2, "l'étudiant donne 2 actions de plus le mardi")
	eq(s.money, 20000 - 3000 - 1500 - 2000 - r.bal.payment_for_week(1) + r.bal.interest_for(20000 - 3000 - 1500 - 2000 - r.bal.payment_for_week(1)), "les prix sont bien débités")

func test_shop_refuses_without_money() -> void:
	var r := make_rules()
	var s := r.new_run(13)
	_to_saturday(r, s)
	s.money = 100
	eq(r.apply(s, {"type": "buy", "item": "radio"})[0].reason, "pas_assez_d_argent", "pas d'achat à crédit")

func test_save_roundtrip_keeps_shop_state() -> void:
	var r := make_rules()
	var s := r.new_run(14)
	s.inspection_bonus = 2
	s.shop_bought.append(&"cadre")
	var back := RunState.from_dict(JSON.parse_string(JSON.stringify(s.to_dict())), r.db)
	eq(back.inspection_bonus, 2, "bonus d'inspection sauvegardé")
	eq(back.shop_bought, [&"cadre"] as Array[StringName], "achats du samedi sauvegardés")

func test_advised_ceiling() -> void:
	var r := make_rules()
	var s := r.new_run(15)
	var lot := s.lots[0]
	var blind := Auction.advised_ceiling(lot, r.bal)
	lot.inspected_tools.append(&"loupe")
	check(Auction.advised_ceiling(lot, r.bal) > blind, "inspecter rend plus confiant")
	lot.found_defects.append(&"signature")
	eq(Auction.advised_ceiling(lot, r.bal), 0, "un défaut trouvé : ne pas monter")

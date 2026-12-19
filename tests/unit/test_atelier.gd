extends TestCase
## Tests de la boucle « L'atelier » (core/atelier.gd).

func mk() -> Atelier:
	return Atelier.new(ContentDB.load_from("res://data"), AtelierBalance.new())

func all_cells(r: Atelier) -> Array:
	var c := []
	for i in r.bal.grid_w * r.bal.grid_h: c.append(i)
	return c

## Frotte toute la toile jusqu'à la révélation.
func clean(r: Atelier, s: AtelierState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in 30:
		var ev := r.apply(s, {"type": "scrub", "cells": all_cells(r)})
		out.append_array(ev)
		if s.easel.revealed: break
	return out

func test_same_seed_same_start() -> void:
	var r := mk()
	eq(r.new_run(7).to_dict(), r.new_run(7).to_dict(), "même graine, même atelier")

func test_buy_scrub_reveal_dealer() -> void:
	var r := mk()
	var s := r.new_run(3)
	s.money = 1000
	var price: int = s.etal[0].price
	var ev := r.apply(s, {"type": "buy_lot", "i": 0})
	eq(ev[0].type, "lot_bought", "on achète le lot")
	eq(s.money, 1000 - price, "le lot est payé")
	eq(s.etal.size(), 3, "l'étal se remplit")
	eq(r.apply(s, {"type": "buy_lot", "i": 0})[0].reason, "chevalet_occupe", "une toile à la fois")
	eq(r.apply(s, {"type": "place", "to": "dealer"})[0].reason, "pas_revele", "on ne vend pas une toile encore sale")
	var got := clean(r, s)
	check(got.any(func(e): return e.type == "revealed"), "la toile se révèle")
	var m := s.money
	var d: int = r.dealer_price(s.easel)
	eq(r.apply(s, {"type": "place", "to": "dealer"})[0].type, "sold_to_dealer", "le brocanteur achète")
	eq(s.money, m + d, "le brocanteur paie 55 %")
	check(s.easel.is_empty(), "le chevalet est libre")

func test_dirtier_takes_longer() -> void:
	var r := mk()
	var s := r.new_run(1)
	s.easel = {"dirt": 1}
	var p1 := r.passes_needed(s)
	s.easel = {"dirt": 3}
	check(r.passes_needed(s) > p1, "plus de crasse, plus de passages")

func test_crate_sale_and_hammer() -> void:
	var r := mk()
	var s := r.new_run(5)
	s.crate = [{"tier": 1, "pid": "", "minor": "Boudin", "val": 600, "frame": "bois", "art_seed": 1, "landscape": true, "dmg": 0}]
	eq(r.apply(s, {"type": "open_sale"})[1].type, "lot_up", "le premier lot monte sur le chevalet")
	check(s.crate.is_empty(), "la caisse part à la vente")
	var p0: int = s.sale.price
	r.apply(s, {"type": "sale_tick"})
	check(s.sale.price > p0, "le prix monte seul")
	var m := s.money
	var ev := r.apply(s, {"type": "hammer"})
	eq(ev[0].type, "hammered", "adjugé")
	eq(s.money, m + ev[0].price, "l'argent rentre")
	eq(r.apply(s, {"type": "next_lot"})[0].type, "buy_up", "après tes lots, la salle vend des toiles à acheter")

## Pousse la vente jusqu'au bout sans enchérir.
func finish_buys(r: Atelier, s: AtelierState) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for k in 40:
		if s.sale.is_empty(): break
		var ev := r.apply(s, {"type": "buy_tick"}) if s.sale.state == "buy" else r.apply(s, {"type": "next_lot"})
		out.append_array(ev)
	return out

func test_pote_takes_it_if_you_wait() -> void:
	var r := mk()
	var s := r.new_run(11)
	var ev := r.apply(s, {"type": "open_sale"})
	eq(ev[1].type, "buy_up", "caisse vide : on vient seulement acheter")
	var n := 0
	for k in 3:
		ev = r.apply(s, {"type": "buy_tick"})
		n += 1
	eq(ev[0].type, "going", "une fois, deux fois, trois fois")
	eq(ev[0].n, 3, "trois fois")
	eq(ev[1].type, "buy_lost", "ton pote l'emporte")
	var rest := finish_buys(r, s)
	eq(rest[rest.size() - 1].type, "sale_over", "fin de la vente")
	check(s.sale.is_empty(), "plus de vente")

func test_bid_and_win() -> void:
	var r := mk()
	var s := r.new_run(12)
	s.money = 100000
	r.apply(s, {"type": "open_sale"})
	s.sale.pote_limit = 0      # ton pote ne relance pas
	var p0: int = s.sale.price
	var ev := r.apply(s, {"type": "bid"})
	eq(ev[0].type, "bid", "tu lèves ta palette")
	eq(s.sale.price, p0 + s.sale.step, "le prix monte d'un pas")
	eq(r.apply(s, {"type": "bid"})[0].reason, "deja_en_tete", "on ne surenchérit pas sur soi-même")
	var m := s.money
	for k in 3: ev = r.apply(s, {"type": "buy_tick"})
	eq(ev[1].type, "buy_won", "adjugé à toi")
	eq(s.money, m - ev[1].price, "tu paies")
	check(s.etal[0].get("won", false), "la toile arrive sur l'étal du grenier")
	eq(int(s.etal[0].price), 0, "déjà payée")
	eq(s.etal.size(), r.bal.etal_size, "l'étal garde sa taille")

func test_pote_replies_and_resets_count() -> void:
	var r := mk()
	var s := r.new_run(13)
	s.money = 100000
	r.apply(s, {"type": "open_sale"})
	s.sale.pote_limit = 1000000
	r.bal.pote_reply = 1.0
	r.apply(s, {"type": "buy_tick"})
	eq(s.sale.count, 1, "une fois…")
	r.apply(s, {"type": "bid"})
	eq(s.sale.count, 0, "ta relance remet le compte à zéro")
	var ev := r.apply(s, {"type": "buy_tick"})
	eq(ev[0].who, "pote", "ton pote relance")

func test_cannot_bid_without_money() -> void:
	var r := mk()
	var s := r.new_run(14)
	s.money = 0
	r.apply(s, {"type": "open_sale"})
	eq(r.apply(s, {"type": "bid"})[0].reason, "pas_assez_d_argent", "pas d'argent, pas d'enchère")

func test_nobody_left_is_bought_in() -> void:
	var r := mk()
	var s := r.new_run(9)
	s.crate = [{"tier": 0, "pid": "", "minor": "", "val": 100, "frame": "nu", "art_seed": 1, "landscape": true, "dmg": 0}]
	r.apply(s, {"type": "open_sale"})
	var seen := false
	for k in 200:
		var ev := r.apply(s, {"type": "sale_tick"})
		if ev.any(func(e): return e.type == "bought_in"):
			seen = true
			break
	check(seen, "si tout le monde lâche, le lot est ravalé")
	eq(s.crate.size(), 1, "il revient dans la caisse")
	eq(s.crate[0].val, 70, "à 70 % de sa valeur")

func test_trembles_before_dropping() -> void:
	var r := mk()
	var s := r.new_run(11)
	s.crate = [{"tier": 1, "pid": "", "minor": "Lépine", "val": 500, "frame": "bois", "art_seed": 1, "landscape": true, "dmg": 0}]
	r.apply(s, {"type": "open_sale"})
	var trembled := {}
	for k in 200:
		for e in r.apply(s, {"type": "sale_tick"}):
			if e.type == "bidder_trembles": trembled[e.id] = true
			if e.type == "bidder_out": check(trembled.has(e.id), "%s tremble avant de lâcher" % e.id)
		if s.sale.state != "run": break

func test_wall_and_sets() -> void:
	var r := mk()
	var s := r.new_run(2)
	for pid in r.set_members("seurat"):
		s.easel = {"tier": 2, "pid": pid, "revealed": true, "val": 5000, "dmg": 0, "minor": "", "frame": "dore", "art_seed": 1, "landscape": true}
		var ev := r.apply(s, {"type": "place", "to": "wall"})
		eq(ev[0].type, "hung", "le chef-d'œuvre est accroché")
	check(r.set_complete(s, "seurat"), "série Seurat complète")
	check(is_equal_approx(r.prestige(s), 2 * r.bal.wall_bonus + r.bal.set_bonus), "prestige = toiles + série")
	s.easel = {"tier": 1, "pid": "", "revealed": true, "val": 300, "dmg": 0, "minor": "Boudin", "frame": "bois", "art_seed": 1, "landscape": true}
	eq(r.apply(s, {"type": "place", "to": "wall"})[0].reason, "pas_accrochable", "le mur est réservé aux chefs-d'œuvre")

func test_vautrin_pays_seizes_closes() -> void:
	var r := mk()
	var s := r.new_run(4)
	s.money = 1000
	var ev := r.apply(s, {"type": "tick", "dt": 999.0})
	check(ev.any(func(e): return e.type == "vautrin_paid"), "Vautrin est payé")
	eq(s.money, 700, "300 F en moins")
	eq(s.debt_index, 1, "échéance suivante")
	s.money = 0
	s.wall = ["seurat_cirque"]
	ev = r.apply(s, {"type": "tick", "dt": 999.0})
	check(ev.any(func(e): return e.type == "vautrin_seizes"), "il décroche une toile")
	check(s.wall.is_empty(), "le mur a perdu sa toile")
	ev = r.apply(s, {"type": "tick", "dt": 999.0})
	check(ev.any(func(e): return e.type == "vautrin_closes"), "mur vide et pas d'argent : l'atelier ferme")
	eq(s.outcome, "ferme", "partie perdue")

func test_tools_and_places() -> void:
	var r := mk()
	var s := r.new_run(6)
	eq(r.apply(s, {"type": "choose_place", "i": 1})[0].reason, "pas_assez_d_argent", "Drouot coûte 1 500 F")
	s.money = 2000
	r.apply(s, {"type": "choose_place", "i": 1})
	eq(s.place, 1, "on chine à Drouot")
	eq(s.money, 500, "entrée payée")
	check(s.etal.all(func(l): return l.price >= 100), "les lots de Drouot sont plus chers")
	s.money = 200
	r.apply(s, {"type": "buy_tool", "id": "eponge"})
	check(s.has_tool("eponge"), "l'éponge est à nous")
	check(r.brush_radius(s) > r.bal.brush_radius[0], "elle frotte plus large")

func test_save_roundtrip() -> void:
	var r := mk()
	var s := r.new_run(8)
	r.apply(s, {"type": "buy_lot", "i": 0})
	var d: Dictionary = JSON.parse_string(JSON.stringify(s.to_dict()))
	eq(AtelierState.from_dict(d).to_dict(), s.to_dict(), "sauvegarde et rechargement identiques")

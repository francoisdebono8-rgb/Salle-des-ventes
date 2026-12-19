extends SceneTree
## Simulation d'équilibrage : N parties par profil de joueur robot, sans affichage.
## godot --headless --path . -s tests/sim/simulate.gd -- 1000
## Cibles (cahier des charges, section 3) : ~60 % des parties passent la semaine 2,
## ~15 % gagnent ; aucune relation présente dans plus de 80 % des victoires.

const PROFILES := {
	# find : chance de trouver un défaut visible avec un outil possédé.
	# ratio : jusqu'où tenir la palette (part de l'estimation). bluff : faire monter les faux.
	"naif": {"find": 0.0, "ratio": 0.95, "bluff": false, "reserve": 0.0, "cafe": false},
	"moyen": {"find": 0.6, "ratio": 0.8, "bluff": false, "reserve": 0.3, "cafe": true},
	"expert": {"find": 0.9, "ratio": 0.9, "bluff": true, "reserve": 0.2, "cafe": true},
}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000
	var bal: Balance = load("res://data/balance.tres") if ResourceLoader.exists("res://data/balance.tres") else Balance.new()
	var rules := Rules.new(ContentDB.load_from("res://data"), bal)
	print("Simulation : %d parties par profil, %d semaines" % [n, bal.weeks])
	var rel_in_wins := {}
	var wins_total := 0
	for name in PROFILES:
		var weeks := {}
		var wins := 0
		var past2 := 0
		var causes := {}
		var receipts := 0
		for i in n:
			var s := play(rules, i, PROFILES[name])
			var w: int = s.week - (0 if s.outcome == "gagne" else 1)
			weeks[w] = weeks.get(w, 0) + 1
			if s.week > 2 or s.outcome == "gagne": past2 += 1
			causes[s.outcome] = causes.get(s.outcome, 0) + 1
			receipts += s.stats.best_receipt
			if s.outcome == "gagne":
				wins += 1
				wins_total += 1
				for id in s.relations:
					rel_in_wins[id] = rel_in_wins.get(id, 0) + 1
		print("%-7s passent la semaine 2 : %3d %% · gagnent : %3d %% · fins %s · meilleure recette moyenne %d F" % [
			name, 100 * past2 / n, 100 * wins / n, str(causes), receipts / n])
	if wins_total > 0:
		var top := 0
		for id in rel_in_wins: top = maxi(top, rel_in_wins[id])
		print("Relation la plus présente dans les victoires : %d %%" % (100 * top / wins_total))
	quit()

func play(r: Rules, seed_value: int, prof: Dictionary) -> RunState:
	var s := r.new_run(seed_value)
	var luck := SeededRng.new(seed_value * 7 + 1)
	var guard := 0
	while s.phase != "fin" and guard < 20000:
		guard += 1
		match s.phase:
			"expo":
				for i in s.lots.size():
					for d in s.lots[i].defects:
						if r.tool_allowed(s, d.tool) and luck.chance(prof.find):
							r.apply(s, {"type": "probe", "lot": i, "tool": d.tool, "x": d.x, "y": d.y})
				r.apply(s, {"type": "end_expo"})
			"vente":
				var lot := s.current_lot()
				var est: int = lot.estimate
				var reserve := int(s.debt * prof.reserve)
				var cap := int(est * prof.ratio)
				if lot.marked:
					cap = int(est * 0.7) if prof.bluff else 0
				if s.sale.player == "waiting" and cap > s.sale.price and s.money - reserve >= s.sale.price:
					r.apply(s, {"type": "hold"})
				if s.sale.player == "in" and (s.sale.price + s.sale.step > cap or s.money - reserve < s.sale.price + s.sale.step):
					# Le bluffeur ne lâche que s'il reste un rival pour payer.
					r.apply(s, {"type": "release"})
				r.apply(s, {"type": "sale_tick"})
			"vernissage":
				var dress := r.rel_has(s, "maquiller_faux")
				var idx := []
				for i in s.collection.size():
					if s.hangable(i, dress): idx.append(i)
				idx.sort_custom(func(a, b): return r.db.painting(StringName(s.collection[a].pid)).base_value > r.db.painting(StringName(s.collection[b].pid)).base_value)
				r.apply(s, {"type": "hang", "indices": idx.slice(0, r.bal.frames)})
				r.apply(s, {"type": "open_doors"})
			"dimanche":
				r.apply(s, {"type": "vautrin"})
			"cafe":
				if prof.cafe:
					if not s.tools.has("radio") and s.week >= 2 and s.money > r.bal.radio_price + 2000:
						r.apply(s, {"type": "buy_radio"})
					for id in s.cafe_offer.duplicate():
						if s.money > r.relation(id).price + 2500:
							r.apply(s, {"type": "recruit", "id": id})
							break
				r.apply(s, {"type": "leave_cafe"})
	return s

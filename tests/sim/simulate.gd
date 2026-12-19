extends SceneTree
## Simulation d'équilibrage : N parties par profil de joueur robot, sans affichage.
## godot --headless --path . -s tests/sim/simulate.gd -- 1000
## Cible de départ (section 10) : un joueur moyen tient 4 à 6 semaines.

const MAX_WEEKS := 40

const PROFILES := {
	"naif": {"inspect": false, "bid_ratio": 0.9, "hang_fakes": true},
	"moyen": {"inspect": true, "bid_ratio": 0.85, "hang_fakes": false},
	"expert": {"inspect": true, "bid_ratio": 0.8, "hang_fakes": false},
}

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000
	var rules := Rules.new(ContentDB.load_from("res://data"), load("res://data/balance.tres"))
	print("Simulation : %d parties par profil" % n)
	for name in PROFILES:
		var weeks: Array[int] = []
		var sales := 0
		var fakes := 0
		for i in n:
			var s := play(rules, i, PROFILES[name])
			weeks.append(s.week - 1)
			sales += s.best_sale
			fakes += s.fakes_bought
		weeks.sort()
		var mean: float = weeks.reduce(func(a, b): return a + b, 0) / float(n)
		print("%-7s semaines tenues : moyenne %.1f · médiane %d · 10e pct %d · 90e pct %d · max %d · meilleur vernissage moyen %d F · faux achetés/partie %.2f" % [
			name, mean, weeks[n / 2], weeks[n / 10], weeks[n * 9 / 10], weeks[-1], sales / n, fakes / float(n)])
	quit()

func play(r: Rules, seed_value: int, p: Dictionary) -> RunState:
	var s := r.new_run(seed_value)
	while s.day != RunState.Day.BANKRUPT and s.week <= MAX_WEEKS:
		match s.day:
			RunState.Day.CATALOGUE:
				var by_est := s.lots.duplicate()
				by_est.sort_custom(func(a, b): return a.estimate > b.estimate)
				for l in by_est.slice(0, r.bal.max_selected_lots):
					r.apply(s, {"type": "toggle_lot", "uid": l.uid})
				r.apply(s, {"type": "next_day"})
			RunState.Day.INSPECTION:
				if p.inspect:
					for l in s.selected_lots():
						for t in s.tools:
							r.apply(s, {"type": "inspect", "uid": l.uid, "tool": t})
				r.apply(s, {"type": "next_day"})
			RunState.Day.AUCTION:
				var lot := s.current_auction_lot()
				var cap: int = int(lot.estimate * p.bid_ratio)
				if not lot.found_defects.is_empty():
					cap = 0
				var guard := 0
				while s.auction_leader != &"player" and guard < 100:
					guard += 1
					var next: int = s.auction_price if s.auction_leader == &"" else Auction.step(s.auction_price, r.bal)
					if next > cap or next > s.money:
						break
					r.apply(s, {"type": "bid"})
				r.apply(s, {"type": "hammer"})
			RunState.Day.APPRAISAL:
				r.apply(s, {"type": "next_day"})
			RunState.Day.GALLERY:
				var pool := s.collection.filter(func(l): return p.hang_fakes or not l.is_fake)
				pool.sort_custom(func(a, b): return a.true_value > b.true_value)
				for i in mini(pool.size(), s.frames):
					r.apply(s, {"type": "hang", "uid": pool[i].uid, "frame": i})
				r.apply(s, {"type": "vernissage"})
			RunState.Day.SATURDAY:
				if p.inspect:
					var due := r.bal.payment_for_week(s.week)
					for item in r.db.shop_items():
						if s.money - item.price >= due * 1.5 + 6000:   # garder de quoi enchérir
							r.apply(s, {"type": "buy", "item": item.id})
				r.apply(s, {"type": "next_day"})
			RunState.Day.SUNDAY:
				r.apply(s, {"type": "pay"})
	return s

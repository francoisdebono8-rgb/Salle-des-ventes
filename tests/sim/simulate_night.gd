extends SceneTree
## Équilibrage de la soirée de vente (cœur v2). Robots : naïf (n'examine pas) et expert.
## godot --headless --path . -s tests/sim/simulate_night.gd -- 1000

func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var n := int(args[0]) if args.size() > 0 else 1000
	var db := ContentDB.load_from("res://data")
	for profile in [{"name": "naif", "examine": false, "limit": 1.0}, {"name": "prudent", "examine": true, "limit": 0.8}, {"name": "expert", "examine": true, "limit": 0.95}]:
		var nights: Array[int] = []
		var first_night_ok := 0
		for i in n:
			var g := Night.new(db, i)
			var guard := 0
			while g.phase != Night.Phase.GAME_OVER and g.night <= 30 and guard < 5000:
				guard += 1
				match g.phase:
					Night.Phase.EXAMINE:
						var sus := false
						if profile.examine:
							for t in [&"loupe", &"uv", &"radio"]:
								if g.charges.get(t, 0) > 0:
									for e in g.apply({"type": "examine", "tool": t}):
										if e.type == "suspect": sus = true
						if sus or g.apply({"type": "start_bid"})[0].type == "rejected":
							if g.phase == Night.Phase.EXAMINE: g.apply({"type": "pass"})
					Night.Phase.BIDDING:
						if g.price + g.step_price() > g.lot().estimate * profile.limit:
							g.apply({"type": "release"})
						else:
							g.apply({"type": "tick"})
					Night.Phase.VERDICT:
						g.apply({"type": "next"})
					Night.Phase.SHOP:
						g.apply({"type": "pick", "index": 0})
			nights.append(g.night - 1 if g.phase == Night.Phase.GAME_OVER else g.night)
			if g.night > 1: first_night_ok += 1
		nights.sort()
		var mean: float = nights.reduce(func(a, b): return a + b, 0) / float(n)
		print("%-8s soirées réussies : moyenne %.1f · médiane %d · 10e %d · 90e %d · 1re soirée réussie %d %%" % [profile.name, mean, nights[n / 2], nights[n / 10], nights[n * 9 / 10], first_night_ok * 100 / n])
	quit()

class_name WeekGenerator
extends RefCounted
## Fabrique les lots de la semaine : vrais et faux, avec leurs défauts cachés.

static func generate(s: RunState, db: ContentDB, bal: Balance) -> Array[Dictionary]:
	s.lots.clear()
	var pool := db.paintings_for_tier(s.city_tier)
	s.rng.shuffle(pool)
	var fake_share := bal.fake_share_for_week(s.week)
	var forgers := db.sorted_values(db.forgers).filter(func(f): return f.min_tier <= s.city_tier)
	var count := mini(bal.lots_per_week, pool.size())
	for i in count:
		var p: PaintingData = pool[i]
		var lot := Lot.new()
		lot.uid = s.next_uid
		s.next_uid += 1
		lot.painting = p
		var value := int(p.base_value * s.rng.randf_range(0.85, 1.25))
		var noise := s.rng.randf_range(-bal.estimate_noise, bal.estimate_noise)
		if not forgers.is_empty() and s.rng.chance(fake_share):
			var f: ForgeryProfile = s.rng.pick(forgers)
			lot.is_fake = true
			lot.forger_id = f.id
			lot.forger_quality = f.quality
			var n := s.rng.randi_range(f.min_defects, f.max_defects)
			var pool_d := f.defect_pool.duplicate()
			s.rng.shuffle(pool_d)
			for k in mini(n, pool_d.size()):
				lot.defects.append(pool_d[k])
			lot.estimate = _round_price(value * (1.0 + noise))
			lot.true_value = _round_price(value * bal.fake_sale_ratio)
		else:
			lot.estimate = _round_price(value * (1.0 + noise))
			lot.true_value = _round_price(value)
		s.lots.append(lot)
	s.inspection_left = bal.inspection_actions + s.inspection_bonus
	var tags := [&"marine", &"portrait", &"paysage", &"nature_morte", &"bleu", &"rouge", &"ocre"]
	s.demand_tag = s.rng.pick(tags)
	return [{"type": "week_started", "week": s.week, "lots": s.lots.size(), "demand": s.demand_tag}]

static func _round_price(v: float) -> int:
	return maxi(100, int(round(v / 50.0)) * 50)

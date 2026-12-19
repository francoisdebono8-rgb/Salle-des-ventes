extends PhaseView
## Mercredi, la vente. Maintiens ta palette : le prix monte tant que deux palettes tiennent.
## Lis les cigarettes des rivaux. Lâche avant eux pour leur faire payer le prix (bluff).

const BOX := Rect2(280, 150, 560, 470)
const GOING := ["", "Une fois…", "Deux fois…", "Trois fois…"]

var painting: FramedPainting
var easel: Easel
var status: Label
var price: Label
var leader: Label
var lesson: Label
var counter: Label
var est_l: Label
var paddle: Paddle
var paddle_hint: Label
var figures: Dictionary = {}
var timer: Timer
var _queue: Array[Dictionary] = []
var _anim := false
var _steps := 0

func light() -> Array:
	return [Vector2(0.45, 0.3), Vector2(0.75, 0.55), 0.85]

func enter() -> void:
	var front := TextureRect.new()
	var g := GradientTexture2D.new()
	g.fill_from = Vector2(0, 0)
	g.fill_to = Vector2(0, 1)
	var gr := Gradient.new()
	gr.set_color(0, Color(UI.VELVET, 0.0))
	gr.set_color(1, Color("0c0306"))
	gr.add_point(0.5, Color("0c0306", 0.85))
	g.gradient = gr
	front.texture = g
	front.size = Vector2(1920, 560)
	front.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(front, Vector2(0, 520))
	put(UI.text("Mercredi, la vente", 22, UI.GOLD_LIGHT, "hand"), Vector2(1480, 34))
	counter = UI.text("", 22, UI.MUTED)
	put(counter, Vector2(1480, 66))
	status = UI.text("", 28, UI.GOLD_LIGHT, "hand")
	put(status, Vector2(930, 170))
	price = UI.text("", 150, UI.CREAM, "display")
	put(price, Vector2(920, 200))
	leader = UI.text("", 28, UI.CREAM)
	put(leader, Vector2(930, 395))
	lesson = UI.wrap(UI.text("", 21, UI.GOLD_LIGHT, "hand"), 600)
	put(lesson, Vector2(930, 445))
	paddle = Paddle.new()
	put(paddle, Vector2(40, 700))
	paddle.raised.connect(func(): act({"type": "hold"}))
	paddle.lowered.connect(func(): act({"type": "release"}))
	paddle_hint = UI.wrap(UI.text("Maintiens ta palette pour enchérir\n(clic maintenu ou espace)", 19, UI.CREAM), 300)
	put(paddle_hint, Vector2(270, 900))
	timer = Timer.new()
	timer.wait_time = Game.bal.tick_seconds
	timer.timeout.connect(_on_tick)
	add_child(timer)
	_build_lot(true)
	timer.start()

func _on_tick() -> void:
	if _anim or s().phase != "vente":
		return
	act({"type": "sale_tick"})

func _build_lot(first := false) -> void:
	var lot := s().current_lot()
	if lot.is_empty():
		return
	var p := Game.db.painting(StringName(lot.pid))
	for n in [painting, easel, est_l]:
		if n: n.queue_free()
	for k in figures:
		figures[k].queue_free()
	figures.clear()
	easel = Easel.new()
	var sz := FramedPainting.fit(p.image, BOX.size, 14)
	var pos := BOX.position + Vector2((BOX.size.x - sz.x) / 2, BOX.size.y - sz.y)
	easel.size = Vector2(sz.x * 0.9, 240)
	put(easel, pos + Vector2(sz.x * 0.05, sz.y - 30))
	painting = UI.framed(p.image, sz, 14)
	put(painting, pos)
	if lot.marked:
		painting.stamp("FAUX", UI.DANGER, 0, false)
	est_l = UI.text("%s · %s · estimée %s" % [p.title, p.artist.display_name.substr(p.artist.display_name.find(" ") + 1), UI.francs(lot.estimate)], 21, UI.MUTED)
	add_child(est_l)
	est_l.reset_size()
	est_l.position = Vector2(BOX.get_center().x - est_l.size.x / 2, BOX.end.y + 26)
	counter.text = "Lot %d sur %d" % [s().sale_index + 1, s().lots.size()]
	_steps = 0
	status.text = "Mise à prix"
	price.text = UI.francs(s().sale.price)
	leader.text = ""
	lesson.text = "Faux repéré mardi : laisse-les monter, puis lâche avant le dernier rival. Il paiera le prix fort." if lot.marked else ""
	var rv: Array = s().sale.rivals
	var xs := [960.0, 1280.0, 1600.0]
	if rv.size() == 2: xs = [1060.0, 1460.0]
	for i in rv.size():
		var r: Dictionary = rv[i]
		var f := RivalFigure.new()
		f.rival_name = r.name
		f.number = [12, 44, 8, 63][hash(r.id) % 4]
		f.scale = Vector2(1.15, 1.15)
		put(f, Vector2(xs[i] - 184, 560))
		figures[r.id] = f
		if not r["in"]:
			f.drop()
		Juice.enter(f, Vector2(0, 60), 0.45, 0.1 * i)
	_refresh_rivals()
	paddle.locked = false
	paddle.up = false
	Juice.enter(painting, Vector2(-60, 0), 0.4)
	if not first:
		Audio.paddle()

func _refresh_rivals() -> void:
	for r in s().sale.rivals:
		var f: RivalFigure = figures.get(r.id)
		if f == null or f.out: continue
		var c := Sale.cigarette(s(), r)
		f.cig = c
		var tell := "fume, détendu"
		var col := UI.GOLD_LIGHT
		if c < 0.3:
			tell = "écrase presque"
			col = UI.DANGER
		elif c < 0.6:
			tell = "tire nerveusement"
			col = Color("f0a060")
		f.set_info(tell, col, s().purses.get(r.id, 0))
	var l: String = s().sale.leader
	if l == "player":
		leader.text = "Ta palette tient."
	elif l != "":
		leader.text = "%s tient." % _name(l)
	else:
		leader.text = "Personne ne lève."

func _name(id: String) -> String:
	var r: RivalData = Game.db.rivals.get(StringName(id))
	return r.display_name if r else id

func on_event(ev: Dictionary) -> void:
	if _anim:
		_queue.append(ev)
		return
	_handle(ev)

func _handle(ev: Dictionary) -> void:
	match ev.type:
		"price":
			_steps += 1
			price.text = UI.francs(ev.price)
			Juice.bump(price)
			Audio.tick(_steps)
			status.text = "Enchère"
			_refresh_rivals()
		"going":
			status.text = GOING[mini(ev.n, 3)]
			Juice.bump(status, 1.15)
			Audio.going(ev.n)
			_refresh_rivals()
		"rival_out":
			var f: RivalFigure = figures.get(ev.id)
			if f:
				f.drop()
				Juice.feedback(Juice.SMALL, f.global_position, self, "sigh")
			_refresh_rivals()
		"player_in":
			paddle_hint.text = "Tu tiens. Lâche pour sortir de ce lot."
			_refresh_rivals()
		"player_out":
			paddle.locked = true
			paddle_hint.text = "Tu es sorti de ce lot."
			_refresh_rivals()
		"palette_forced":
			paddle.up = false
			paddle.locked = true
			paddle_hint.text = "Pas assez d'argent : ta palette retombe."
			Audio.click("cancel")
			Fx.shake(paddle, 10, 0.25)
		"sold":
			_anim = true
			await _hammer(ev)
			_anim = false
			_flush()
		"lot_opened":
			_build_lot()
		"sale_over":
			_anim = true
			timer.stop()
			var l := UI.text("La vente est close.", 72, UI.CREAM, "display")
			put(l, Vector2(960 - 330, 470))
			Juice.enter(l, Vector2(0, 20), 0.3)
			await get_tree().create_timer(1.0).timeout
			main.advance()

func _flush() -> void:
	while not _queue.is_empty() and not _anim:
		_handle(_queue.pop_front())

## « Adjugé ! » Coup de marteau. Grand lot gagné : ralenti, tremblement, arrêt sur image.
func _hammer(ev: Dictionary) -> void:
	var mine: bool = ev.winner == "player"
	var big: bool = mine and ev.masterpiece
	paddle.up = false
	status.text = "Adjugé !"
	if ev.winner == "":
		leader.text = "Invendu. Personne n'a levé."
		Audio.going(4)
		await get_tree().create_timer(1.0).timeout
		return
	leader.text = "À toi, pour %s." % UI.francs(ev.price) if mine else "À %s, pour %s." % [_name(ev.winner), UI.francs(ev.price)]
	var at := painting.global_position + painting.size / 2
	if big:
		Engine.time_scale = 0.35
		Juice.feedback(Juice.BIG, at, self, "hammer")
		painting.stamp("Adjugé", UI.GOLD_LIGHT)
		Audio.fanfare()
		for f in figures.values():
			if not f.out: f.drop()
		await get_tree().create_timer(0.7, true, false, true).timeout
		Engine.time_scale = 1.0
		await get_tree().create_timer(1.3).timeout
	else:
		Juice.feedback(Juice.MEDIUM, at, self, "hammer")
		painting.stamp("Adjugé" if mine else "Vendu", UI.GOLD_LIGHT if mine else UI.MUTED)
		if not mine and (s().lots[ev.index].fake or ev.price > ev.estimate):
			lesson.text = "Bien joué : %s a payé %s." % [_name(ev.winner), "un faux" if s().lots[ev.index].fake else "plus que l'estimation"]
		await get_tree().create_timer(1.4).timeout
	if mine:
		var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
		tw.tween_property(painting, "position", Vector2(-200, 60), 0.4)
		tw.parallel().tween_property(painting, "scale", Vector2(0.3, 0.3), 0.4)
		await tw.finished

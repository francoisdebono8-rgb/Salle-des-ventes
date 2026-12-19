extends PhaseView
## Mercredi, la vente, dans la salle 7 de l'Hôtel Drouot en 3D.
## Le commissaire-priseur est sur son estrade, la toile sur le chevalet, le prix sur la plaque
## du pupitre. Les rivaux sont assis devant toi, chacun avec son chapeau : ils lèvent leur
## palette, s'agitent quand ils approchent de leur limite, se tassent quand ils lâchent.
## Toi, tu maintiens ta palette bleue (clic maintenu ou Espace). Clic sur la toile : zoom.

const GOING := ["", "Une fois…", "Deux fois…", "Trois fois…"]

var salle: SalleVente3D
var status: Label
var price: Label
var leader: Label
var lesson: Label
var counter: Label
var est_l: Label
var zoom_hint: Label
var paddle: Paddle
var paddle_hint: Label
var tags: Dictionary = {}            # id rival -> Label (nom + humeur)
var timer: Timer
var _queue: Array[Dictionary] = []
var _anim := false
var _steps := 0
var _out: Dictionary = {}

func light() -> Array:
	return [Vector2(0.5, 0.45), Vector2(0.9, 0.9), 0.25]

func enter() -> void:
	# La salle 3D remplace le décor du lieu.
	var deco: Control = get_parent().get_node_or_null("Decor")
	if deco: deco.visible = false
	salle = SalleVente3D.new()
	add_child(salle)
	move_child(salle, 0)
	salle.zoom_changed.connect(_on_zoom)
	put(UI.text("Mercredi, la vente", 22, UI.GOLD_LIGHT, "hand"), Vector2(1500, 34))
	counter = UI.text("", 22, UI.MUTED)
	put(counter, Vector2(1500, 66))
	status = UI.text("", 30, UI.GOLD_LIGHT, "hand")
	add_child(status)
	price = UI.text("", 84, UI.CREAM, "display")
	add_child(price)
	leader = UI.text("", 28, UI.CREAM)
	add_child(leader)
	lesson = UI.wrap(UI.text("", 22, UI.GOLD_LIGHT, "hand"), 760)
	put(lesson, Vector2(580, 980))
	est_l = UI.text("", 22, UI.MUTED)
	add_child(est_l)
	zoom_hint = UI.text("Clic sur la toile pour la regarder de près", 18, UI.MUTED, "hand")
	add_child(zoom_hint)
	for l in [est_l, zoom_hint]:
		_ink(l)
	paddle = Paddle.new()
	put(paddle, Vector2(1660, 720))
	paddle.raised.connect(func(): act({"type": "hold"}))
	paddle.lowered.connect(func(): act({"type": "release"}))
	paddle_hint = UI.wrap(UI.text("Maintiens ta palette pour enchérir\n(clic maintenu ou Espace)", 19, UI.CREAM), 300)
	put(paddle_hint, Vector2(1330, 960))
	timer = Timer.new()
	timer.wait_time = Game.bal.tick_seconds
	timer.timeout.connect(_on_tick)
	add_child(timer)
	_build_lot(true)
	timer.start()

func _center(l: Label, x: float, y: float) -> void:
	l.reset_size()
	l.position = Vector2(x - l.size.x / 2, y)

func _layout_texts() -> void:
	_center(status, 960, 40)
	_center(price, 960, 76)
	_center(leader, 960, 186)
	var r := salle.painting_rect()
	_center(est_l, r.get_center().x, r.position.y - 74)
	_center(zoom_hint, r.get_center().x, r.position.y - 40)

func _on_tick() -> void:
	if _anim or s().phase != "vente":
		return
	act({"type": "sale_tick"})

func _on_zoom(on: bool) -> void:
	for l in [est_l, zoom_hint, leader]:
		l.visible = not on

func _build_lot(first := false) -> void:
	var lot := s().current_lot()
	if lot.is_empty():
		return
	var p := Game.db.painting(StringName(lot.pid))
	salle.set_lot(p.image)
	salle.zoom_painting(false)
	est_l.text = "%s · %s · estimée %s" % [p.title, p.artist.display_name.substr(p.artist.display_name.find(" ") + 1), UI.francs(lot.estimate)]
	counter.text = "Lot %d sur %d" % [s().sale_index + 1, s().lots.size()]
	_steps = 0
	status.text = "Mise à prix"
	price.text = UI.francs(s().sale.price)
	salle.set_price(UI.francs(s().sale.price))
	leader.text = ""
	lesson.text = "Faux repéré mardi : laisse-les monter, puis lâche avant le dernier rival. Il paiera le prix fort." if lot.marked else ""
	for t in tags.values():
		t.queue_free()
	tags.clear()
	_out.clear()
	for f in salle.rivals.values():
		f.reset()
	for r in s().sale.rivals:
		var t := UI.text("", 22, UI.CREAM, "hand")
		_ink(t)
		add_child(t)
		tags[r.id] = t
		if not r["in"]:
			_out[r.id] = true
			var f: Figure3D = salle.rivals.get(r.id)
			if f: f.drop_out()
	_refresh_rivals()
	paddle.locked = false
	paddle.up = false
	if not first:
		Audio.paddle()

func _refresh_rivals() -> void:
	var l: String = s().sale.leader
	for r in s().sale.rivals:
		var f: Figure3D = salle.rivals.get(r.id)
		var t: Label = tags.get(r.id)
		if t == null: continue
		if _out.has(r.id):
			t.text = "%s · a lâché" % _short(r.name)
			t.add_theme_color_override("font_color", Color("8c7466"))
			continue
		var c := Sale.cigarette(s(), r)
		var tell := "détendu"
		var col := UI.GOLD_LIGHT
		if c < 0.3:
			tell = "au bord de lâcher"
			col = UI.DANGER
		elif c < 0.6:
			tell = "nerveux"
			col = Color("f0a060")
		t.text = "%s · %s" % [_short(r.name), tell]
		t.add_theme_color_override("font_color", col)
		if f:
			f.nerve = clampf(1.0 - c, 0.0, 1.0) * 0.8
			f.raise_paddle(l == r.id)
	if l == "player":
		leader.text = "Ta palette tient."
		salle.all_look(0.35)
	elif l != "":
		leader.text = "%s tient." % _name(l)
		salle.all_look(salle.rival_x(l))
	else:
		leader.text = "Personne ne lève."

## Contour sombre pour qu'un texte reste lisible devant la salle.
func _ink(l: Label) -> void:
	l.add_theme_color_override("font_outline_color", Color(0.06, 0.02, 0.02, 0.9))
	l.add_theme_constant_override("outline_size", 8)

func _short(n: String) -> String:
	return n.replace("La ", "").replace("Le ", "").replace("Maître ", "")

func _name(id: String) -> String:
	var r: RivalData = Game.db.rivals.get(StringName(id))
	return r.display_name if r else id

func _process(_dt: float) -> void:
	if salle == null or salle.camera == null:
		return
	_layout_texts()
	for id in tags:
		var t: Label = tags[id]
		t.reset_size()
		var p := salle.rival_tag_pos(id)
		p.x = clampf(p.x - t.size.x / 2, 24.0, 1896.0 - t.size.x)
		p.y = clampf(p.y - t.size.y, 300.0, 1000.0)
		t.position = p
		t.visible = not salle.zoomed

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
			salle.set_price(UI.francs(ev.price))
			Juice.bump(price)
			Audio.tick(_steps)
			status.text = "Enchère"
			_refresh_rivals()
		"going":
			status.text = GOING[mini(ev.n, 3)]
			Juice.bump(status, 1.15)
			Audio.going(ev.n)
			salle.gesture(ev.n)
			_refresh_rivals()
		"rival_out":
			_out[ev.id] = true
			var f: Figure3D = salle.rivals.get(ev.id)
			if f:
				f.drop_out()
				Juice.feedback(Juice.SMALL, salle.rival_tag_pos(ev.id), self, "sigh")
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

## « Adjugé ! » Le commissaire-priseur abat son marteau, la salle sursaute.
## Grand lot gagné : ralenti et tampon doré.
func _hammer(ev: Dictionary) -> void:
	var mine: bool = ev.winner == "player"
	var big: bool = mine and ev.masterpiece
	paddle.up = false
	salle.zoom_painting(false)
	if ev.winner == "":
		status.text = "Invendu"
		leader.text = "Personne n'a levé."
		Audio.going(4)
		await get_tree().create_timer(1.0).timeout
		return
	leader.text = "À toi, pour %s." % UI.francs(ev.price) if mine else "À %s, pour %s." % [_name(ev.winner), UI.francs(ev.price)]
	var at := salle.painting_rect().get_center()
	var hit := func():
		status.text = "Adjugé !"
		Juice.bump(status, 1.3)
		Juice.feedback(Juice.BIG if big else Juice.MEDIUM, at, self, "hammer")
	salle.strike(hit)
	if big:
		await get_tree().create_timer(0.35).timeout
		Engine.time_scale = 0.35
		Audio.fanfare()
		await get_tree().create_timer(0.7, true, false, true).timeout
		Engine.time_scale = 1.0
		await get_tree().create_timer(1.4).timeout
	else:
		if not mine and (s().lots[ev.index].fake or ev.price > ev.estimate):
			lesson.text = "Bien joué : %s a payé %s." % [_name(ev.winner), "un faux" if s().lots[ev.index].fake else "plus que l'estimation"]
		await get_tree().create_timer(1.9).timeout

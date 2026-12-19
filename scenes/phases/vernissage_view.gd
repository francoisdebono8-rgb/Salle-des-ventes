extends PhaseView
## Samedi, le vernissage. Accroche tes toiles (5 cadres), puis « Ouvrir les portes » :
## recette = cote × engouement. Les combinaisons font monter l'engouement sous tes yeux.

const COTE_COL := Color("6f86ff")
const ENG_COL := Color("ff6a52")
const SLOT := Vector2(250, 290)

var slots: Array[FrameSlot] = []
var hung_nodes: Dictionary = {}      # index de collection -> FramedPainting sur le mur
var reserve_nodes: Dictionary = {}   # index de collection -> FramedPainting en réserve
var reserve_extra: Array[Control] = []   # étiquettes de cote et boutons « Vendre »
var hung: Array = []
var cote_l: Label
var times_l: Label
var eng_l: Label
var combos_l: Label
var reserve_cap: Label
var open_btn: Button
var speed_btn: Button
var _playing := false
var _fast := false
var wall: GalleryWall

func light() -> Array:
	return [Vector2(0.56, 0.45), Vector2(0.62, 0.7), 0.8]

## Taille d'un cadre : rétrécit si l'atelier de l'oncle a ajouté des cimaises.
func _slot() -> Vector2:
	var w := minf(SLOT.x, _step() - 40.0)
	return Vector2(w, SLOT.y * w / SLOT.x)

func _step() -> float:
	return minf(296.0, 1480.0 / maxf(1.0, s().frames))

func _slot_pos(i: int) -> Vector2:
	return Vector2(420 + i * _step(), 140)

func enter() -> void:
	wall = GalleryWall.new()
	wall.slots = s().frames
	wall.slot_pos = _slot_pos(0)
	wall.slot_step = _step()
	wall.slot_size = _slot()
	put(wall, Vector2.ZERO)
	put(UI.text("Samedi, le vernissage", 22, UI.GOLD_LIGHT, "hand"), Vector2(1480, 34))
	var th := UI.text("Thème du salon : %s" % _theme_name(s().theme), 26, UI.CREAM, "hand")
	put(th, Vector2(1480, 70))
	th.rotation_degrees = -2
	var e := Game.rules.event(s())
	if e and String(e.kind) in ["cote", "theme_x2", "collectionneur"]:
		var ev_l := UI.wrap(UI.text("À la une : " + e.text, 18, UI.GOLD_LIGHT, "hand"), 400)
		put(ev_l, Vector2(1480, 104))
	for i in s().frames:
		var sl := FrameSlot.new()
		sl.size = _slot()
		put(sl, _slot_pos(i))
		slots.append(sl)
	cote_l = UI.text("0", 72, COTE_COL, "display")
	times_l = UI.text("×", 56, UI.GOLD_LIGHT, "display")
	eng_l = UI.text("1", 72, ENG_COL, "display")
	for l in [cote_l, times_l, eng_l]: add_child(l)
	combos_l = UI.wrap(UI.text("", 20, UI.GOLD_LIGHT, "hand"), 900)
	combos_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	put(combos_l, Vector2(1105 - 450, 580))
	reserve_cap = UI.text("Ta réserve : clique une toile pour l'accrocher, clique-la au mur pour la décrocher. Ou vends-la à un collectionneur.", 19, UI.MUTED)
	put(reserve_cap, Vector2(420, 650))
	_build_reserve()
	open_btn = UI.pill("Ouvrir les portes", "primary", 26)
	open_btn.pressed.connect(_open_doors)
	put(open_btn, Vector2(60, 970))
	speed_btn = UI.pill("Vitesse ×%d" % int(Game.speed), "quiet", 20)
	speed_btn.pressed.connect(func():
		Game.speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}[Game.speed]
		speed_btn.text = "Vitesse ×%d" % int(Game.speed))
	put(speed_btn, Vector2(400, 976))
	# Relations, en médaillons en bas à droite.
	var x := 1860.0
	for id in s().relations:
		var m := Medallion.new()
		m.rel = Game.rules.relation(id)
		m.radius = 36
		put(m, Vector2(x - 150, 900))
		x -= 175
	# Accroche par défaut les plus belles toiles accrochables.
	var dress := Game.rules.rel_has(s(), "maquiller_faux")
	var idx := []
	for i in s().collection.size():
		if s().hangable(i, dress): idx.append(i)
	idx.sort_custom(func(a, b): return _p(a).base_value > _p(b).base_value)
	for i in idx.slice(0, s().frames):
		_hang(i, false)
	_preview()
	if s().collection.is_empty():
		reserve_cap.text = "Aucune toile cette semaine. Les portes ouvriront quand même : la recette sera maigre."

func _theme_name(t: String) -> String:
	const N := {"bleu": "le bleu", "rouge": "le rouge", "ocre": "l'ocre", "jaune": "le jaune", "vert": "le vert",
		"blanc": "le blanc", "noir": "le noir", "paysage": "le paysage", "portrait": "le portrait",
		"marine": "la mer", "scene": "les scènes de genre", "nature_morte": "la nature morte", "nu": "le nu"}
	return N.get(t, t)

func _p(i: int) -> PaintingData:
	return Game.db.painting(StringName(s().collection[i].pid))

func _build_reserve() -> void:
	for n in reserve_nodes.values(): n.queue_free()
	reserve_nodes.clear()
	for n in reserve_extra: n.queue_free()
	reserve_extra.clear()
	var x := 420.0
	var dress := Game.rules.rel_has(s(), "maquiller_faux")
	var left := s().collection.size() - hung.size()
	var box := minf(150.0, 1440.0 / maxf(1.0, left) - 40.0)
	for i in s().collection.size():
		if hung.has(i): continue
		var c: Dictionary = s().collection[i]
		var p := _p(i)
		var sz := FramedPainting.fit(p.image, Vector2(box, box), 7)
		var f := UI.framed(p.image, sz, 7)
		put(f, Vector2(x, 690 + (box - sz.y)))
		# Sous chaque toile : sa cote au vernissage et son prix de revente.
		var cap := UI.text("cote %s" % UI.francs(Game.bal.cote_of(p.base_value)) if not (c.fake and c.known) else "faux connu", 16, UI.GOLD_LIGHT, "hand")
		put(cap, Vector2(x, 846))
		reserve_extra.append(cap)
		var price := Game.rules.sell_price(s(), i)
		var sell := UI.pill("Vendre %s" % UI.francs(price), "quiet", 15)
		sell.custom_minimum_size = Vector2(0, 38)
		sell.tooltip_text = "Un collectionneur la rachète tout de suite."
		sell.pressed.connect(func(): _sell(i))
		put(sell, Vector2(x - 6, 874))
		reserve_extra.append(sell)
		x += maxf(sz.x, 150.0) + 40
		f.tooltip_text = "%s, %s · cote %s" % [p.title, p.artist.display_name, UI.francs(Game.bal.cote_of(p.base_value))]
		if c.fake and c.known:
			f.stamp("FAUX", UI.DANGER, 30, false)
			if not dress:
				f.dim = 0.5
		f.mouse_filter = Control.MOUSE_FILTER_STOP
		f.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		Juice.button(f, "advance")
		f.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _hang(i))
		reserve_nodes[i] = f

func _hang(i: int, sound := true) -> void:
	if _playing or hung.size() >= s().frames or hung.has(i):
		if sound: Audio.click("cancel")
		return
	if not s().hangable(i, Game.rules.rel_has(s(), "maquiller_faux")):
		if sound:
			Audio.click("cancel")
			reserve_cap.text = "Un faux connu ne s'accroche pas (sauf avec Brunel, le restaurateur)."
		return
	hung.append(i)
	_layout_wall()
	_build_reserve()
	_preview()
	if sound: Juice.feedback(Juice.SMALL, Vector2.ZERO, self, "projector")

## Vendre une toile de la réserve à un collectionneur : de l'argent tout de suite,
## une toile de moins pour les vernissages suivants.
func _sell(i: int) -> void:
	if _playing: return
	var f: Control = reserve_nodes.get(i)
	var at: Vector2 = f.position + f.size / 2 if f else Vector2(960, 760)
	var ev := act({"type": "sell", "index": i})
	if ev.is_empty() or ev[0].type != "painting_sold":
		Audio.click("cancel")
		return
	var moved := []
	for k in hung:
		moved.append(k - 1 if k > i else k)
	hung = moved
	for n in hung_nodes.values(): n.queue_free()
	hung_nodes.clear()
	_layout_wall()
	_build_reserve()
	_preview()
	_float("+" + UI.francs(ev[0].price), at, UI.GOLD_LIGHT)
	Juice.feedback(Juice.MEDIUM, at, self, "hammer")
	main.hud.refresh(s())

func _unhang(i: int) -> void:
	if _playing: return
	hung.erase(i)
	_layout_wall()
	_build_reserve()
	_preview()
	Audio.click("cancel")

func _layout_wall() -> void:
	for k in hung_nodes.keys():
		if not hung.has(k):
			hung_nodes[k].queue_free()
			hung_nodes.erase(k)
	for slot_i in hung.size():
		var i: int = hung[slot_i]
		var p := _p(i)
		var sz := FramedPainting.fit(p.image, _slot(), 12)
		var pos := _slot_pos(slot_i) + (_slot() - sz) / 2
		if hung_nodes.has(i):
			hung_nodes[i].position = pos
			continue
		var f := UI.framed(p.image, sz, 12)
		put(f, pos)
		f.mouse_filter = Control.MOUSE_FILTER_STOP
		f.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		f.tooltip_text = "%s · cote %s" % [p.title, UI.francs(Game.bal.cote_of(p.base_value))]
		f.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _unhang(i))
		if s().collection[i].fake and s().collection[i].known:
			f.stamp("maquillé", UI.MUTED, 28, false)
		hung_nodes[i] = f
		Juice.enter(f, Vector2(0, -30), 0.25)
	for k in slots.size():
		slots[k].visible = k >= hung.size()

func _preview() -> void:
	var res := Vernissage.score(Game.rules, s(), hung)
	# L'aperçu ne révèle pas les faux non repérés : il compte toutes les toiles.
	var cote := 0
	for i in hung:
		cote += Game.bal.cote_of(_p(i).base_value)
	_set_score(cote, res.engouement)
	var parts := []
	for st in res.steps:
		if st.type == "combo":
			parts.append("%s %s" % [st.label, ("×%s" % _num(st.mul)) if st.has("mul") else "+%s" % _num(st.add)])
	combos_l.text = "  ·  ".join(parts) if not parts.is_empty() else "Même peintre, même école, thème du salon : chaque combinaison fait grimper l'engouement."

func _num(v: float) -> String:
	return str(int(v)) if v == floor(v) else "%.1f" % v

func _set_score(cote: int, eng: float) -> void:
	cote_l.text = UI.francs(cote)
	eng_l.text = _num(eng)
	for l in [cote_l, times_l, eng_l]: l.reset_size()
	var total := cote_l.size.x + times_l.size.x + eng_l.size.x + 48
	var x := 1105 - total / 2
	cote_l.position = Vector2(x, 470)
	times_l.position = Vector2(x + cote_l.size.x + 24, 482)
	eng_l.position = Vector2(x + cote_l.size.x + times_l.size.x + 48, 470)

func _gui_input(e: InputEvent) -> void:
	if _playing and e is InputEventMouseButton and e.pressed:
		_fast = true

func _wait(t: float) -> void:
	await get_tree().create_timer(t / (Game.speed * (4.0 if _fast else 1.0))).timeout

## Mini-cinématique « Les portes s'ouvrent » : projecteur sur chaque toile, la cote saute,
## les combinaisons font monter l'engouement, puis le compteur roule jusqu'à la recette.
func _open_doors() -> void:
	if _playing: return
	_playing = true
	open_btn.disabled = true
	act({"type": "hang", "indices": hung})
	for n in reserve_nodes.values():
		create_tween().tween_property(n, "modulate:a", 0.0, 0.3)
	reserve_cap.visible = false
	create_tween().tween_property(wall, "modulate", Color(0.5, 0.45, 0.45), 0.5)
	var ev := act({"type": "open_doors"})
	var cote := 0
	var eng := 1.0
	var note := 0
	_set_score(0, 1.0)
	combos_l.text = ""
	var lines := []
	await _wait(0.6)
	for e in ev:
		match e.type:
			"cote":
				var f: FramedPainting = hung_nodes.get(e.index)
				cote = e.cote
				_set_score(cote, eng)
				Juice.bump(cote_l)
				Audio.note(note)
				note += 1
				if f:
					f.highlight = UI.GOLD_LIGHT
					Juice.bump(f, 1.06)
					_float("+" + UI.francs(e.value), f.position + Vector2(f.size.x / 2, -10), COTE_COL)
				await _wait(0.45)
			"fake_revealed":
				var f: FramedPainting = hung_nodes.get(e.index)
				if f:
					f.stamp("FAUX", UI.DANGER)
					f.dim = 0.6
					_float("Un faux ! Réputation -1", f.position + Vector2(f.size.x / 2, -10), UI.DANGER)
				Juice.feedback(Juice.MEDIUM, f.global_position if f else Vector2(960, 300), self, "whisper")
				await _wait(1.0)
			"fake_dressed":
				var f: FramedPainting = hung_nodes.get(e.index)
				if f: _float("Maquillé. Réputation -1", f.position + Vector2(f.size.x / 2, -10), UI.MUTED)
				await _wait(0.4)
			"combo":
				if e.has("mul"):
					eng *= e.mul
				else:
					eng += e.add
				lines.append("%s %s" % [e.label, ("×" + _num(e.mul)) if e.has("mul") else "+" + _num(e.add)])
				combos_l.text = "  ·  ".join(lines)
				_set_score(cote, eng)
				Juice.bump(eng_l, 1.25)
				Audio.note(note)
				note += 1
				_float(e.label, eng_l.position + Vector2(eng_l.size.x / 2, -20), ENG_COL)
				await _wait(0.55)
			"receipt":
				await _receipt(e)
	_playing = false

func _receipt(e: Dictionary) -> void:
	await _wait(0.3)
	var big := UI.text("0 F", 110, UI.CREAM, "display")
	put(big, Vector2(1105 - 250, 700))
	var cap := UI.text("Recette de la soirée", 24, UI.GOLD_LIGHT, "hand")
	put(cap, Vector2(1105 - 120, 672))
	var tw := Fx.roll_label(big, 0, e.receipt, Game.bal.counter_roll_s / Game.speed, func(v):
		big.text = UI.francs(v)
		big.reset_size()
		big.position.x = 1105 - big.size.x / 2
		return big.text)
	await tw.finished
	var covered: bool = e.money >= e.debt
	Juice.feedback(Juice.BIG if covered else Juice.MEDIUM, big.global_position + big.size / 2, self, "hammer")
	if covered:
		Audio.fanfare()
	main.hud.refresh(s())
	var msg := "De quoi payer Vautrin." if covered else "Il manque %s pour la traite de dimanche." % UI.francs(e.debt - e.money)
	if e.type == "receipt" and s().phase == "fin":
		msg = "Le Tout-Paris ne vient plus voir des faux. Ta réputation est ruinée."
	var m := UI.text(msg, 26, UI.GREEN.lightened(0.4) if covered else UI.DANGER, "hand")
	add_child(m)
	m.reset_size()
	m.position = Vector2(1105 - m.size.x / 2, 840)
	Juice.enter(m)
	var next := UI.pill("Dimanche : Vautrin passe" if s().phase != "fin" else "Lire L'Écho des Ventes", "primary", 26)
	next.pressed.connect(func(): main.advance())
	put(next, Vector2(60, 970))
	open_btn.visible = false
	speed_btn.visible = false
	Juice.enter(next, Vector2(0, 20))
	next.grab_focus()

func _float(t: String, pos: Vector2, col: Color) -> void:
	var l := UI.text(t, 30, col, "display")
	add_child(l)
	l.reset_size()
	l.position = pos - Vector2(l.size.x / 2, l.size.y)
	var tw := l.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 50, 0.9 / Game.speed)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 0.9 / Game.speed).set_delay(0.4 / Game.speed)
	tw.tween_callback(l.queue_free)

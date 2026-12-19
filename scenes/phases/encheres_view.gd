extends PhaseView
## La vente du samedi à Drouot : c'est toi qui tiens le marteau.
## Le prix monte tout seul, les rivaux lèvent leur palette. Celui qui tremble va bientôt lâcher.
## Frappe trop tôt : la toile part pour pas cher. Trop tard : plus personne, le lot est ravalé
## et retourne dans la caisse, déprécié.

const INSET := Vector2(300, 230)

var salle: SalleVente3D
var price_l: Label
var lot_l: Label
var count_l: Label
var info_l: Label
var hint_l: Label
var total_l: Label
var inset: TextureRect
var inset_frame: Panel
var hammer_btn: Button
var key_l: Label
var tags := {}             # id -> Label (nom + numéro au-dessus de la tête)
var _bidders: Array = []
var _timer := 0.0
var _running := false
var _lot_value := 0
var _dealer := 0
var _total := 0
var _first := true
var _leader := ""
var _buying := false
var _btimer := 0.0
var paddle_btn: Button
var going_l: Label
var my_paddle: Control
var _grime: ShaderMaterial

func light() -> Array:
	return [Vector2(0.5, 0.5), Vector2(0.9, 0.9), 0.0]

func enter() -> void:
	var deco: Control = get_parent().get_node_or_null("Decor")
	if deco: deco.visible = false
	salle = SalleVente3D.new()
	salle.rostrum = true
	add_child(salle)
	move_child(salle, 0)
	_build()
	Events.atelier_event.connect(_on_event)
	await get_tree().create_timer(1.1).timeout
	if not is_inside_tree(): return
	_say_big("Samedi, Hôtel Drouot", "Mesdames, messieurs… la vente est ouverte.")
	await get_tree().create_timer(1.6).timeout
	if not is_inside_tree(): return
	Game.adispatch({"type": "open_sale"})

func _ink(l: Label, px := 8) -> Label:
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.92))
	l.add_theme_constant_override("outline_size", px)
	return l

func _build() -> void:
	# Le lot en vente, dans son cadre doré, en haut à droite (comme un écran de salle).
	inset_frame = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2a1a10")
	sb.border_color = UI.GOLD
	sb.set_border_width_all(10)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = 18
	inset_frame.add_theme_stylebox_override("panel", sb)
	inset_frame.size = INSET + Vector2(20, 20)
	inset_frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	put(inset_frame, Vector2(1560, 40))
	inset = TextureRect.new()
	inset.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inset.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	inset.size = INSET
	inset.position = Vector2(10, 10)
	inset_frame.add_child(inset)
	inset_frame.modulate.a = 0.0
	lot_l = _ink(UI.text("", 24, UI.CREAM, "hand"))
	add_child(lot_l)
	count_l = _ink(UI.text("", 22, UI.GOLD_LIGHT, "hand"))
	put(count_l, Vector2(60, 40))
	total_l = _ink(UI.text("", 22, UI.MUTED, "hand"))
	put(total_l, Vector2(60, 76))
	# Le prix, énorme, peint en or au-dessus du pupitre.
	price_l = _ink(UI.text("", 120, UI.GOLD_LIGHT, "display"), 14)
	price_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	price_l.size = Vector2(900, 150)
	put(price_l, Vector2(510, 690))
	info_l = _ink(UI.text("", 26, UI.CREAM, "hand"))
	info_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	info_l.size = Vector2(1000, 40)
	put(info_l, Vector2(460, 850))
	hint_l = _ink(UI.text("", 30, UI.CREAM, "display"), 10)
	hint_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_l.size = Vector2(1400, 90)
	put(hint_l, Vector2(260, 150))
	hammer_btn = UI.pill("  ADJUGÉ !  ", "primary", 40)
	hammer_btn.pressed.connect(_hammer)
	put(hammer_btn, Vector2(820, 935))
	hammer_btn.reset_size()
	hammer_btn.position.x = 960 - hammer_btn.size.x / 2
	hammer_btn.disabled = true
	key_l = _ink(UI.text("ou Espace", 20, UI.MUTED, "hand"))
	put(key_l, Vector2(1010 + hammer_btn.size.x / 2, 975))

func _process(dt: float) -> void:
	if _buying:
		_btimer += dt
		if _btimer >= Game.abal.buy_tick_s:
			_btimer = 0.0
			Game.adispatch({"type": "buy_tick"})
	var order: Array = tags.keys()
	order.sort_custom(func(x, y): return salle.rival_x(x) < salle.rival_x(y))
	var k := 0
	for id in order:
		var l: Label = tags[id]
		var p := salle.rival_tag_pos(id) - Vector2(0, 44 * (k % 2))
		k += 1
		var f: Figure3D = salle.rivals.get(id)
		var jitter := Vector2.ZERO
		if f and f.nerve > 0.5 and not Juice.setting("reduce_motion", false):
			jitter = Vector2(randf_range(-2, 2), randf_range(-1.5, 1.5))
		l.position = (p - Vector2(l.size.x / 2, l.size.y)).clamp(Vector2(10, 10), Vector2(1910 - l.size.x, 1070)) + jitter
	if not _running: return
	_timer += dt
	if _timer >= Game.abal.sale_tick_s:
		_timer -= Game.abal.sale_tick_s
		Game.adispatch({"type": "sale_tick"})

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_SPACE:
		if _buying: _bid()
		else: _hammer()
		get_viewport().set_input_as_handled()

func _hammer() -> void:
	if not _running: return
	Game.adispatch({"type": "hammer"})

# --- Événements -----------------------------------------------------------------------------------

func _on_event(ev: Dictionary) -> void:
	if not is_inside_tree(): return
	match ev.type:
		"lot_up": _lot_up(ev)
		"price":
			price_l.text = UI.francs(ev.price)
			Juice.bump(price_l, 1.06)
			_raise_someone()
			_info_vs_dealer(int(ev.price))
		"bidder_trembles":
			var f: Figure3D = salle.rivals.get(ev.id)
			if f: f.nerve = 1.0
			var l: Label = tags.get(ev.id)
			if l:
				l.text = l.text.split("\n")[0] + "\nhésite…"
				l.add_theme_color_override("font_color", UI.GOLD_LIGHT)
			Audio.whisper()
		"bidder_out":
			var f: Figure3D = salle.rivals.get(ev.id)
			if f: f.drop_out()
			var l: Label = tags.get(ev.id)
			if l:
				l.text = l.text.split("\n")[0] + "\nse retire"
				create_tween().tween_property(l, "modulate:a", 0.35, 0.4)
			Audio.sigh()
		"bought_in":
			_running = false
			hammer_btn.disabled = true
			_stamp("RAVALÉ", UI.MUTED)
			info_l.text = "Plus personne… Le lot retourne dans ta caisse, à %s." % UI.francs(ev.lot.val)
			_next_after(2.2)
		"hammered":
			_running = false
			hammer_btn.disabled = true
			_total += int(ev.price)
			Audio.hammer()
			Juice.feedback(3, Vector2(960, 760), self)
			_stamp("ADJUGÉ !", UI.GOLD_LIGHT)
			var f: Figure3D = salle.rivals.get(ev.winner)
			if f: f.raise_paddle(true)
			salle.all_look(salle.rival_x(ev.winner))
			var diff := int(ev.price) - int(ev.dealer)
			info_l.text = "À %s, pour %s. %s" % [ev.name, UI.francs(ev.price),
				("%s de plus que chez le brocanteur !" % UI.francs(diff)) if diff > 0 else ("Le brocanteur en donnait %s…" % UI.francs(ev.dealer))]
			info_l.add_theme_color_override("font_color", UI.GOLD_LIGHT if diff > 0 else UI.MUTED)
			Audio.coins(5 if diff > 0 else 2)
			total_l.text = "Recette : %s" % UI.francs(_total)
			_next_after(2.4)
		"sale_over": _sale_over(ev)
		"buy_up": _buy_up(ev)
		"bid":
			price_l.text = UI.francs(ev.price)
			Juice.bump(price_l, 1.08)
			Audio.paddle()
			_going("")
			var pote: Figure3D = salle.rivals.get(Game.abal.pote.id)
			if ev.who == "pote":
				if pote: pote.raise_paddle(true)
				salle.all_look(salle.rival_x(Game.abal.pote.id))
				_paddle(false)
				info_l.text = "%s relance ! À toi de lever ta palette." % Game.abal.pote.name
				info_l.add_theme_color_override("font_color", UI.GOLD_LIGHT)
				salle.gesture(1)
			else:
				if pote: pote.raise_paddle(false)
				salle.all_look(0.3)
				_paddle(true)
				info_l.text = "Tu mènes. Tiens bon…"
				info_l.add_theme_color_override("font_color", UI.CREAM)
			_refresh_paddle()
		"going":
			_going(["", "Une fois…", "Deux fois…", "Trois fois…"][clampi(int(ev.n), 0, 3)])
			Audio.going(int(ev.n))
			salle.gesture(int(ev.n))
		"buy_won":
			_buying = false
			paddle_btn.disabled = true
			Audio.hammer()
			salle.strike()
			Juice.feedback(3, Vector2(960, 760), self)
			_stamp("ADJUGÉ ! À TOI", UI.GOLD_LIGHT)
			info_l.text = "Payée %s. Elle t'attend au grenier, encrassée : à toi de la révéler." % UI.francs(ev.price)
			Audio.coins(3)
			_next_after(2.6)
		"buy_lost":
			_buying = false
			paddle_btn.disabled = true
			Audio.hammer()
			salle.strike()
			_stamp("ADJUGÉ… À MOMO", UI.MUTED)
			info_l.text = "Trop tard ! %s l'emporte pour %s." % [ev.name, UI.francs(ev.price)]
			info_l.add_theme_color_override("font_color", UI.MUTED)
			Audio.sigh()
			_next_after(2.4)

# --- Acheter : tu es dans le public ---------------------------------------------------------------

func _buy_up(ev: Dictionary) -> void:
	var lot: Dictionary = ev.lot
	if ev.index == 0:
		# On descend de l'estrade et on va s'asseoir dans le public.
		for id in tags: tags[id].queue_free()
		tags.clear()
		hammer_btn.visible = false
		key_l.visible = false
		salle.set_view(false)
		_hint("À toi d'acheter !\nLève ta palette avant que ton pote ne l'emporte.", 3.2)
		await get_tree().create_timer(1.5).timeout
		if not is_inside_tree(): return
		for id in salle.rivals: salle.rivals[id].reset()
		var l := _ink(UI.text("%s  n° %d" % [Game.abal.pote.name, Game.abal.pote.number], 28, UI.GOLD_LIGHT, "hand"), 8)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		tags[Game.abal.pote.id] = l
	count_l.text = "À vendre, lot %d sur %d" % [ev.index + 1, ev.count]
	# La toile est encore encrassée : on ne voit que les indices (cadre, provenance, crasse).
	var tex := CrouteArt.texture_for(lot)
	inset.texture = tex
	if _grime == null:
		_grime = ShaderMaterial.new()
		_grime.shader = preload("res://shaders/grime.gdshader")
		var w := Image.create(1, 1, false, Image.FORMAT_L8)
		w.fill(Color.WHITE)
		var b := Image.create(1, 1, false, Image.FORMAT_L8)
		b.fill(Color.BLACK)
		_grime.set_shader_parameter("mask", ImageTexture.create_from_image(w))
		_grime.set_shader_parameter("dmg", ImageTexture.create_from_image(b))
	_grime.set_shader_parameter("level", float(lot.dirt))
	_grime.set_shader_parameter("seed", float(int(lot.art_seed) % 97))
	inset.material = _grime
	salle.set_lot(_dirty_canvas(int(lot.art_seed), bool(lot.landscape)))
	lot_l.text = "%s · cadre %s\ncrasse %s" % [lot.prov, {"nu": "nu", "bois": "de bois", "dore": "doré", "baroque": "baroque"}.get(lot.frame, lot.frame), "●".repeat(int(lot.dirt)) + "○".repeat(3 - int(lot.dirt))]
	lot_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lot_l.reset_size()
	lot_l.position = Vector2(1570 + INSET.x / 2 + 10 - lot_l.size.x / 2, 300)
	inset_frame.modulate.a = 0.0
	create_tween().tween_property(inset_frame, "modulate:a", 1.0, 0.35)
	price_l.text = UI.francs(ev.price)
	info_l.text = "%s ouvre à %s. Une relance : +%s." % [Game.abal.pote.name, UI.francs(ev.price), UI.francs(ev.step)]
	info_l.add_theme_color_override("font_color", UI.CREAM)
	var pote: Figure3D = salle.rivals.get(Game.abal.pote.id)
	if pote: pote.raise_paddle(true)
	salle.all_look(salle.rival_x(Game.abal.pote.id))
	_paddle(false)
	if paddle_btn == null:
		paddle_btn = UI.pill("  Lever ma palette  ", "primary", 36)
		paddle_btn.pressed.connect(_bid)
		add_child(paddle_btn)
		paddle_btn.reset_size()
		paddle_btn.position = Vector2(960 - paddle_btn.size.x / 2, 935)
		going_l = _ink(UI.text("", 64, UI.CREAM, "display"), 10)
		going_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		going_l.size = Vector2(900, 90)
		put(going_l, Vector2(510, 590))
	paddle_btn.visible = true
	paddle_btn.disabled = false
	_refresh_paddle()
	_going("")
	Audio.knock()
	_btimer = 0.0
	_buying = true

func _bid() -> void:
	if not _buying: return
	var ev := Game.adispatch({"type": "bid"})
	if ev[0].type == "rejected":
		Audio.click("cancel")
		if ev[0].reason == "pas_assez_d_argent":
			info_l.text = "Tu n'as que %s." % UI.francs(Game.astate.money)
			info_l.add_theme_color_override("font_color", UI.DANGER)
		Fx.shake(paddle_btn, 6.0, 0.2)

func _refresh_paddle() -> void:
	if paddle_btn == null or Game.astate.sale.is_empty(): return
	var nxt: int = int(Game.astate.sale.price) + int(Game.astate.sale.step)
	paddle_btn.text = "  Lever ma palette : %s  " % UI.francs(nxt)
	paddle_btn.reset_size()
	paddle_btn.position.x = 960 - paddle_btn.size.x / 2
	paddle_btn.disabled = Game.astate.sale.get("leader", "") == "toi"

## « Une fois… deux fois… » : le compte du commissaire-priseur, qui grossit et tremble.
func _going(t: String) -> void:
	if going_l == null: return
	going_l.text = t
	if t == "": return
	going_l.pivot_offset = going_l.size / 2
	going_l.scale = Vector2(1.5, 1.5)
	var col := UI.CREAM if not t.begins_with("Trois") else UI.DANGER
	going_l.add_theme_color_override("font_color", col)
	create_tween().tween_property(going_l, "scale", Vector2.ONE, 0.25).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

## Ta palette, au premier plan : elle se lève quand tu enchéris.
func _paddle(up: bool) -> void:
	if my_paddle == null:
		my_paddle = Control.new()
		my_paddle.mouse_filter = Control.MOUSE_FILTER_IGNORE
		my_paddle.size = Vector2(200, 420)
		my_paddle.pivot_offset = Vector2(100, 420)
		my_paddle.draw.connect(func():
			my_paddle.draw_rect(Rect2(88, 150, 24, 270), Color("6b4a2e"))
			my_paddle.draw_circle(Vector2(100, 90), 88, Color(UI.CREAM))
			my_paddle.draw_arc(Vector2(100, 90), 88, 0, TAU, 48, Color(UI.INK), 5.0)
			my_paddle.draw_string(UI.F_DISPLAY, Vector2(38, 128), "7", HORIZONTAL_ALIGNMENT_CENTER, 124, 100, Color(UI.INK)))
		put(my_paddle, Vector2(1380, 1080))
		my_paddle.queue_redraw()
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(my_paddle, "position:y", 700.0 if up else 1000.0, 0.3)
	tw.parallel().tween_property(my_paddle, "rotation_degrees", -8.0 if up else 4.0, 0.3)

func _lot_up(ev: Dictionary) -> void:
	var lot: Dictionary = ev.lot
	_lot_value = int(ev.value)
	_dealer = int(ev.dealer)
	_bidders = ev.bidders
	_leader = ""
	count_l.text = "Lot %d sur %d" % [ev.index + 1, ev.count]
	var tex := CrouteArt.texture_for(lot)
	inset.texture = tex
	salle.set_lot(tex)
	var p: PaintingData = Game.db.painting(StringName(str(lot.get("pid", ""))))
	var tier := int(lot.get("tier", 0))
	lot_l.text = ("« %s »" % p.title) if p and tier >= 2 else ("Signé %s" % lot.get("minor", "") if tier == 1 else "Une croûte")
	lot_l.reset_size()
	lot_l.position = Vector2(1570 + INSET.x / 2 + 10 - lot_l.size.x / 2, 300)
	inset_frame.modulate.a = 0.0
	inset_frame.position.y = 10
	var tw := create_tween().set_parallel()
	tw.tween_property(inset_frame, "modulate:a", 1.0, 0.35)
	tw.tween_property(inset_frame, "position:y", 40.0, 0.35).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	for id in tags:
		tags[id].queue_free()
	tags.clear()
	for id in salle.rivals:
		salle.rivals[id].reset()
		salle.rivals[id].nerve = 0.0
	for b in _bidders:
		var l := _ink(UI.text("%s  n° %d" % [b.name, b.number], 28, UI.CREAM, "hand"), 8)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		tags[b.id] = l
	price_l.text = UI.francs(ev.price)
	info_l.text = "Mise à prix. Le brocanteur en donnait %s." % UI.francs(_dealer)
	info_l.add_theme_color_override("font_color", UI.CREAM)
	Audio.knock()
	if _first:
		_first = false
		_hint("Le prix monte tout seul. Frappe quand un rival hésite, avant qu'il lâche !", 4.5)
	await get_tree().create_timer(1.0).timeout
	if not is_inside_tree(): return
	_timer = 0.0
	_running = true
	hammer_btn.disabled = false

## Un rival encore en lice lève sa palette : toute la salle tourne la tête vers lui.
func _raise_someone() -> void:
	var active: Array = []
	for b in _bidders:
		var f: Figure3D = salle.rivals.get(b.id)
		var l: Label = tags.get(b.id)
		if f and l and l.modulate.a > 0.9:
			active.append(b.id)
	if active.is_empty(): return
	active.erase(_leader)
	if active.is_empty(): return
	var id: String = active[randi() % active.size()]
	for k in salle.rivals:
		if k != id: salle.rivals[k].raise_paddle(false)
	salle.rivals[id].raise_paddle(true)
	salle.all_look(salle.rival_x(id))
	_leader = id
	Audio.paddle()

func _info_vs_dealer(price: int) -> void:
	if price > _dealer:
		info_l.text = "Déjà %s de mieux que le brocanteur." % UI.francs(price - _dealer)
		info_l.add_theme_color_override("font_color", UI.GOLD_LIGHT)

func _next_after(t: float) -> void:
	await get_tree().create_timer(t).timeout
	if not is_inside_tree(): return
	Game.adispatch({"type": "next_lot"})

func _sale_over(ev: Dictionary) -> void:
	for id in tags:
		tags[id].queue_free()
	tags.clear()
	create_tween().tween_property(inset_frame, "modulate:a", 0.0, 0.3)
	price_l.text = UI.francs(ev.total)
	info_l.text = "Recette du samedi%s. Tu as maintenant %s." % [(", achats %s" % UI.francs(ev.spent)) if int(ev.get("spent", 0)) > 0 else "", UI.francs(ev.money)]
	count_l.text = "Vente terminée"
	Audio.fanfare()
	hammer_btn.visible = false
	key_l.visible = false
	_buying = false
	if paddle_btn: paddle_btn.visible = false
	if going_l: going_l.text = ""
	if my_paddle: create_tween().tween_property(my_paddle, "position:y", 1100.0, 0.3)
	var back := UI.pill("Remonter au grenier", "primary", 28)
	back.pressed.connect(func(): main.open("atelier"))
	put(back, Vector2(0, 950))
	back.reset_size()
	back.position.x = 960 - back.size.x / 2
	Juice.enter(back, Vector2(0, 30), 0.4)

# --- Petits effets ---------------------------------------------------------------------------------

func _stamp(word: String, col: Color) -> void:
	var l := _ink(UI.text(word, 150 if word.length() < 10 else 104, col, "display"), 16)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.size = Vector2(1200, 200)
	l.pivot_offset = l.size / 2
	l.rotation = deg_to_rad(-6)
	put(l, Vector2(360, 420))
	l.scale = Vector2(2.2, 2.2)
	l.modulate.a = 0.0
	var tw := create_tween()
	tw.set_parallel()
	tw.tween_property(l, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "modulate:a", 1.0, 0.1)
	tw.chain().tween_interval(1.4)
	tw.chain().tween_property(l, "modulate:a", 0.0, 0.4)
	tw.chain().tween_callback(l.queue_free)
	Audio.stamp()

func _hint(t: String, dur: float) -> void:
	hint_l.text = t
	hint_l.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(hint_l, "modulate:a", 1.0, 0.3)
	tw.tween_interval(dur)
	tw.tween_property(hint_l, "modulate:a", 0.0, 0.5)

func _say_big(title: String, sub: String) -> void:
	_hint("%s\n%s" % [title, sub], 1.8)

## Sur le chevalet de la salle, la toile encore sale : du vernis jauni et de la suie.
func _dirty_canvas(seed_value: int, landscape: bool) -> Texture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_value
	n.frequency = 0.012
	n.fractal_octaves = 5
	var w := 320 if landscape else 240
	var h := 240 if landscape else 320
	var img := Image.create(w, h, false, Image.FORMAT_RGB8)
	var light := Color("a8834f")
	var dark := Color("4a3420")
	for y in h:
		for x in w:
			var v := n.get_noise_2d(x, y) * 0.5 + 0.5
			img.set_pixel(x, y, dark.lerp(light, clampf(v * 1.2 - 0.1, 0.0, 1.0)))
	return ImageTexture.create_from_image(img)

extends Control
## Le jeu v2 : UNE scène, la soirée de vente.
##  Haut : la dette de Vautrin (jauge), la série, le lot en cours.
##  Une ligne de consigne dit TOUJOURS quoi faire.
##  Centre : la toile en grand ; à gauche ses infos et les rivaux ; à droite les outils.
##  Bas : ENCHÉRIR (maintenir, bleu, à gauche) et PASSER (rouge, à droite).
## Toute la logique est dans core/night.gd ; ici on affiche et on anime.

const TOOL_INFO := {
	&"loupe": ["Loupe", "signature, craquelures"],
	&"uv": ["Lampe UV", "retouches, toile neuve"],
	&"radio": ["Radio", "dessin caché, pigments"],
}
const MODE := {&"normal": 0, &"loupe": 1, &"uv": 2, &"radio": 3}

var g: Night
var _holding := false
var _tick_acc := 0.0
var _tick_count := 0
var _view_mode: StringName = &"normal"
var _busy := false

# Nœuds
var _night_label: Label
var _debt_label: Label
var _debt_bar: ProgressBar
var _streak_label: Label
var _lot_label: Label
var _hint: Label
var _title: Label
var _artist: Label
var _estimate: Label
var _rivals_box: VBoxContainer
var _frame: PanelContainer
var _view: TextureRect
var _stamp: Label
var _price: Label
var _delta: Label
var _tools_box: VBoxContainer
var _tool_buttons := {}
var _bid: Button
var _pass: Button
var _overlay: PanelContainer
var _center_box: Control

func _ready() -> void:
	var bg := TextureRect.new()
	bg.texture = load("res://assets/art/bg_salle.jpg")
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	add_child(bg)
	var dim := ColorRect.new()
	dim.color = Color(Palette.BG, 0.72)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(dim)
	_build()
	var film_layer := CanvasLayer.new()
	film_layer.layer = 100
	add_child(film_layer)
	var film := ColorRect.new()
	film.set_anchors_preset(Control.PRESET_FULL_RECT)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/film.gdshader")
	film.material = mat
	film_layer.add_child(film)
	_show_title()

# --- Construction de l'écran -------------------------------------------------

func _build() -> void:
	var root := VBoxContainer.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)

	# Bandeau du haut
	var top := PanelContainer.new()
	var tsb := Palette.panel(Color(Palette.BURGUNDY, 0.92))
	tsb.set_content_margin_all(18)
	tsb.content_margin_left = 40
	tsb.content_margin_right = 40
	top.add_theme_stylebox_override("panel", tsb)
	root.add_child(top)
	var th := HBoxContainer.new()
	th.add_theme_constant_override("separation", 40)
	top.add_child(th)
	_night_label = Palette.title("Soirée 1", 44, Palette.CREAM)
	th.add_child(_night_label)
	var debt_box := VBoxContainer.new()
	debt_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	th.add_child(debt_box)
	_debt_label = Palette.label("", 26, Palette.CREAM)
	debt_box.add_child(_debt_label)
	_debt_bar = ProgressBar.new()
	_debt_bar.show_percentage = false
	_debt_bar.custom_minimum_size = Vector2(0, 22)
	var bg_sb := StyleBoxFlat.new(); bg_sb.bg_color = Color(Palette.BG, 0.8)
	var fill_sb := StyleBoxFlat.new(); fill_sb.bg_color = Palette.GOLD
	_debt_bar.add_theme_stylebox_override("background", bg_sb)
	_debt_bar.add_theme_stylebox_override("fill", fill_sb)
	debt_box.add_child(_debt_bar)
	_streak_label = Palette.title("", 40, Palette.GOLD)
	th.add_child(_streak_label)
	_lot_label = Palette.label("", 26, Palette.CREAM)
	th.add_child(_lot_label)

	# Consigne
	_hint = Palette.label("", 28, Palette.CREAM)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.custom_minimum_size.y = 64
	_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	root.add_child(_hint)

	# Centre : infos | toile | outils
	var mid := HBoxContainer.new()
	mid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid.alignment = BoxContainer.ALIGNMENT_CENTER
	mid.add_theme_constant_override("separation", 44)
	root.add_child(mid)
	_center_box = mid

	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 400
	left.add_theme_constant_override("separation", 10)
	mid.add_child(left)
	_title = Palette.title("", 40, Palette.CREAM)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.custom_minimum_size.x = 400
	left.add_child(_title)
	_artist = Palette.label("", 24, Palette.GOLD)
	left.add_child(_artist)
	left.add_child(Palette.label("Estimation du catalogue", 20, Palette.MUTED))
	_estimate = Palette.title("", 48, Palette.CREAM)
	left.add_child(_estimate)
	var gap := Control.new(); gap.custom_minimum_size.y = 16
	left.add_child(gap)
	_rivals_box = VBoxContainer.new()
	_rivals_box.add_theme_constant_override("separation", 6)
	left.add_child(_rivals_box)

	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 8)
	mid.add_child(center)
	_frame = PanelContainer.new()
	_frame.add_theme_stylebox_override("panel", Palette.gilded_frame())
	center.add_child(_frame)
	_view = TextureRect.new()
	_view.custom_minimum_size = Vector2(680, 560)
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/inspect.gdshader")
	_view.material = mat
	_frame.add_child(_view)
	_stamp = Palette.title("", 120, Palette.FAKE)
	_stamp.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stamp.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_stamp.set_anchors_preset(Control.PRESET_FULL_RECT)
	_stamp.add_theme_constant_override("outline_size", 18)
	_stamp.add_theme_color_override("font_outline_color", Palette.CREAM)
	_view.add_child(_stamp)
	var pr := HBoxContainer.new()
	pr.alignment = BoxContainer.ALIGNMENT_CENTER
	pr.add_theme_constant_override("separation", 30)
	center.add_child(pr)
	_price = Palette.title("", 64, Palette.CREAM)
	pr.add_child(_price)
	_delta = Palette.title("", 64, Palette.GOLD)
	pr.add_child(_delta)

	_tools_box = VBoxContainer.new()
	_tools_box.custom_minimum_size.x = 300
	_tools_box.add_theme_constant_override("separation", 14)
	mid.add_child(_tools_box)
	_tools_box.add_child(Palette.title("Examiner", 32, Palette.GOLD))
	for t in [&"loupe", &"uv", &"radio"]:
		var b := Palette.button("", Palette.BLUE, 22)
		b.custom_minimum_size = Vector2(300, 86)
		b.pressed.connect(_on_tool.bind(t))
		_tools_box.add_child(b)
		_tool_buttons[t] = b
	var eye := Palette.button("À l'œil nu", Palette.PANEL, 20)
	eye.custom_minimum_size = Vector2(300, 56)
	eye.pressed.connect(func(): _view_mode = &"normal"; _apply_view())
	_tools_box.add_child(eye)

	# Boutons du bas
	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size.y = 130
	bottom.add_theme_constant_override("separation", 0)
	root.add_child(bottom)
	var pl := Control.new(); pl.custom_minimum_size.x = 60
	bottom.add_child(pl)
	_bid = Palette.button("", Palette.BLUE, 30)
	_bid.custom_minimum_size = Vector2(560, 100)
	_bid.button_down.connect(_on_bid_down)
	_bid.button_up.connect(_on_bid_up)
	bottom.add_child(_bid)
	var sp := Control.new(); sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(sp)
	_pass = Palette.button("", Palette.RED, 30)
	_pass.custom_minimum_size = Vector2(420, 100)
	_pass.pressed.connect(_on_pass_or_next)
	bottom.add_child(_pass)
	var pr2 := Control.new(); pr2.custom_minimum_size.x = 60
	bottom.add_child(pr2)

	_overlay = PanelContainer.new()
	_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_overlay.add_theme_stylebox_override("panel", Palette.panel(Color(Palette.BG, 0.9)))
	_overlay.visible = false
	add_child(_overlay)

# --- Écrans par-dessus : titre, boutique, faillite ---------------------------

func _overlay_show(build: Callable) -> void:
	for c in _overlay.get_children(): c.queue_free()
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 26)
	_overlay.add_child(v)
	build.call(v)
	_overlay.visible = true
	_overlay.modulate.a = 0
	create_tween().tween_property(_overlay, "modulate:a", 1.0, 0.3)

func _centered(n: Control) -> Control:
	n.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if n is Label: n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return n

func _show_title() -> void:
	_overlay_show(func(v: VBoxContainer):
		(_overlay.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(Palette.BG, 0.35)
		v.add_child(_centered(Palette.title("La Salle des Ventes", 130, Palette.CREAM)))
		v.add_child(_centered(Palette.label("PARIS, 1958  ·  REPÈRE LES FAUX  ·  PAIE VAUTRIN", 30, Palette.GOLD)))
		var rules := Palette.label("Des toiles passent aux enchères. Certaines sont fausses.\nExamine-les, enchéris sur les vraies, laisse les fausses aux autres.\nÀ la fin de la soirée, Vautrin veut son argent.", 26, Palette.CREAM)
		v.add_child(_centered(rules))
		var b := Palette.button("Commencer", Palette.BLUE, 32)
		b.custom_minimum_size = Vector2(420, 96)
		b.pressed.connect(func(): _new_game())
		v.add_child(_centered(b)))

func _new_game() -> void:
	g = Night.new(Game.db, randi())
	(_overlay.get_theme_stylebox("panel") as StyleBoxFlat).bg_color = Color(Palette.BG, 0.9)
	var tw := create_tween()
	tw.tween_property(_overlay, "modulate:a", 0.0, 0.3)
	tw.tween_callback(func(): _overlay.visible = false)
	_show_lot()

func _show_shop() -> void:
	_overlay_show(func(v: VBoxContainer):
		v.add_child(_centered(Palette.title("Vautrin est payé.", 72, Palette.CREAM)))
		v.add_child(_centered(Palette.label("Il reviendra demain pour %s. Choisis un atout pour la soirée %d." % [Fx.francs(_next_debt()), g.night + 1], 28, Palette.GOLD)))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 30)
		v.add_child(row)
		for i in g.shop_offer.size():
			var p: Dictionary = Perks.ALL[g.shop_offer[i]]
			var card := Button.new()
			card.custom_minimum_size = Vector2(380, 300)
			var sb := Palette.gilded_frame()
			card.add_theme_stylebox_override("normal", sb)
			var sbh := sb.duplicate(); sbh.bg_color = Color("fff6dc")
			card.add_theme_stylebox_override("hover", sbh)
			var cv := VBoxContainer.new()
			cv.set_anchors_preset(Control.PRESET_FULL_RECT)
			cv.offset_left = 30; cv.offset_right = -30; cv.offset_top = 40
			cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
			card.add_child(cv)
			var t := Palette.title(p.name, 34, Palette.BURGUNDY); t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			t.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cv.add_child(t)
			var d := Palette.label(p.desc, 24, Palette.BG); d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			d.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cv.add_child(d)
			card.pressed.connect(func():
				Audio.stamp()
				g.apply({"type": "pick", "index": i})
				_overlay.visible = false
				_show_lot())
			row.add_child(card))

func _next_debt() -> int:
	return int(round(Night.FIRST_DEBT * pow(Night.DEBT_GROWTH, g.night) / 100.0)) * 100

func _show_game_over() -> void:
	_overlay_show(func(v: VBoxContainer):
		v.add_child(_centered(Palette.title("Faillite.", 110, Palette.FAKE)))
		v.add_child(_centered(Palette.label("Vautrin voulait %s. Tu n'avais que %s." % [Fx.francs(g.debt), Fx.francs(g.money)], 30, Palette.CREAM)))
		v.add_child(_centered(Palette.label("Soirées tenues : %d   ·   Faux démasqués : %d   ·   Faux achetés : %d   ·   Bonnes affaires : %d" % [g.night - 1, g.fakes_spotted, g.fakes_bought, g.deals], 24, Palette.GOLD)))
		var b := Palette.button("Rejouer", Palette.BLUE, 32)
		b.custom_minimum_size = Vector2(380, 96)
		b.pressed.connect(func(): _new_game())
		v.add_child(_centered(b)))

# --- Affichage d'un lot -------------------------------------------------------

func _show_lot() -> void:
	var l := g.lot()
	_view_mode = &"normal"
	_view.texture = l.painting.image
	_stamp.text = ""
	_delta.text = ""
	_price.text = ""
	_title.text = l.painting.title
	_artist.text = "%s, %d" % [l.painting.artist.display_name, l.painting.year]
	_estimate.text = Fx.francs(l.estimate)
	for c in _rivals_box.get_children(): c.queue_free()
	_apply_view()
	_refresh()
	# Entrée de la toile : elle glisse depuis la droite.
	_frame.pivot_offset = _frame.size / 2
	_frame.modulate.a = 0
	_frame.position.x += 200
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_frame, "modulate:a", 1.0, 0.25)
	tw.tween_property(_frame, "position:x", _frame.position.x - 200, 0.35)

func _refresh() -> void:
	if g == null: return
	_night_label.text = "Soirée %d" % g.night
	_debt_label.text = "Vautrin veut %s ce soir  ·  tu as %s" % [Fx.francs(g.debt), Fx.francs(g.money)]
	_debt_bar.max_value = g.debt
	_debt_bar.value = mini(g.money, g.debt)
	(_debt_bar.get_theme_stylebox("fill") as StyleBoxFlat).bg_color = Color("6fbf73") if g.money >= g.debt else Palette.GOLD
	_streak_label.text = "Série ×%s" % str(snappedf(g.multiplier(), 0.01)) if g.streak > 0 else ""
	_lot_label.text = "Lot %d / %d" % [mini(g.index + 1, g.lots.size()), g.lots.size()]
	var l := g.lot()
	for t in _tool_buttons:
		var b: Button = _tool_buttons[t]
		var n: int = g.charges.get(t, 0)
		var used := l != null and l.used_tool(t)
		b.text = "%s  ×%d\n%s" % [TOOL_INFO[t][0], n, TOOL_INFO[t][1]] if not used else "%s  (vu)\n%s" % [TOOL_INFO[t][0], TOOL_INFO[t][1]]
		b.disabled = g.phase != Night.Phase.EXAMINE and not used or (not used and n <= 0)
	match g.phase:
		Night.Phase.EXAMINE:
			if g.night == 1 and g.index == 0 and l.inspected_tools.is_empty():
				_hint.text = "① Examine la toile avec un outil à droite. Un faux ne se voit jamais à l'œil nu."
			elif g.night == 1 and g.index == 0:
				_hint.text = "② Rien de suspect ? MAINTIENS « Enchérir » : le prix monte, les rivaux lâchent. Relâche si c'est trop cher."
			else:
				_hint.text = "Examine, puis maintiens ENCHÉRIR… ou passe ton tour."
			_bid.text = "ENCHÉRIR  (maintenir)"
			_bid.disabled = false
			_pass.text = "PASSER"
		Night.Phase.BIDDING:
			_hint.text = "Garde le doigt appuyé… Relâche pour abandonner."
			_bid.text = "J'ENCHÉRIS…"
			_pass.text = "PASSER"
		Night.Phase.VERDICT:
			_bid.text = "—"
			_bid.disabled = true
			_pass.text = "LOT SUIVANT  →" if g.index + 1 < g.lots.size() else "FIN DE SOIRÉE  →"

func _apply_view() -> void:
	var l := g.lot()
	if l == null: return
	var mat: ShaderMaterial = _view.material
	mat.set_shader_parameter("mode", MODE[_view_mode])
	for d in [&"signature", &"craquelures", &"toile_neuve", &"retouche", &"dessin_dessous", &"pigment"]:
		mat.set_shader_parameter("d_" + String(d), l.defects.has(d) and l.used_tool(Defects.tool_for(d)))
	var r := RandomNumberGenerator.new()
	r.seed = l.uid * 7919
	mat.set_shader_parameter("spot", Vector2(r.randf_range(0.25, 0.75), r.randf_range(0.25, 0.7)))
	var others := Game.db.paintings.values().filter(func(p): return p != l.painting and p.image != null)
	if not others.is_empty():
		mat.set_shader_parameter("ghost", others[l.uid % others.size()].image)

# --- Entrées ------------------------------------------------------------------

func _on_tool(t: StringName) -> void:
	if g == null or _busy: return
	var l := g.lot()
	if l.used_tool(t):
		_view_mode = t
		_apply_view()
		return
	if g.phase != Night.Phase.EXAMINE: return
	var ev := g.apply({"type": "examine", "tool": t})
	if ev[0].type == "rejected":
		Fx.shake(_tool_buttons[t], 4)
		return
	_view_mode = t
	_apply_view()
	Audio.paddle()
	Fx.flash(_view)
	for e in ev:
		match e.type:
			"suspect":
				await get_tree().create_timer(0.25).timeout
				_stamp_text("SUSPECT", Palette.FAKE)
				_hint.text = e.text
				Audio.stamp()
				Fx.hitstop(get_tree(), 70)
				Fx.shake(_frame, 8)
				_refresh()
				_hint.text = e.text
				return
			"flair":
				Fx.shake(_frame, 5)
	_refresh()
	if not ev.any(func(e): return e.type == "suspect"):
		_hint.text = "%s : rien d'anormal. Une autre vérification, ou on enchérit ?" % TOOL_INFO[t][0]

func _on_bid_down() -> void:
	if g == null or _busy or g.phase != Night.Phase.EXAMINE: return
	var ev := g.apply({"type": "start_bid"})
	if ev[0].type == "rejected":
		_hint.text = "Pas assez d'argent : il faut au moins %s pour ouvrir." % Fx.francs(ev[0].needed)
		Fx.shake(_bid, 6)
		return
	_holding = true
	_tick_acc = 0
	_tick_count = 0
	_price.text = Fx.francs(g.price)
	for c in _rivals_box.get_children(): c.queue_free()
	_rivals_box.add_child(Palette.label("Face à toi :", 20, Palette.MUTED))
	for r in g.rivals:
		var lab := Palette.label("✋ " + Game.db.rivals[r].display_name, 26, Palette.CREAM)
		lab.name = String(r)
		_rivals_box.add_child(lab)
	_refresh()

func _on_bid_up() -> void:
	if not _holding: return
	_holding = false
	if g.phase == Night.Phase.BIDDING:
		_play(g.apply({"type": "release"}))

func _process(delta: float) -> void:
	if not _holding or g == null or g.phase != Night.Phase.BIDDING: return
	_tick_acc += delta
	var interval := maxf(0.07, 0.22 - _tick_count * 0.006)   # le prix accélère
	if _tick_acc >= interval:
		_tick_acc = 0
		_tick_count += 1
		_play(g.apply({"type": "tick"}))

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.keycode == KEY_SPACE and not e.echo:
		if e.pressed: _on_bid_down()
		else: _on_bid_up()

func _on_pass_or_next() -> void:
	if g == null or _busy: return
	if g.phase == Night.Phase.EXAMINE:
		_play(g.apply({"type": "pass"}))
	elif g.phase == Night.Phase.VERDICT:
		var ev := g.apply({"type": "next"})
		match g.phase:
			Night.Phase.EXAMINE: _show_lot()
			Night.Phase.SHOP:
				Audio.fanfare()
				_show_shop()
			Night.Phase.GAME_OVER:
				Audio.hammer()
				_show_game_over()

# --- Animation des événements -------------------------------------------------

func _play(ev: Array[Dictionary]) -> void:
	for e in ev:
		match e.type:
			"price":
				_price.text = Fx.francs(e.price)
				Audio.note(mini(_tick_count / 2, 14))
				_price.pivot_offset = _price.size / 2
				_price.scale = Vector2(1.08, 1.08)
				create_tween().tween_property(_price, "scale", Vector2.ONE, 0.08)
			"rival_out":
				Audio.paddle()
				var lab: Label = _rivals_box.get_node_or_null(String(e.rival))
				if lab:
					lab.text = "✗ " + Game.db.rivals[e.rival].display_name + " lâche"
					lab.add_theme_color_override("font_color", Palette.MUTED)
					Fx.shake(lab, 6)
			"won":
				_holding = false
				Audio.hammer()
				Fx.hitstop(get_tree(), 90)
				Fx.shake(self, 8)
				_hint.text = "Adjugé pour %s ! L'expert regarde…" % Fx.francs(e.price)
			"lost":
				Audio.hammer()
				var who: String = Game.db.rivals[e.rival].display_name if e.rival != &"" else "personne"
				_hint.text = "Adjugé à %s pour %s." % [who, Fx.francs(e.price)]
			"insured":
				_hint.text = "L'assurance rembourse ce faux."
			"verdict":
				await _verdict(e)
	_refresh()

func _verdict(e: Dictionary) -> void:
	_busy = true
	_view_mode = &"normal"
	_apply_view()
	await get_tree().create_timer(0.5).timeout
	var fake: bool = e.fake
	_stamp_text("FAUX" if fake else "VRAI", Palette.FAKE if fake else Palette.REAL)
	Audio.stamp()
	Fx.shake(_frame, 10 if fake else 4)
	var msg := ""
	match e.outcome:
		"evite": msg = "Bien vu ! C'était un faux. Bonus d'expert."
		"evite_par_chance": msg = "C'était un faux… tu l'as évité sans le savoir."
		"rate": msg = "C'était un vrai. Il valait %s." % Fx.francs(e.value)
		"rival_piege": msg = "C'était un faux : le rival s'est fait avoir."
		"achete_faux": msg = "Tu as acheté un faux. Il ne vaut rien."
		"bonne_affaire": msg = "Bonne affaire ! Revendu à ta clientèle."
		"trop_cher": msg = "Vrai, mais payé trop cher."
	_hint.text = msg
	if e.delta != 0:
		_delta.add_theme_color_override("font_color", Color("8fd49a") if e.delta > 0 else Color("ff6b5e"))
		Fx.roll_label(_delta, 0, e.delta, 0.5, func(x): return ("+" if x >= 0 else "") + Fx.francs(x))
		if e.delta > 0:
			Fx.confetti(self, _delta.global_position + Vector2(100, 30), 16 + 4 * g.streak)
			Audio.fanfare()
	await get_tree().create_timer(0.6).timeout
	_busy = false
	_refresh()

func _stamp_text(t: String, c: Color) -> void:
	_stamp.text = t
	_stamp.add_theme_color_override("font_color", c)
	_stamp.pivot_offset = _stamp.size / 2
	_stamp.rotation = -0.18
	_stamp.scale = Vector2(2.4, 2.4)
	_stamp.modulate.a = 0
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_stamp, "scale", Vector2.ONE, 0.18)
	tw.tween_property(_stamp, "modulate:a", 0.92, 0.1)

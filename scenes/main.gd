extends Control
## Le gabarit commun aux 6 jours (recherche UI) :
##  - colonne fixe à gauche : dette, échéance, argent, jour, demande, vitesse ;
##  - barre en haut : jetons d'outils et cadres ;
##  - centre : l'écran du jour (seule partie qui change) ;
##  - en bas : bouton bleu à gauche (avancer), bouton rouge à droite (refuser / relancer).
## Il gère aussi l'écran titre et les transitions entre les jours.

const SCREENS := {
	RunState.Day.CATALOGUE: preload("res://scenes/screens/catalogue_screen.gd"),
	RunState.Day.INSPECTION: preload("res://scenes/screens/inspection_screen.gd"),
	RunState.Day.AUCTION: preload("res://scenes/screens/auction_screen.gd"),
	RunState.Day.APPRAISAL: preload("res://scenes/screens/appraisal_screen.gd"),
	RunState.Day.GALLERY: preload("res://scenes/screens/gallery_screen.gd"),
	RunState.Day.SUNDAY: preload("res://scenes/screens/sunday_screen.gd"),
	RunState.Day.BANKRUPT: preload("res://scenes/screens/bankrupt_screen.gd"),
}

var screen: BaseScreen
var _shown_day := -1
var _side: Dictionary = {}
var _top: HBoxContainer
var _center: Control
var _blue: Button
var _red: Button
var _fade: ColorRect
var _title: Control
var _busy := false
var _bg: TextureRect
var _bg_dim: ColorRect

func _ready() -> void:
	var bg := ColorRect.new()
	bg.color = Palette.BG
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	# Décor de l'écran du jour, voilé pour que l'interface reste lisible.
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_bg_dim = ColorRect.new()
	_bg_dim.color = Color(Palette.BG, 0.8)
	_bg_dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg_dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg_dim)
	_build_frame()
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.modulate.a = 0
	add_child(_fade)
	# Post-traitement film 1958 (grain, vignette, teinte) par-dessus tout.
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
	_set_background("res://assets/art/bg_salle.jpg", 0.25)
	_show_title()

func _set_background(path: String, dim: float) -> void:
	_bg.texture = load(path) if path != "" and ResourceLoader.exists(path) else null
	create_tween().tween_property(_bg_dim, "color:a", dim, 0.4)

# --- Gabarit ----------------------------------------------------------------

var _frame: Control

func _build_frame() -> void:
	var root := HBoxContainer.new()
	_frame = root
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_theme_constant_override("separation", 0)
	add_child(root)
	var side := PanelContainer.new()
	side.custom_minimum_size = Vector2(340, 0)
	side.add_theme_stylebox_override("panel", Palette.panel(Color(Palette.BG, 0.88)))
	root.add_child(side)
	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 14)
	side.add_child(sv)
	sv.add_child(Palette.title("La Salle\ndes Ventes", 34, Palette.GOLD))
	for key in ["debt", "due", "money", "day", "demand", "rep"]:
		var cap := Palette.label({"debt": "Traite de dimanche", "due": "Échéance", "money": "Argent",
			"day": "Jour", "demand": "Demande du vendredi", "rep": "Réputation"}[key], 16, Palette.MUTED)
		sv.add_child(cap)
		var val := Palette.label("", 28 if key in ["debt", "money"] else 22)
		sv.add_child(val)
		_side[key] = val
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sv.add_child(spacer)
	var speed := Palette.button("Vitesse ×1", Palette.PANEL, 18)
	speed.custom_minimum_size = Vector2(0, 48)
	speed.pressed.connect(func():
		Game.speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}[Game.speed]
		speed.text = "Vitesse ×%d" % int(Game.speed))
	sv.add_child(speed)

	var main := VBoxContainer.new()
	main.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main.add_theme_constant_override("separation", 0)
	root.add_child(main)
	var top_panel := PanelContainer.new()
	top_panel.custom_minimum_size = Vector2(0, 76)
	top_panel.add_theme_stylebox_override("panel", Palette.panel(Color(Palette.BURGUNDY, 0.85)))
	main.add_child(top_panel)
	_top = HBoxContainer.new()
	_top.add_theme_constant_override("separation", 18)
	top_panel.add_child(_top)
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	for m in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + m, 36)
	main.add_child(margin)
	_center = Control.new()
	margin.add_child(_center)
	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 110)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 0)
	main.add_child(bottom)
	var pad_l := Control.new(); pad_l.custom_minimum_size.x = 36
	bottom.add_child(pad_l)
	_blue = Palette.button("", Palette.BLUE)
	_blue.pressed.connect(func(): if screen and not _busy: Fx.squash(_blue, 0.08); screen.on_primary())
	bottom.add_child(_blue)
	var mid := Control.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(mid)
	_red = Palette.button("", Palette.RED)
	_red.pressed.connect(func(): if screen and not _busy: Fx.squash(_red, 0.08); screen.on_secondary())
	bottom.add_child(_red)
	var pad_r := Control.new(); pad_r.custom_minimum_size.x = 36
	bottom.add_child(pad_r)

func _refresh_frame() -> void:
	var s := Game.state
	if s == null:
		return
	_side.debt.text = Fx.francs(Economy.due(s, Game.bal))
	_side.due.text = "Dimanche, semaine %d" % s.week
	_side.money.text = Fx.francs(s.money)
	_side.money.add_theme_color_override("font_color", Palette.CREAM if s.money >= Economy.due(s, Game.bal) else Palette.FAKE)
	_side.day.text = RunState.DAY_NAMES[s.day]
	_side.demand.text = String(s.demand_tag).replace("_", " ").capitalize()
	_side.rep.text = str(s.reputation)
	for c in _top.get_children():
		c.queue_free()
	for t in Defects.TOOLS:
		var owned := s.tools.has(t)
		_top.add_child(Palette.label(("● " if owned else "○ ") + {&"loupe": "Loupe", &"uv": "Lampe UV", &"radio": "Radio"}[t], 20, Palette.GOLD if owned else Palette.MUTED))
	_top.add_child(Palette.label("   Cadres : %d   ·   Réserve : %d toile(s)" % [s.frames, s.collection.size()], 20, Palette.CREAM))
	if screen:
		_blue.text = screen.primary_text()
		_blue.visible = _blue.text != ""
		_blue.disabled = not screen.primary_enabled()
		_red.text = screen.secondary_text()
		_red.visible = _red.text != ""

# --- Écrans -----------------------------------------------------------------

func _show_title() -> void:
	_frame.visible = false
	_title = PanelContainer.new()
	_title.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title.add_theme_stylebox_override("panel", Palette.panel(Color(Palette.BG, 0.0)))
	add_child(_title)
	move_child(_title, _fade.get_index())
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 24)
	_title.add_child(v)
	var t := Palette.title("La Salle des Ventes", 120, Palette.CREAM)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var sub := Palette.label("PARIS, 1958  ·  REPÈRE LES FAUX  ·  PAIE VAUTRIN", 28, Palette.GOLD)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	var start := Palette.button("Nouvelle partie", Palette.BLUE)
	start.pressed.connect(func(): Game.new_run(); _close_title())
	row.add_child(start)
	if Game.has_save():
		var cont := Palette.button("Continuer", Palette.PANEL.lightened(0.1))
		cont.pressed.connect(func(): if Game.load_save(): _close_title())
		row.add_child(cont)

func _close_title() -> void:
	await _transition(func():
		_title.queue_free()
		_title = null
		_frame.visible = true
		_shown_day = -1
		_show_day())

func _show_day() -> void:
	var s := Game.state
	if screen:
		screen.queue_free()
	screen = SCREENS[s.day].new()
	screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	_center.add_child(screen)
	screen.request.connect(_on_request)
	screen.buttons_changed.connect(_refresh_frame)
	if screen.has_signal("restart"):
		screen.restart.connect(func(): Game.new_run(); _transition(func(): _shown_day = -1; _show_day()))
	_shown_day = s.day
	_set_background(screen.background(), screen.background_dim())
	screen.build()
	_refresh_frame()

## Les actions arrivent ici. Pendant qu'une animation joue, les suivantes attendent
## leur tour (jamais perdues), puis sont envoyées au cerveau dans l'ordre.
var _queue: Array[Dictionary] = []

func _on_request(action: Dictionary) -> void:
	_queue.append(action)
	if _busy:
		while _busy:
			await get_tree().process_frame
		return
	_busy = true
	while not _queue.is_empty():
		var a: Dictionary = _queue.pop_front()
		if Game.state.day != _shown_day:
			_queue.clear()
			break
		var ev := Game.dispatch(a)
		_refresh_frame()
		await screen.play(ev)
	if Game.state.day != _shown_day:
		await _transition(_show_day)
	_busy = false
	_refresh_frame()

## Transition provisoire : fondu au noir. À remplacer par rideau, journal, pluie (section 4).
func _transition(between: Callable) -> void:
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.35 / Game.speed)
	await tw.finished
	between.call()
	var tw2 := create_tween()
	tw2.tween_property(_fade, "modulate:a", 0.0, 0.45 / Game.speed)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if screen:
		screen.active = true

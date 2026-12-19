extends Control
## Le gabarit commun aux 7 jours :
##  - en haut, le bandeau Art déco (agenda de la semaine, argent contre traite, outils) ;
##  - au centre, l'écran du jour, posé sur le décor vivant du lieu où l'on est ;
##  - en bas, l'action secondaire en creux à gauche, l'action principale dorée à droite.
## Entre deux jours, on traverse Paris sur le plan (ParisMap). Échap = pause.

const SCREENS := {
	RunState.Day.CATALOGUE: preload("res://scenes/screens/catalogue_screen.gd"),
	RunState.Day.INSPECTION: preload("res://scenes/screens/inspection_screen.gd"),
	RunState.Day.AUCTION: preload("res://scenes/screens/auction_screen.gd"),
	RunState.Day.APPRAISAL: preload("res://scenes/screens/appraisal_screen.gd"),
	RunState.Day.GALLERY: preload("res://scenes/screens/gallery_screen.gd"),
	RunState.Day.SATURDAY: preload("res://scenes/screens/puces_screen.gd"),
	RunState.Day.SUNDAY: preload("res://scenes/screens/sunday_screen.gd"),
	RunState.Day.BANKRUPT: preload("res://scenes/screens/bankrupt_screen.gd"),
}

## Où se passe chaque jour (décor vivant et plan de Paris).
const PLACE_OF_DAY := {
	RunState.Day.CATALOGUE: &"galerie", RunState.Day.INSPECTION: &"atelier",
	RunState.Day.AUCTION: &"drouot", RunState.Day.APPRAISAL: &"atelier",
	RunState.Day.GALLERY: &"galerie", RunState.Day.SATURDAY: &"puces",
	RunState.Day.SUNDAY: &"vautrin", RunState.Day.BANKRUPT: &"vautrin",
}

var screen: BaseScreen
var _shown_day := -1
var _hud: Hud
var _map: ParisMap
var _pause: PauseMenu
var _place: StringName = &"drouot"
var _center: Control
var _blue: Button
var _red: Button
var _fade: ColorRect
var _title: Control
var _busy := false
var _bg: TextureRect
var _bg_dim: ColorRect
## Le décor vivant (salle des ventes animée en code), derrière toute l'interface.
var _decor: Node2D
const DECOR := "decor"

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
	_decor = preload("res://scenes/decor/salle_vivante.gd").new()
	_decor.with_film = false          # main.gd a déjà son grain de film
	_decor.parallax_strength = 0.35   # discret derrière l'interface
	_decor.stage_dx = 150.0           # estrade dégagée des panneaux
	add_child(_decor)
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
	_map = ParisMap.new()
	_map.visible = false
	add_child(_map)
	_pause = PauseMenu.new()
	_pause.to_title.connect(_back_to_title)
	add_child(_pause)
	_set_background(DECOR, 0.25)
	_show_title()

## DECOR = la salle vivante ; sinon un chemin d'image (aucun écran n'en utilise pour l'instant).
func _set_background(path: String, dim: float) -> void:
	_decor.visible = path == DECOR
	_bg.texture = load(path) if path != DECOR and path != "" and ResourceLoader.exists(path) else null
	create_tween().tween_property(_bg_dim, "color:a", dim, 0.4)

# --- Gabarit ----------------------------------------------------------------

var _frame: Control

func _build_frame() -> void:
	var main := VBoxContainer.new()
	_frame = main
	main.set_anchors_preset(Control.PRESET_FULL_RECT)
	main.add_theme_constant_override("separation", 0)
	add_child(main)
	_hud = Hud.new()
	_hud.pause_pressed.connect(func(): _pause.open())
	main.add_child(_hud)
	var margin := MarginContainer.new()
	margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 36)
	margin.add_theme_constant_override("margin_bottom", 12)
	main.add_child(margin)
	_center = Control.new()
	margin.add_child(_center)
	var bottom := HBoxContainer.new()
	bottom.custom_minimum_size = Vector2(0, 118)
	bottom.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom.add_theme_constant_override("separation", 0)
	main.add_child(bottom)
	var pad_l := Control.new(); pad_l.custom_minimum_size.x = 72
	bottom.add_child(pad_l)
	# Action secondaire (refuser, laisser filer) en creux, à gauche.
	_red = Palette.button("", Palette.RED, 24)
	_red.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_red.pressed.connect(func(): if screen and not _busy: Fx.squash(_red, 0.08); screen.on_secondary())
	bottom.add_child(_red)
	var mid := Control.new()
	mid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bottom.add_child(mid)
	# Action principale (avancer, enchérir) dorée, à droite : là où va le regard.
	_blue = Palette.button("", Palette.BLUE, 28)
	_blue.custom_minimum_size = Vector2(380, 80)
	_blue.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_blue.pressed.connect(func(): if screen and not _busy: Fx.squash(_blue, 0.08); screen.on_primary())
	bottom.add_child(_blue)
	var pad_r := Control.new(); pad_r.custom_minimum_size.x = 72
	bottom.add_child(pad_r)

func _refresh_frame() -> void:
	var s := Game.state
	if s == null:
		return
	_hud.refresh()
	if screen:
		_blue.text = screen.primary_text()
		_blue.visible = _blue.text != ""
		_blue.disabled = not screen.primary_enabled()
		_red.text = screen.secondary_text()
		_red.visible = _red.text != ""

func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and _title == null and not _pause.visible:
		_pause.open()
		get_viewport().set_input_as_handled()

## Retour à l'écran titre depuis la pause (la partie est déjà sauvegardée).
func _back_to_title() -> void:
	_queue.clear()
	await _transition(func():
		if screen:
			screen.queue_free()
			screen = null
		_set_background(DECOR, 0.25)
		_decor.set_place(&"drouot")
		_decor.auto_bids = true
		_show_title(), false)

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
	var sub := Palette.title("Paris, 1958. Repère les faux. Paie Vautrin.", 32, Palette.GOLD)
	sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(sub)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	var start := Palette.button("Nouvelle partie", Palette.BLUE)
	start.custom_minimum_size = Vector2(380, 80)
	start.pressed.connect(func(): Game.new_run(); _close_title())
	row.add_child(start)
	if Game.has_save():
		var cont := Palette.button("Continuer", Palette.RED)
		cont.custom_minimum_size = Vector2(380, 80)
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
	screen.decor = _decor
	_decor.auto_bids = false          # pendant la partie, c'est le jeu qui anime la salle
	screen.request.connect(_on_request)
	screen.buttons_changed.connect(_refresh_frame)
	if screen.has_signal("restart"):
		screen.restart.connect(func(): Game.new_run(); _transition(func(): _shown_day = -1; _show_day()))
	_shown_day = s.day
	_set_background(screen.background(), screen.background_dim())
	_place = PLACE_OF_DAY.get(s.day, &"drouot")
	_decor.set_place(_place)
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

## Entre deux jours : on traverse Paris sur le plan, du lieu d'hier au lieu d'aujourd'hui.
## `travel` = false pour un simple fondu (retour au titre).
func _transition(between: Callable, travel := true) -> void:
	if screen:
		screen.active = false
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	var tw := create_tween()
	tw.tween_property(_fade, "modulate:a", 1.0, 0.3 / Game.speed)
	await tw.finished
	var from_place := _place if _title == null else &"galerie"
	between.call()
	if travel and Game.state != null and _title == null:
		var to_place: StringName = PLACE_OF_DAY.get(Game.state.day, &"drouot")
		if to_place != from_place or Game.state.day == RunState.Day.CATALOGUE:
			move_child(_map, _fade.get_index())
			_map.visible = true
			_map.travel(from_place, to_place, RunState.DAY_NAMES[Game.state.day], Game.speed)
			var tw_in := create_tween()
			tw_in.tween_property(_fade, "modulate:a", 0.0, 0.25 / Game.speed)
			await _map.arrived
			var tw_out := create_tween()
			tw_out.tween_property(_fade, "modulate:a", 1.0, 0.25 / Game.speed)
			await tw_out.finished
			_map.visible = false
	var tw2 := create_tween()
	tw2.tween_property(_fade, "modulate:a", 0.0, 0.45 / Game.speed)
	await tw2.finished
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if screen:
		screen.active = true

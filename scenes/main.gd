extends Control
## La scène unique du jeu. Une promenade dans le Paris de 1958 : chaque temps de la semaine
## a son lieu peint, et la caméra glisse d'un lieu au suivant (travelling, passable d'un clic).
## Par-dessus : la lumière, le HUD-objets (billet, pièce, semaines).
## Toutes les modifications de la partie passent par Game.dispatch().

const VIEWS := {
	"title": preload("res://scenes/phases/title_view.gd"),
	"expo": preload("res://scenes/phases/expo_view.gd"),
	"vente": preload("res://scenes/phases/sale_view.gd"),
	"vernissage": preload("res://scenes/phases/vernissage_view.gd"),
	"dimanche": preload("res://scenes/phases/sunday_view.gd"),
	"cafe": preload("res://scenes/phases/cafe_view.gd"),
	"fin": preload("res://scenes/phases/end_view.gd"),
}

## Les lieux, de gauche à droite dans l'ordre de la semaine. Le décor peint est optionnel :
## sans lui, la salle sombre par défaut sert de fond provisoire.
const PLACES := {
	"title": {"art": "", "name": "", "sub": ""},
	"expo": {"art": "res://assets/art/places/drouot_expo.jpg", "name": "Hôtel Drouot", "sub": "Exposition publique, lundi et mardi"},
	"vente": {"art": "res://assets/art/places/drouot_vente.jpg", "name": "Hôtel Drouot", "sub": "Salle 7, la vente du mercredi"},
	"vernissage": {"art": "res://assets/art/places/galerie.jpg", "name": "La galerie", "sub": "Rue de Seine, vendredi soir"},
	"dimanche": {"art": "res://assets/art/places/bureau_vautrin.jpg", "name": "Chez Vautrin", "sub": "Dimanche, l'heure de la traite"},
	"cafe": {"art": "res://assets/art/places/cafe.jpg", "name": "Le Café des Arts", "sub": "Saint-Germain-des-Prés"},
	"fin": {"art": "", "name": "", "sub": ""},
}
const DEFAULT_ART := "res://assets/art/bg_salle.jpg"
const TRAVEL := 0.85

var slide: Control
var shade: ColorRect
var stage: Control
var hud: Hud
var overlay: Control
var view: PhaseView
var view_name := ""
## Calque des fenêtres par-dessus tout (collection, atelier) : au-dessus de la lumière.
var popups: CanvasLayer
## Les boutons du temps en cours, posés au-dessus de l'ombre pour rester lisibles.
var actions: Control
var _bar: Control
var busy := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stage = Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	stage.clip_contents = true
	add_child(stage)
	shade = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/shade.gdshader")
	shade.material = m
	add_child(shade)
	actions = Control.new()
	actions.set_anchors_preset(Control.PRESET_FULL_RECT)
	actions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(actions)
	hud = Hud.new()
	add_child(hud)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
	popups = CanvasLayer.new()
	popups.layer = 5
	add_child(popups)
	var film := CanvasLayer.new()
	film.layer = 10
	add_child(film)
	var grain := ColorRect.new()
	grain.set_anchors_preset(Control.PRESET_FULL_RECT)
	grain.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var fm := ShaderMaterial.new()
	fm.shader = preload("res://shaders/film.gdshader")
	fm.set_shader_parameter("grain", 0.05)
	fm.set_shader_parameter("vignette", 0.55)
	grain.material = fm
	film.add_child(grain)
	Events.game_event.connect(_on_event)
	open("title", false)

func _on_event(ev: Dictionary) -> void:
	if view:
		view.on_event(ev)
	hud.refresh(Game.state)

## Ouvre le temps qui correspond à l'état de la partie.
func advance() -> void:
	open(Game.state.phase)

func open(name: String, transition := true) -> void:
	if busy:
		return
	busy = true
	var old_slide := slide
	var travel: bool = transition and old_slide != null and PLACES[name].name != "" and view_name != "title"
	if transition and old_slide and not travel:
		await _curtain(true)
	view_name = name
	slide = _make_slide(name)
	stage.add_child(slide)
	view = VIEWS[name].new()
	view.main = self
	# Les boutons de l'ancien temps s'effacent ; ceux du nouveau vont au-dessus de l'ombre.
	if _bar:
		var old_bar := _bar
		var tw_bar := old_bar.create_tween()
		tw_bar.tween_property(old_bar, "modulate:a", 0.0, 0.2)
		tw_bar.tween_callback(old_bar.queue_free)
	_bar = Control.new()
	_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	actions.add_child(_bar)
	view.bar = _bar
	_bar.modulate.a = 0.0
	var tw_in := _bar.create_tween()
	tw_in.tween_interval(TRAVEL * 0.6 if transition else 0.0)
	tw_in.tween_property(_bar, "modulate:a", 1.0, 0.3)
	slide.add_child(view)
	hud.visible = name != "title" and name != "fin"
	if name != "dimanche":
		hud.note.clear_stamp()
	if hud.visible:
		hud.refresh(Game.state, false)
	var l: Array = view.light()
	var mat: ShaderMaterial = shade.material
	mat.set_shader_parameter("center", l[0])
	mat.set_shader_parameter("extent", l[1])
	mat.set_shader_parameter("strength", l[2])
	view.enter()
	if travel:
		await _travel(old_slide, slide, PLACES[name])
	elif old_slide:
		old_slide.queue_free()
	if transition and not travel:
		await _curtain(false)
	busy = false

## Un lieu : son décor peint (ou le fond provisoire) et, par-dessus, le temps qui s'y joue.
func _make_slide(name: String) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_PASS
	var art: String = PLACES[name].art
	if art == "" or not ResourceLoader.exists(art):
		art = DEFAULT_ART
	var bg := TextureRect.new()
	bg.name = "Decor"
	bg.texture = load(art)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.add_child(bg)
	return c

var _travel_tween: Tween

## Travelling : l'ancien lieu part à gauche, le nouveau arrive de la droite. Le décor
## glisse un peu moins vite que le lieu (parallaxe), le nom du lieu passe au milieu.
## Un clic ou Espace accélère le trajet.
func _travel(from: Control, to: Control, place: Dictionary) -> void:
	var reduce: bool = Juice.setting("reduce_motion", false)
	to.position.x = 1920
	var card := _place_card(place)
	overlay.add_child(card)
	card.modulate.a = 0.0
	var t := TRAVEL * (0.5 if reduce else 1.0)
	_travel_tween = create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	_travel_tween.tween_property(from, "position:x", -1920.0, t)
	_travel_tween.tween_property(to, "position:x", 0.0, t)
	var fd: Control = from.get_node_or_null("Decor")
	if fd and not reduce:
		_travel_tween.tween_property(fd, "position:x", 520.0, t)
	var td: Control = to.get_node_or_null("Decor")
	if td and not reduce:
		td.position.x = -520
		_travel_tween.tween_property(td, "position:x", 0.0, t)
	_travel_tween.tween_property(card, "modulate:a", 1.0, t * 0.35)
	_travel_tween.chain().tween_property(card, "modulate:a", 0.0, 0.25).set_delay(0.15)
	Audio.whisper()
	await _travel_tween.finished
	_travel_tween = null
	card.queue_free()
	from.queue_free()

## Le nom du lieu, façon affiche : grand titre, sous-titre manuscrit, filet doré.
func _place_card(place: Dictionary) -> Control:
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var band := ColorRect.new()
	band.color = Color(UI.VELVET, 0.72)
	band.position = Vector2(0, 430)
	band.size = Vector2(1920, 210)
	c.add_child(band)
	var t := UI.text(place.name, 84, UI.CREAM, "display")
	c.add_child(t)
	t.reset_size()
	t.position = Vector2(960 - t.size.x / 2, 452)
	var sub := UI.text(place.sub, 28, UI.GOLD_LIGHT, "hand")
	c.add_child(sub)
	sub.reset_size()
	sub.position = Vector2(960 - sub.size.x / 2, 572)
	return c

## Rideau de velours : tombe puis se relève entre deux temps (0,35 s chacun).
func _curtain(close: bool) -> void:
	var c: ColorRect = overlay.get_node_or_null("Curtain")
	if c == null:
		c = ColorRect.new()
		c.name = "Curtain"
		c.color = UI.VELVET
		c.size = Vector2(1920, 1080)
		c.mouse_filter = Control.MOUSE_FILTER_STOP
		overlay.add_child(c)
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC)
	if close:
		c.visible = true
		c.position = Vector2(0, -1080)
		tw.set_ease(Tween.EASE_IN).tween_property(c, "position:y", 0.0, 0.35)
	else:
		tw.set_ease(Tween.EASE_OUT).tween_property(c, "position:y", -1080.0, 0.35)
	await tw.finished
	if not close:
		c.visible = false

func start_new_run(run_seed: int = -1) -> void:
	Game.new_run(run_seed)
	advance()

func continue_run() -> bool:
	if Game.load_save():
		advance()
		return true
	return false

func _input(e: InputEvent) -> void:
	if _travel_tween and _travel_tween.is_running():
		var skip: bool = (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed and e.keycode == KEY_SPACE)
		if skip:
			_travel_tween.set_speed_scale(4.0)
			get_viewport().set_input_as_handled()

## Ouvre le carnet de la collection par-dessus le temps en cours.
func open_collection() -> void:
	if Game.state == null or popups.get_node_or_null("Book") or not hud.visible:
		return
	var b := CollectionBook.new()
	b.name = "Book"
	popups.add_child(b)
	Audio.whisper()

## L'atelier de l'oncle (progression entre les parties), depuis le titre ou la fin.
func open_atelier() -> void:
	if popups.get_node_or_null("Atelier"):
		return
	var a := AtelierView.new()
	a.name = "Atelier"
	popups.add_child(a)

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_C and not e.echo:
		open_collection()
	if e is InputEventKey and e.pressed and e.keycode == KEY_F11:
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

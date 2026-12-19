extends Control
## La scène unique du jeu. Le fond (la salle), la lumière, le HUD-objets (billet, pièce,
## semaines), puis le temps en cours (exposition, vente, vernissage, Vautrin, Café, fin).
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

var bg: TextureRect
var shade: ColorRect
var stage: Control
var hud: Hud
var overlay: Control
var view: PhaseView
var view_name := ""
var busy := false

func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	bg = TextureRect.new()
	bg.texture = preload("res://assets/art/bg_salle.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	shade = ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/shade.gdshader")
	shade.material = m
	add_child(shade)
	stage = Control.new()
	stage.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.mouse_filter = Control.MOUSE_FILTER_PASS
	add_child(stage)
	hud = Hud.new()
	add_child(hud)
	overlay = Control.new()
	overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(overlay)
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
	if transition and view:
		await _curtain(true)
	if view:
		view.queue_free()
	view_name = name
	view = VIEWS[name].new()
	view.main = self
	stage.add_child(view)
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
	if transition:
		await _curtain(false)
	busy = false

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

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_F11:
		var w := get_window()
		w.mode = Window.MODE_WINDOWED if w.mode == Window.MODE_FULLSCREEN else Window.MODE_FULLSCREEN

class_name MasterpieceCine
extends Control
## Mini-cinématique « Chef-d'œuvre ! » : le grenier s'efface, fond bleu Klein, rayons qui
## tournent, la toile monte dans son cadre doré, le nom tombe comme un tampon. Un clic passe.

signal done

var tex: Texture2D
var title := ""
var line := ""
var _rays: Control
var _t := 0.0
var _closing := false

func play(t: Texture2D, big_title: String, sub: String) -> void:
	tex = t
	title = big_title
	line = sub
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var bg := ColorRect.new()
	bg.color = UI.KLEIN
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	_rays = Control.new()
	_rays.size = Vector2(1920, 1080)
	_rays.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rays.draw.connect(_draw_rays)
	add_child(_rays)
	var box := Vector2(760, 520)
	var sz := FramedPainting.fit(tex, box, 26)
	var f := UI.framed(tex, sz, 26)
	add_child(f)
	f.position = Vector2(960 - sz.x / 2, 470 - sz.y / 2)
	f.pivot_offset = sz / 2
	f.scale = Vector2(0.3, 0.3)
	f.rotation_degrees = -8
	var t1 := UI.text("CHEF-D'ŒUVRE !", 110, UI.CREAM, "display")
	add_child(t1)
	t1.reset_size()
	t1.position = Vector2(960 - t1.size.x / 2, 760)
	t1.pivot_offset = t1.size / 2
	t1.scale = Vector2(2.4, 2.4)
	t1.modulate.a = 0.0
	var t2 := UI.text(line, 34, UI.GOLD_LIGHT, "hand")
	add_child(t2)
	t2.reset_size()
	t2.position = Vector2(960 - t2.size.x / 2, 912)
	t2.modulate.a = 0.0
	var t3 := UI.text("clique pour continuer", 22, Color(1, 1, 1, 0.7), "body")
	add_child(t3)
	t3.reset_size()
	t3.position = Vector2(960 - t3.size.x / 2, 1010)
	t3.modulate.a = 0.0
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.18)
	tw.tween_property(f, "scale", Vector2.ONE, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(f, "rotation_degrees", 2.0, 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Audio.stamp(); Fx.shake(self, 14.0 * float(Juice.setting("shake", 1.0)), 0.25))
	tw.parallel().tween_property(t1, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(t1, "modulate:a", 1.0, 0.12)
	tw.tween_property(t2, "modulate:a", 1.0, 0.3)
	tw.tween_property(t3, "modulate:a", 1.0, 0.4).set_delay(0.6)
	Audio.fanfare()
	Fx.confetti(self, Vector2(960, 420), 60)

func _draw_rays() -> void:
	var c := Vector2(960, 470)
	for i in 24:
		var a := _t * 0.25 + TAU * i / 24.0
		var b := a + TAU / 60.0
		_rays.draw_colored_polygon(PackedVector2Array([c, c + Vector2(cos(a), sin(a)) * 1600, c + Vector2(cos(b), sin(b)) * 1600]), Color(1, 1, 1, 0.08))

func _process(dt: float) -> void:
	_t += dt
	if _rays: _rays.queue_redraw()

func _gui_input(e: InputEvent) -> void:
	if (e is InputEventMouseButton and e.pressed) or (e is InputEventKey and e.pressed):
		close()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		close()

func close() -> void:
	if _closing or modulate.a < 0.9: return
	_closing = true
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.25)
	tw.tween_callback(func(): done.emit(); queue_free())

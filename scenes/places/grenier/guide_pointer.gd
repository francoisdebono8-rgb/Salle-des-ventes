class_name GuidePointer
extends Control
## La main qui guide les premières minutes : un anneau bleu Klein qui respire autour de ce qu'il
## faut toucher, une flèche qui rebondit, et une phrase courte écrite à la main.
## Pour le frottage : une petite brosse fantôme qui va et vient sur la toile.

var target := Rect2()
var side := "down"            # où se trouve la flèche par rapport à la cible : down = au-dessus, pointe vers le bas
var scrubbing := false
var _t := 0.0
var label: Label

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false

func _ready() -> void:
	label = UI.text("", 28, UI.CREAM, "hand")
	label.add_theme_color_override("font_outline_color", Color(0.08, 0.05, 0.03, 0.95))
	label.add_theme_constant_override("outline_size", 9)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)

func point(r: Rect2, text: String, from_side := "down") -> void:
	target = r
	side = from_side
	scrubbing = false
	_show(text)

func scrub_hint(r: Rect2, text: String) -> void:
	target = r
	side = "down"
	scrubbing = true
	_show(text)

func _show(text: String) -> void:
	label.text = text
	label.reset_size()
	var c := target.get_center()
	var pos: Vector2
	match side:
		"up": pos = Vector2(c.x - label.size.x / 2, target.end.y + 90)
		"right": pos = Vector2(target.end.x + 90, c.y - label.size.y / 2)
		_: pos = Vector2(c.x - label.size.x / 2, target.position.y - label.size.y - 100)
	if scrubbing: pos = Vector2(c.x - label.size.x / 2, target.position.y - label.size.y - 24)
	label.position = pos.clamp(Vector2(16, 16), Vector2(1904, 1064) - label.size)
	visible = true
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.3)
	Audio.click("advance")

func hide_now() -> void:
	if not visible: return
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.2)
	tw.tween_callback(func(): visible = false)

func _process(dt: float) -> void:
	if not visible: return
	_t += dt
	queue_redraw()

func _draw() -> void:
	var klein := UI.KLEIN
	var c := target.get_center()
	if scrubbing:
		# Une brosse fantôme qui balaie la toile en zigzag.
		var u := fmod(_t * 0.45, 1.0)
		var row := floorf(fmod(_t * 0.45, 3.0))
		var x := target.position.x + target.size.x * (0.2 + 0.6 * (u if int(row) % 2 == 0 else 1.0 - u))
		var y := target.position.y + target.size.y * (0.3 + 0.2 * row)
		var p := Vector2(x, y)
		draw_circle(p, 30, Color(klein, 0.25))
		draw_arc(p, 30, 0, TAU, 40, Color(UI.CREAM, 0.9), 4.0)
		draw_arc(p, 38 + sin(_t * 6) * 3, 0, TAU, 40, Color(klein, 0.8), 3.0)
		return
	var breathe := 1.0 + sin(_t * 4.0) * 0.04
	var r := target.grow(14)
	var rr := Rect2(c - r.size * breathe / 2, r.size * breathe)
	draw_rect(rr, Color(klein, 0.95), false, 6.0)
	draw_rect(rr.grow(6), Color(UI.CREAM, 0.6), false, 2.0)
	# La flèche, qui rebondit vers la cible.
	var bounce := absf(sin(_t * 3.2)) * 16.0
	var dir: Vector2
	var tip: Vector2
	match side:
		"up":
			dir = Vector2(0, -1)
			tip = Vector2(c.x, rr.end.y + 10 + bounce)
		"right":
			dir = Vector2(-1, 0)
			tip = Vector2(rr.end.x + 10 + bounce, c.y)
		_:
			dir = Vector2(0, 1)
			tip = Vector2(c.x, rr.position.y - 10 - bounce)
	var back := tip - dir * 70
	var n := Vector2(-dir.y, dir.x)
	draw_line(back, tip - dir * 20, Color(UI.CREAM), 16.0)
	draw_line(back, tip - dir * 20, klein, 10.0)
	var head := PackedVector2Array([tip, tip - dir * 34 + n * 24, tip - dir * 34 - n * 24])
	draw_colored_polygon(head, Color(UI.CREAM))
	var head2 := PackedVector2Array([tip - dir * 5, tip - dir * 30 + n * 17, tip - dir * 30 - n * 17])
	draw_colored_polygon(head2, klein)

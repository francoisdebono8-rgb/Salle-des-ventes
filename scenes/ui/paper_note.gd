class_name PaperNote
extends Control
## Un papier crème aux bords déchirés, épinglé ou cacheté. Pas un panneau : un objet.

var color := UI.PAPER
var seal := ""            # lettre du cachet de cire ("V"), ou "" pour une punaise
var pin := false
var ink := -1.0:          # trait d'encre (0-1) en bas du billet ; -1 = aucun
	set(v):
		ink = v
		queue_redraw()
var _stamp: Label
var _seed := randi()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	pivot_offset = size / 2

func _draw() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _seed
	var pts := PackedVector2Array()
	var w := size.x
	var h := size.y
	var n := 9
	for i in n + 1: pts.append(Vector2(w * i / n, rng.randf_range(0, 5)))
	for i in range(1, n): pts.append(Vector2(w - rng.randf_range(0, 4), h * i / n))
	for i in range(n, -1, -1): pts.append(Vector2(w * i / n, h - rng.randf_range(0, 5)))
	for i in range(n - 1, 0, -1): pts.append(Vector2(rng.randf_range(0, 4), h * i / n))
	var shadow := PackedVector2Array()
	for p in pts: shadow.append(p + Vector2(8, 12))
	draw_colored_polygon(shadow, Color(0, 0, 0, 0.45))
	draw_colored_polygon(pts, color)
	# Fibres du papier.
	for i in 14:
		var y := rng.randf_range(8, h - 8)
		draw_line(Vector2(rng.randf_range(6, w * 0.4), y), Vector2(rng.randf_range(w * 0.6, w - 6), y + rng.randf_range(-2, 2)), Color(0.5, 0.4, 0.3, 0.05), 1.0)
	if ink >= 0.0:
		var y := h - 18
		draw_line(Vector2(22, y), Vector2(w - 22, y), Color(UI.INK, 0.18), 3.0)
		draw_line(Vector2(22, y), Vector2(22 + (w - 44) * ink, y), UI.INK if ink < 1.0 else UI.GREEN, 5.0)
	if seal != "":
		var c := Vector2(w - 26, 26)
		draw_circle(c + Vector2(2, 3), 19, Color(0, 0, 0, 0.35))
		draw_circle(c, 19, UI.SEAL)
		draw_arc(c, 14, 0, TAU, 24, UI.SEAL.lightened(0.25), 1.5)
		var f: Font = UI.F_DISPLAY
		draw_string(f, c + Vector2(-7, 7), seal, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, Color("f0b0a0"))
	elif pin:
		var c := Vector2(w / 2, 4)
		draw_circle(c + Vector2(1, 3), 9, Color(0, 0, 0, 0.4))
		draw_circle(c, 9, UI.SEAL)
		draw_circle(c + Vector2(-3, -3), 3, Color(1, 1, 1, 0.35))

func stamp(word: String, col: Color) -> void:
	if _stamp: _stamp.queue_free()
	var l := UI.text(word, 40, col, "display", false)
	add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2
	l.position = Vector2(size.x - l.size.x - 4, size.y / 2 - l.size.y / 2 + 6)
	l.rotation_degrees = -12
	var box := StampBox.new()
	box.color = col
	box.width = 4
	l.add_child(box)
	box.position = Vector2(-8, 4)
	box.size = l.size + Vector2(16, -6)
	_stamp = l
	l.scale = Vector2(2.5, 2.5)
	l.modulate.a = 0
	var tw := l.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "scale", Vector2.ONE, 0.4)
	tw.parallel().tween_property(l, "modulate:a", 1.0, 0.1)

func clear_stamp() -> void:
	if _stamp:
		_stamp.queue_free()
		_stamp = null

class_name FrameSlot
extends Control
## Un emplacement vide sur le mur du vernissage : un cadre en pointillés dorés.
var lit := false:
	set(v):
		lit = v
		queue_redraw()
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var col := Color(UI.GOLD_LIGHT, 0.55 if lit else 0.3)
	var step := 14.0
	var x := 0.0
	while x < size.x:
		draw_line(Vector2(x, 0), Vector2(minf(x + 7, size.x), 0), col, 2.0)
		draw_line(Vector2(x, size.y), Vector2(minf(x + 7, size.x), size.y), col, 2.0)
		x += step
	var y := 0.0
	while y < size.y:
		draw_line(Vector2(0, y), Vector2(0, minf(y + 7, size.y)), col, 2.0)
		draw_line(Vector2(size.x, y), Vector2(size.x, minf(y + 7, size.y)), col, 2.0)
		y += step
	# Le petit clou.
	draw_circle(Vector2(size.x / 2, -18), 4, Color(UI.GOLD_LIGHT, 0.6))

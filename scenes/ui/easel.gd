class_name Easel
extends Control
## Un chevalet de bois sous la toile.
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	var wood := Color("5a3a1e")
	draw_line(Vector2(size.x * 0.2, 0), Vector2(size.x * 0.05, size.y), wood, 12.0)
	draw_line(Vector2(size.x * 0.8, 0), Vector2(size.x * 0.95, size.y), wood, 12.0)
	draw_line(Vector2(size.x * 0.5, 0), Vector2(size.x * 0.5, size.y * 0.9), wood.darkened(0.3), 10.0)

class_name ClockIcon
extends Control
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	draw_arc(Vector2.ZERO, 19, 0, TAU, 32, UI.GOLD_LIGHT, 3.0)
	draw_line(Vector2.ZERO, Vector2(0, -12), UI.GOLD_LIGHT, 3.0)
	draw_line(Vector2.ZERO, Vector2(8, 5), UI.GOLD_LIGHT, 3.0)

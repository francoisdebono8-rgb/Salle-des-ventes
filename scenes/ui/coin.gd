class_name Coin
extends Control
## Une pièce d'un franc, dessinée.
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	draw_circle(Vector2(2, 3), 17, Color(0, 0, 0, 0.4))
	draw_circle(Vector2.ZERO, 17, Color("c9a040"))
	draw_arc(Vector2.ZERO, 17, 0, TAU, 32, Color("7a5a1a"), 2.0)
	draw_arc(Vector2.ZERO, 11, 0, TAU, 32, Color("7a5a1a"), 1.5)
	draw_string(UI.F_DISPLAY, Vector2(-5, 6), "F", HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("5a3e0e"))

class_name StampBox
extends Control
## Le liseré d'un tampon encreur.
var color := Color.RED
var width := 5.0
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), color, false, width)

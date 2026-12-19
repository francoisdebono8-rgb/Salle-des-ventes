class_name VautrinFigure
extends Control
## Vautrin, l'usurier : haute silhouette, manteau long, canne à pommeau d'or, chapeau melon.
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(360, 760)
func _draw() -> void:
	var b := Color("080103")
	var rim := Color(UI.GOLD_LIGHT, 0.4)
	var coat := PackedVector2Array()
	# Épaules arrondies, puis le manteau qui s'évase jusqu'au sol.
	for i in 13:
		var a := PI + PI * i / 12.0
		coat.append(Vector2(180 + cos(a) * 95, 290 + sin(a) * 50))
	coat.append(Vector2(300, 760))
	coat.append(Vector2(60, 760))
	draw_colored_polygon(coat, b)
	draw_polyline(coat, rim, 2.0)
	# Revers du col.
	draw_colored_polygon(PackedVector2Array([Vector2(150, 250), Vector2(180, 330), Vector2(210, 250)]), Color("1a0a0c"))
	draw_line(Vector2(180, 330), Vector2(180, 700), Color("1a0a0c"), 3.0)
	# Tête et chapeau melon.
	draw_circle(Vector2(180, 195), 46, b)
	draw_circle(Vector2(180, 140), 50, b)
	draw_rect(Rect2(110, 150, 140, 14), b)
	draw_line(Vector2(132, 150), Vector2(228, 150), Color(UI.WALL, 0.9), 5.0)
	# Canne.
	draw_line(Vector2(290, 440), Vector2(318, 760), Color("2a1a10"), 7.0)
	draw_circle(Vector2(288, 436), 10, UI.GOLD)
	# Le regard : deux points d'or.
	draw_circle(Vector2(164, 196), 3, Color(UI.GOLD_LIGHT, 0.85))
	draw_circle(Vector2(196, 196), 3, Color(UI.GOLD_LIGHT, 0.85))

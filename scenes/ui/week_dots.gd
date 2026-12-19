class_name WeekDots
extends Control
## 8 points pour les semaines : or = passée, blanc = en cours, cerclé = à venir.
## Les Grandes Ventes (semaines 4 et 8) sont un peu plus grosses.
var week := 1
var weeks := 8
var grand: Array[int] = []
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
func _draw() -> void:
	for i in weeks:
		var w := i + 1
		var c := Vector2(i * 24, 0)
		var r := 8.0 if grand.has(w) else 6.0
		if w < week:
			draw_circle(c, r, UI.GOLD_LIGHT)
		elif w == week:
			draw_circle(c, r + 4, Color(UI.CREAM, 0.25))
			draw_circle(c, r, UI.CREAM)
		else:
			draw_arc(c, r - 1, 0, TAU, 20, Color(UI.GOLD_LIGHT, 0.55), 2.0)

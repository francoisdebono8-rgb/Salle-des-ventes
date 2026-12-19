class_name ToolIcon
extends Control
## Un outil accroché au panneau perforé. Tant qu'il n'est pas acheté, on n'en voit que la
## silhouette peinte (comme dans un atelier bien rangé), avec son prix à la craie.

signal bought(id: String)

var id := ""
var owned := false
var price := 0
var affordable := false
var _hover := false

func _ready() -> void:
	custom_minimum_size = Vector2(92, 112)
	size = custom_minimum_size
	pivot_offset = size / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT and not owned:
		bought.emit(id)

func _draw() -> void:
	var c := Vector2(46, 44)
	var ink := Color("1b1714")
	var fill: Color
	if owned:
		fill = {"eponge": Color("e8a33d"), "loupe": Color("f4ebd6"), "solvant": Color("2e6b4f"), "crieur": Color("e0412b")}.get(id, Color.WHITE)
	else:
		fill = Color(0.18, 0.13, 0.09, 0.55 if affordable else 0.35)
		ink = Color(0.18, 0.13, 0.09, 0.0)
	if _hover and not owned:
		draw_circle(c, 44, Color(UI.KLEIN, 0.25) if affordable else Color(0, 0, 0, 0.15))
	match id:
		"eponge":
			draw_rect(Rect2(c + Vector2(-30, -18), Vector2(60, 36)), fill)
			if owned:
				draw_rect(Rect2(c + Vector2(-30, -18), Vector2(60, 36)), ink, false, 3.0)
				for p in [Vector2(-14, -6), Vector2(4, 6), Vector2(16, -8), Vector2(-4, -2)]:
					draw_circle(c + p, 3.5, ink)
		"loupe":
			draw_line(c + Vector2(10, 10), c + Vector2(30, 32), fill if not owned else Color("6b4226"), 9.0)
			draw_circle(c + Vector2(-4, -4), 22, fill)
			if owned:
				draw_arc(c + Vector2(-4, -4), 22, 0, TAU, 32, ink, 4.0)
				draw_arc(c + Vector2(-8, -8), 12, PI * 1.1, PI * 1.6, 12, UI.KLEIN, 3.0)
		"solvant":
			draw_rect(Rect2(c + Vector2(-8, -34), Vector2(16, 12)), ink if owned else fill)
			draw_rect(Rect2(c + Vector2(-18, -22), Vector2(36, 56)), fill)
			if owned:
				draw_rect(Rect2(c + Vector2(-18, -22), Vector2(36, 56)), ink, false, 3.0)
				draw_rect(Rect2(c + Vector2(-12, -6), Vector2(24, 18)), Color("f4ebd6"))
				draw_line(c + Vector2(-7, 3), c + Vector2(7, 3), Color("e0412b"), 3.0)
		"crieur":
			var pts := PackedVector2Array([c + Vector2(-30, -10), c + Vector2(-14, -10), c + Vector2(22, -30), c + Vector2(22, 30), c + Vector2(-14, 10), c + Vector2(-30, 10)])
			draw_colored_polygon(pts, fill)
			if owned:
				pts.append(pts[0])
				draw_polyline(pts, ink, 3.0)
				draw_arc(c + Vector2(26, 0), 12, -0.9, 0.9, 10, ink, 3.0)
	# Prix à la craie (ou « à toi »).
	var f: Font = UI.F_HAND
	var t := "à toi" if owned else UI.francs(price)
	var col := UI.GREEN.lightened(0.2) if owned else (UI.CREAM if affordable else Color(0.95, 0.9, 0.8, 0.55))
	var w := f.get_string_size(t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21).x
	draw_string(f, Vector2(46 - w / 2 + 1, 104 + 2), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, Color(0, 0, 0, 0.6))
	draw_string(f, Vector2(46 - w / 2, 104), t, HORIZONTAL_ALIGNMENT_LEFT, -1, 21, col)

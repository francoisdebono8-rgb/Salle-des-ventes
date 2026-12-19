class_name RivalFigure
extends Control
## Un rival en silhouette (chapeau, épaules), sa palette et sa cigarette.
## La cigarette se consume avec la marge qui lui reste : c'est le signal « avant ».

var rival_name := ""
var number := 12
var cig := 1.0:          # 1 = cigarette entière, 0 = mégot
	set(v):
		cig = v
		queue_redraw()
var holding := true:
	set(v):
		holding = v
		queue_redraw()
var out := false
var _t := 0.0
var _smoke: CPUParticles2D
var name_l: Label
var tell_l: Label
var purse_l: Label

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(320, 440)
	pivot_offset = Vector2(160, 440)
	name_l = UI.text(rival_name, 24, UI.CREAM, "hand")
	tell_l = UI.text("", 19, UI.GOLD_LIGHT, "body")
	purse_l = UI.text("", 17, Color("b89a86"), "body")
	for l in [name_l, tell_l, purse_l]:
		add_child(l)
	_smoke = CPUParticles2D.new()
	_smoke.amount = 14
	_smoke.lifetime = 1.8
	_smoke.direction = Vector2(0.2, -1)
	_smoke.spread = 12
	_smoke.gravity = Vector2(6, -18)
	_smoke.initial_velocity_min = 14
	_smoke.initial_velocity_max = 26
	_smoke.scale_amount_min = 4
	_smoke.scale_amount_max = 9
	var g := Gradient.new()
	g.set_color(0, Color(0.9, 0.9, 0.9, 0.35))
	g.set_color(1, Color(0.9, 0.9, 0.9, 0.0))
	_smoke.color_ramp = g
	add_child(_smoke)
	_layout()

func _layout() -> void:
	for l in [name_l, tell_l, purse_l]:
		l.reset_size()
	name_l.position = Vector2(160 - name_l.size.x / 2, 0)
	tell_l.position = Vector2(160 - tell_l.size.x / 2, 32)
	purse_l.position = Vector2(160 - purse_l.size.x / 2, 58)

func set_info(tell: String, tell_color: Color, purse: int) -> void:
	tell_l.text = tell
	tell_l.add_theme_color_override("font_color", tell_color)
	purse_l.text = "bourse " + UI.francs(purse)
	_layout()

func _process(dt: float) -> void:
	_t += dt
	_smoke.emitting = not out
	_smoke.position = _ember()
	queue_redraw()

func _ember() -> Vector2:
	return Vector2(218 + 58 * cig, 252)

func _draw() -> void:
	var base := Vector2(160, 440)
	var body := Color("0b0205")
	var rim := Color(UI.GOLD_LIGHT, 0.0 if out else 0.45)
	# Halo de lumière derrière le rival (il est éclairé tant qu'il tient).
	if not out:
		draw_circle(Vector2(160, 250), 150, Color(UI.GOLD_LIGHT, 0.06))
	# Épaules.
	var sh := PackedVector2Array()
	for i in 25:
		var a := PI + PI * i / 24.0
		sh.append(base + Vector2(cos(a) * 140, sin(a) * 150 + 40))
	draw_colored_polygon(sh, body)
	draw_polyline(sh, rim, 2.0)
	# Tête et chapeau.
	draw_circle(Vector2(160, 232), 42, body)
	draw_colored_polygon(PackedVector2Array([Vector2(100, 196), Vector2(220, 196), Vector2(206, 150), Vector2(114, 150)]), body)
	draw_rect(Rect2(86, 192, 148, 12), body)
	draw_line(Vector2(114, 172), Vector2(206, 172), Color(UI.WALL, 0.9), 6.0)
	# Cigarette : longueur = marge restante.
	if not out:
		var start := Vector2(206, 252)
		var end := _ember()
		draw_line(start, end, Color("efe9dd"), 8.0)
		var glow := 0.75 + 0.25 * sin(_t * 6.0)
		draw_circle(end, 5, Color(1.0, 0.48 * glow + 0.1, 0.18, 1.0))
	# Palette du rival.
	var px := 290.0
	var py := 210.0 if holding and not out else 330.0
	draw_line(Vector2(px, py + 30), Vector2(px - 30, 380), Color("6e431e"), 8.0)
	draw_circle(Vector2(px, py), 34, Color("efe3c8") if not out else Color("4a3a30"))
	draw_arc(Vector2(px, py), 34, 0, TAU, 32, Color("8a6a3a"), 3.0)
	var num := str(number)
	var f: Font = UI.F_DISPLAY
	var w := f.get_string_size(num, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_string(f, Vector2(px - w / 2, py + 11), num, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, UI.INK if not out else Color("2a2020"))

## Il lâche : la palette retombe, la silhouette s'enfonce dans l'ombre.
func drop() -> void:
	out = true
	holding = false
	set_info("a lâché", Color("8c7466"), 0)
	purse_l.visible = false
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "position:y", position.y + 60, 0.5)
	tw.parallel().tween_property(self, "modulate", Color(0.55, 0.5, 0.5, 0.8), 0.5)

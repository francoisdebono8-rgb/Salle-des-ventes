class_name ParisMap
extends Control
## Le déplacement dans le jeu : entre deux jours, on traverse Paris.
## Un plan de 1958 dessiné en code (Seine, quartiers, lieux du jeu) ; ta voiture roule
## du lieu d'hier au lieu d'aujourd'hui en laissant un pointillé. Un clic abrège le trajet.

signal arrived

const PLACES := {
	&"galerie": {"name": "Ta galerie", "street": "rue de Seine", "pos": Vector2(880, 640)},
	&"drouot": {"name": "Drouot", "street": "la salle des ventes", "pos": Vector2(1010, 380)},
	&"atelier": {"name": "L'atelier d'expertise", "street": "rue Bonaparte", "pos": Vector2(760, 560)},
	&"puces": {"name": "Les Puces", "street": "Saint-Ouen", "pos": Vector2(930, 120)},
	&"vautrin": {"name": "Le bureau de Vautrin", "street": "Pigalle", "pos": Vector2(870, 270)},
}

const PAPER := Color("1b1416")
const BLOCK := Color("3a1c20")
const BLOCK_2 := Color("2e171a")
const SEINE := Color("2c4f6e")

var from_place: StringName = &"galerie"
var to_place: StringName = &"drouot"
var day_name := ""
var _t := 0.0          # progression du trajet, 0 → 1
var _blocks: Array = []
var _done := false
var _speed := 1.0


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	# Pâtés de maisons : une grille déformée, toujours la même (graine fixe).
	var rng := RandomNumberGenerator.new()
	rng.seed = 1958
	for gx in 26:
		for gy in 15:
			var c := Vector2(gx * 78.0 + rng.randf_range(-10, 10), gy * 76.0 + rng.randf_range(-10, 10))
			if _river_dist(c) < 46.0:
				continue
			var w := rng.randf_range(40, 66)
			var h := rng.randf_range(38, 62)
			var a := rng.randf_range(-0.25, 0.25)
			_blocks.append([c, w, h, a, rng.randf() < 0.5])


## Lance le trajet ; attendre `arrived`.
func travel(from_p: StringName, to_p: StringName, day: String, speed: float) -> void:
	from_place = from_p if PLACES.has(from_p) else &"galerie"
	to_place = to_p
	day_name = day
	_speed = speed
	_t = 0.0
	_done = false
	modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 1.0, 0.25 / speed)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_t = maxf(_t, 0.97)


func _process(delta: float) -> void:
	if _done:
		return
	_t = minf(1.0, _t + delta * _speed / 2.2)
	queue_redraw()
	if _t >= 1.0:
		_done = true
		await get_tree().create_timer(0.35 / _speed).timeout
		arrived.emit()


func _river_dist(p: Vector2) -> float:
	var best := INF
	for i in 40:
		best = minf(best, p.distance_to(_river(i / 39.0)))
	return best


## La Seine traverse le plan d'est en ouest en faisant sa boucle.
func _river(u: float) -> Vector2:
	var x := lerpf(1980.0, -60.0, u)
	var y := 600.0 + sin(u * PI * 1.6 + 0.4) * 150.0 - u * 120.0
	return Vector2(x, y)


func _route(u: float) -> Vector2:
	var a: Vector2 = PLACES[from_place].pos
	var b: Vector2 = PLACES[to_place].pos
	var mid := (a + b) / 2.0 + (b - a).orthogonal().normalized() * minf(140.0, a.distance_to(b) * 0.35)
	return a.lerp(mid, u).lerp(mid.lerp(b, u), u)


func _draw() -> void:
	var size_v := size
	draw_rect(Rect2(Vector2.ZERO, size_v), PAPER)
	draw_set_transform((size_v - Vector2(1920, 1080)) / 2.0)
	# Quartiers.
	for b in _blocks:
		draw_set_transform((size_v - Vector2(1920, 1080)) / 2.0 + b[0], b[3])
		draw_rect(Rect2(-b[1] / 2, -b[2] / 2, b[1], b[2]), BLOCK if b[4] else BLOCK_2)
	draw_set_transform((size_v - Vector2(1920, 1080)) / 2.0)
	# Grands boulevards, en or pâle.
	for pair in [[Vector2(-50, 420), Vector2(1970, 300)], [Vector2(700, -50), Vector2(980, 1130)], [Vector2(300, 1100), Vector2(1700, -50)]]:
		draw_line(pair[0], pair[1], Palette.GOLD.darkened(0.6), 6.0)
	# La Seine.
	var pts := PackedVector2Array()
	for i in 60:
		pts.append(_river(i / 59.0))
	draw_polyline(pts, SEINE, 46.0, true)
	draw_polyline(pts, SEINE.lightened(0.15), 4.0, true)
	# Les lieux.
	var font := Palette.DISPLAY_FONT
	for id in PLACES:
		var p: Vector2 = PLACES[id].pos
		var is_to: bool = id == to_place
		var c := Palette.GOLD if is_to else Palette.MUTED
		draw_circle(p, 16 if is_to else 10, c)
		draw_circle(p, 26 if is_to else 16, Color(c, 0.25))
		draw_string(font, p + Vector2(30, 8), PLACES[id].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 30 if is_to else 22, Palette.CREAM if is_to else Palette.MUTED)
	# Le trajet en pointillé, puis la voiture.
	var prev := _route(0.0)
	var steps := int(_t * 40.0)
	for i in range(1, steps + 1):
		var q := _route(i / 40.0)
		if i % 2 == 0:
			draw_line(prev, q, Palette.CREAM, 5.0)
		prev = q
	var e := ease(_t, -2.2)   # accélère puis freine
	var car := _route(e)
	var dir := (_route(minf(1.0, e + 0.01)) - _route(maxf(0.0, e - 0.01))).angle()
	draw_set_transform((size_v - Vector2(1920, 1080)) / 2.0 + car, dir)
	_draw_car()
	draw_set_transform((size_v - Vector2(1920, 1080)) / 2.0)
	# Bandeau du jour, façon affiche.
	draw_rect(Rect2(0, 900, 1920, 180), Color(0, 0, 0, 0.55))
	draw_line(Vector2(0, 900), Vector2(1920, 900), Palette.GOLD, 3.0)
	draw_string(font, Vector2(120, 990), day_name.to_upper(), HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Palette.GOLD)
	draw_string(font, Vector2(620, 990), PLACES[to_place].name, HORIZONTAL_ALIGNMENT_LEFT, -1, 56, Palette.CREAM)
	draw_string(Palette.label("", 1).get_theme_default_font(), Vector2(624, 1040), PLACES[to_place].street, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Palette.MUTED)


## Une traction noire, vue de dessus.
func _draw_car() -> void:
	draw_rect(Rect2(-34, -16, 68, 32), Color("0e0809"))
	draw_rect(Rect2(-10, -13, 26, 26), Color("2a2a30"))
	draw_rect(Rect2(28, -14, 8, 8), Color(1.0, 0.9, 0.6))
	draw_rect(Rect2(28, 6, 8, 8), Color(1.0, 0.9, 0.6))
	draw_colored_polygon(PackedVector2Array([Vector2(36, -12), Vector2(160, -60), Vector2(160, 60), Vector2(36, 12)]), Color(1.0, 0.9, 0.6, 0.08))

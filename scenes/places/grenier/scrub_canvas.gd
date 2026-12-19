class_name ScrubCanvas
extends Control
## La toile sur le chevalet, sous sa crasse. On frotte à la souris (ou au doigt) :
## la crasse part là où passe la brosse, avec un liseré humide, de la poussière qui tombe
## et le bruit du chiffon. La vue envoie au cerveau les cases touchées ({type: "scrub"}).
## Le cadre change selon la richesse du lot (nu, bois, doré, baroque).

signal scrubbed(cells: Array, speed: float)
signal grabbed(pos: Vector2)

const MASK_SCALE := 0.5

var lot: Dictionary
var tex: Texture2D
var radius_frac := 0.05
var grid := Vector2i(20, 16)
var border := 14.0
var revealed := false
var draggable := false

var _paint: TextureRect
var _mat: ShaderMaterial
var _mask: Image
var _mask_tex: ImageTexture
var _dmg: Image
var _dmg_tex: ImageTexture
var _down := false
var _last := Vector2(-1, -1)
var _hover := Vector2(-1, -1)
var _dust: CPUParticles2D
var _strength := 0.5
var _dirty_upload := false

func setup(l: Dictionary, t: Texture2D, box: Vector2, r_frac: float, g: Vector2i, strength: float) -> void:
	lot = l
	tex = t
	radius_frac = r_frac
	grid = g
	_strength = strength
	match String(lot.get("frame", "bois")):
		"nu": border = 8.0
		"bois": border = 16.0
		"dore": border = 20.0
		_: border = 28.0
	var ts := t.get_size()
	var inner := box - Vector2(border, border) * 2
	var k := minf(inner.x / ts.x, inner.y / ts.y)
	var cs := (ts * k).floor()
	size = cs + Vector2(border, border) * 2
	pivot_offset = size / 2
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_CROSS
	_paint = TextureRect.new()
	_paint.texture = t
	_paint.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_paint.stretch_mode = TextureRect.STRETCH_SCALE
	_paint.position = Vector2(border, border)
	_paint.size = cs
	_paint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_paint)
	var mw := maxi(8, int(cs.x * MASK_SCALE))
	var mh := maxi(8, int(cs.y * MASK_SCALE))
	_mask = Image.create(mw, mh, false, Image.FORMAT_L8)
	_mask.fill(Color(1, 1, 1))
	_mask_tex = ImageTexture.create_from_image(_mask)
	_dmg = Image.create(mw, mh, false, Image.FORMAT_L8)
	_dmg.fill(Color(0, 0, 0))
	_dmg_tex = ImageTexture.create_from_image(_dmg)
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/grime.gdshader")
	_mat.set_shader_parameter("mask", _mask_tex)
	_mat.set_shader_parameter("dmg", _dmg_tex)
	_mat.set_shader_parameter("level", float(lot.get("dirt", 2)))
	_mat.set_shader_parameter("seed", float(int(lot.get("art_seed", 1)) % 97))
	_paint.material = _mat
	_dust = CPUParticles2D.new()
	_dust.emitting = false
	_dust.amount = 40
	_dust.lifetime = 0.8
	_dust.one_shot = false
	_dust.explosiveness = 0.0
	_dust.direction = Vector2(0, 1)
	_dust.spread = 60
	_dust.gravity = Vector2(0, 420)
	_dust.initial_velocity_min = 20
	_dust.initial_velocity_max = 90
	_dust.scale_amount_min = 2.0
	_dust.scale_amount_max = 5.0
	_dust.color = Color("6b4c28")
	add_child(_dust)

func canvas_rect() -> Rect2:
	return Rect2(Vector2(border, border), size - Vector2(border, border) * 2)

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	draw_rect(Rect2(r.position + Vector2(12, 18), r.size), Color(0, 0, 0, 0.4))
	var b := border
	var base: Color
	var light: Color
	var dark: Color
	match String(lot.get("frame", "bois")):
		"nu": base = Color("cdb894"); light = Color("e4d4b2"); dark = Color("9a8460")
		"bois": base = Color("7a5030"); light = Color("9a6a42"); dark = Color("4a2e1a")
		_: base = UI.GOLD; light = UI.GOLD_LIGHT.darkened(0.05); dark = UI.GOLD.darkened(0.35)
	draw_rect(r, base)
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x - b, b), Vector2(b, b), Vector2(b, size.y - b), Vector2(0, size.y)]), light)
	draw_colored_polygon(PackedVector2Array([Vector2(size.x, 0), size, Vector2(0, size.y), Vector2(b, size.y - b), size - Vector2(b, b), Vector2(size.x - b, b)]), dark)
	if String(lot.get("frame", "")) == "baroque":
		# Ornements aux coins et double filet.
		for c in [Vector2(b / 2, b / 2), Vector2(size.x - b / 2, b / 2), Vector2(b / 2, size.y - b / 2), size - Vector2(b / 2, b / 2)]:
			draw_circle(c, b * 0.55, UI.GOLD_LIGHT)
			draw_circle(c, b * 0.3, UI.GOLD.darkened(0.2))
		draw_rect(r.grow(-b * 0.45), UI.GOLD.darkened(0.25), false, 2.0)
	draw_rect(Rect2(Vector2(b, b) - Vector2(2, 2), size - Vector2(b, b) * 2 + Vector2(4, 4)), Color(0, 0, 0, 0.35), false, 2.0)
	# La brosse (cercle) quand on survole une toile encore sale.
	if not revealed and _hover.x >= 0:
		var rr := radius_frac * canvas_rect().size.x
		draw_arc(_hover, rr, 0, TAU, 40, Color(1, 1, 1, 0.9), 2.5)
		draw_arc(_hover, rr + 2.5, 0, TAU, 40, Color(0, 0, 0, 0.6), 2.0)
	if draggable:
		draw_rect(r.grow(8), Color(UI.KLEIN, 0.9), false, 4.0)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT:
		if e.pressed:
			if draggable:
				grabbed.emit(e.global_position)
				return
			_down = true
			_last = Vector2(-1, -1)
			_stroke(e.position, 0.0)
		else:
			_down = false
			Audio.scrub(0.0)
			_dust.emitting = false
	elif e is InputEventMouseMotion:
		_hover = e.position
		queue_redraw()
		if _down:
			var speed: float = (e.position - _last).length() if _last.x >= 0 else 0.0
			_stroke(e.position, speed)
	elif e is InputEventScreenDrag:
		_stroke(e.position, e.relative.length())

func _notification(what: int) -> void:
	if what == NOTIFICATION_MOUSE_EXIT:
		_hover = Vector2(-1, -1)
		queue_redraw()

func _stroke(p: Vector2, speed: float) -> void:
	if revealed or lot.is_empty():
		return
	var cr := canvas_rect()
	var R := radius_frac * cr.size.x
	var steps := 1 if _last.x < 0 else maxi(1, int(ceil(p.distance_to(_last) / (R / 3.0))))
	var cells := {}
	var cw := cr.size.x / grid.x
	var ch := cr.size.y / grid.y
	for s in range(1, steps + 1):
		var q := p if _last.x < 0 else _last.lerp(p, float(s) / steps)
		var lq := q - cr.position
		_stamp(lq, R)
		var gx0 := maxi(0, int((lq.x - R) / cw))
		var gx1 := mini(grid.x - 1, int((lq.x + R) / cw))
		var gy0 := maxi(0, int((lq.y - R) / ch))
		var gy1 := mini(grid.y - 1, int((lq.y + R) / ch))
		for gy in range(gy0, gy1 + 1):
			for gx in range(gx0, gx1 + 1):
				if Vector2((gx + 0.5) * cw, (gy + 0.5) * ch).distance_to(lq) < R * 0.7:
					cells[gy * grid.x + gx] = true
	_last = p
	_dirty_upload = true
	_dust.position = p
	_dust.emitting = speed > 2.0
	Audio.scrub(clampf(speed / 40.0, 0.15, 1.0))
	if not cells.is_empty():
		scrubbed.emit(cells.keys(), speed)

## Efface la crasse sous la brosse (dégradé doux), dans le masque à demi-résolution.
func _stamp(lp: Vector2, R: float) -> void:
	var c := lp * MASK_SCALE
	var r := R * MASK_SCALE
	var x0 := maxi(0, int(c.x - r))
	var x1 := mini(_mask.get_width() - 1, int(c.x + r))
	var y0 := maxi(0, int(c.y - r))
	var y1 := mini(_mask.get_height() - 1, int(c.y + r))
	var a := _strength * 0.55
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			var d := Vector2(x, y).distance_to(c) / r
			if d < 1.0:
				var v := _mask.get_pixel(x, y).r - a * (1.0 - d * d)
				_mask.set_pixel(x, y, Color(maxf(v, 0.0), 0, 0))

## Une tache blanche là où le solvant a mangé la peinture.
func damage_at(cell: int) -> void:
	var cr := canvas_rect()
	var cx := (cell % grid.x + 0.5) / grid.x * _dmg.get_width()
	var cy := (int(cell / grid.x) + 0.5) / grid.y * _dmg.get_height()
	var r := float(_dmg.get_width()) / grid.x * 0.6
	for y in range(int(cy - r), int(cy + r) + 1):
		for x in range(int(cx - r), int(cx + r) + 1):
			if x >= 0 and y >= 0 and x < _dmg.get_width() and y < _dmg.get_height() and Vector2(x, y).distance_to(Vector2(cx, cy)) < r:
				_dmg.set_pixel(x, y, Color(1, 0, 0))
	_dmg_tex.update(_dmg)

func _process(_dt: float) -> void:
	if _dirty_upload:
		_mask_tex.update(_mask)
		_dirty_upload = false

## La toile est propre : la dernière crasse fond, le verdict tombe.
func reveal() -> void:
	revealed = true
	_down = false
	_dust.emitting = false
	Audio.scrub(0.0)
	mouse_default_cursor_shape = Control.CURSOR_ARROW
	var tw := create_tween()
	tw.tween_method(func(v): _mat.set_shader_parameter("reveal", v), 0.0, 1.0, 0.35)
	queue_redraw()

func set_draggable(on: bool) -> void:
	draggable = on
	mouse_default_cursor_shape = Control.CURSOR_DRAG if on else Control.CURSOR_ARROW
	queue_redraw()

## Une image de la toile nettoyée (pour la glisser vers sa destination).
func snapshot_texture() -> Texture2D:
	return tex

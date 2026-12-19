class_name LivingDecor
extends Control
## Un décor peint qui vit. Le tableau est déformé par zones (shaders/living.gdshader) :
## les têtes oscillent, les épaules respirent, les palettes montent, les flammes vacillent.
## Les pièces qui bougent beaucoup (le bras du commissaire-priseur) sont des découpes
## posées sur une image « nettoyée ». S'y ajoutent la fumée et la poussière dans la lumière.
##
## Une zone : {c: centre, r: rayons, kind, amp, speed, phase, pivot}. Les kinds :
##   sway    la tête se balance (rotation autour du cou)
##   breath  le buste respire (petit décalage vertical)
##   bob     un objet monte et descend
##   flicker une flamme ou une lampe vacille (lumière)
## Les zones nommées (« seats », « paddles ») peuvent être pilotées : lever une palette,
## éclairer ou assombrir un rival, le rendre nerveux.

const SHADER := preload("res://shaders/living.gdshader")
const MAX_ZONES := 32

var zones: Array[Dictionary] = []
var named: Dictionary = {}          # nom -> index dans zones
var stir := 0.0                     # agitation de la foule (0-1), retombe toute seule
var reduce_motion := false
var _t := 0.0
var _pic: TextureRect
var _mat: ShaderMaterial
var _arm: TextureRect
var _arm_angle := 0.0
var _move := PackedVector4Array()
var _zone := PackedVector4Array()
var _pivot := PackedVector2Array()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## Construit le décor : l'image (déjà nettoyée si des découpes s'y posent).
func setup(tex: Texture2D) -> void:
	_pic = TextureRect.new()
	_pic.texture = tex
	_pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_pic.stretch_mode = TextureRect.STRETCH_SCALE
	_pic.size = Vector2(1920, 1080)
	_pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_pic.material = _mat
	add_child(_pic)
	reduce_motion = Juice.setting("reduce_motion", false)

func add_zone(z: Dictionary, zone_name := "") -> void:
	if zones.size() >= MAX_ZONES:
		return
	var d := {"amp": 1.0, "speed": 1.0, "phase": randf() * TAU, "lift": 0.0, "light": 0.0,
		"nerve": 0.0, "pivot": z.c + Vector2(0, z.r.y * 0.8)}
	d.merge(z, true)
	if zone_name != "":
		named[zone_name] = zones.size()
	zones.append(d)

## Une découpe qui pivote (le bras et son marteau).
func add_arm(tex: Texture2D, pos: Vector2, pivot: Vector2) -> void:
	_arm = TextureRect.new()
	_arm.texture = tex
	_arm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_arm.position = pos
	_arm.pivot_offset = pivot - pos
	add_child(_arm)

func add_smoke(at: Vector2, amount := 10, spread := 18.0) -> void:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = amount
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.direction = Vector2(0.15, -1)
	p.spread = spread
	p.gravity = Vector2(4, -6)
	p.initial_velocity_min = 10
	p.initial_velocity_max = 22
	p.angular_velocity_min = -12
	p.angular_velocity_max = 12
	p.scale_amount_min = 0.25
	p.scale_amount_max = 0.6
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.4))
	sc.add_point(Vector2(1, 1.6))
	p.scale_amount_curve = sc
	p.texture = _soft_dot(64)
	var g := Gradient.new()
	g.set_color(0, Color(0.85, 0.8, 0.72, 0.0))
	g.add_point(0.15, Color(0.85, 0.8, 0.72, 0.16))
	g.set_color(1, Color(0.85, 0.8, 0.72, 0.0))
	p.color_ramp = g
	add_child(p)

## Poussière qui flotte dans un faisceau de lumière.
func add_dust(area: Rect2, amount := 40) -> void:
	var p := CPUParticles2D.new()
	p.position = area.get_center()
	p.amount = amount
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = area.size / 2
	p.direction = Vector2(0.3, 1)
	p.spread = 180
	p.gravity = Vector2.ZERO
	p.initial_velocity_min = 2
	p.initial_velocity_max = 7
	p.scale_amount_min = 0.03
	p.scale_amount_max = 0.08
	p.texture = _soft_dot(32)
	var g := Gradient.new()
	g.set_color(0, Color(1, 0.9, 0.7, 0.0))
	g.add_point(0.5, Color(1, 0.92, 0.75, 0.55))
	g.set_color(1, Color(1, 0.9, 0.7, 0.0))
	p.color_ramp = g
	var m := CanvasItemMaterial.new()
	m.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	p.material = m
	add_child(p)

static func _soft_dot(px: int) -> Texture2D:
	var t := GradientTexture2D.new()
	t.width = px
	t.height = px
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 1))
	g.set_color(1, Color(1, 1, 1, 0))
	t.gradient = g
	return t

# --- Commandes -------------------------------------------------------------------------

## Coup de marteau : le bras recule, frappe, revient. `on_hit` est appelé à l'impact.
func strike(on_hit: Callable = Callable()) -> void:
	if _arm == null:
		if on_hit.is_valid(): on_hit.call()
		return
	var tw := create_tween()
	tw.tween_property(self, "_arm_angle", 0.18, 0.16).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_arm_angle", -0.95, 0.08).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	if on_hit.is_valid():
		tw.tween_callback(on_hit)
	tw.tween_property(self, "_arm_angle", -0.85, 0.06)
	tw.tween_interval(0.35)
	tw.tween_property(self, "_arm_angle", 0.0, 0.6).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	stir = 1.0

## Le commissaire-priseur pointe son marteau vers la salle (« une fois… »).
func gesture() -> void:
	if _arm == null: return
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "_arm_angle", -0.3, 0.22).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_arm_angle", 0.0, 0.5).set_ease(Tween.EASE_IN_OUT)

## Lever (1) ou baisser (0) une palette ou un rival nommé.
func lift(zone_name: String, v: float, t := 0.25) -> void:
	var i: int = named.get(zone_name, -1)
	if i < 0: return
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_method(func(x): zones[i].lift = x, zones[i].lift, v, t)

## Éclairer (+) ou plonger dans l'ombre (-) une zone.
func light(zone_name: String, v: float, t := 0.4) -> void:
	var i: int = named.get(zone_name, -1)
	if i < 0: return
	var tw := create_tween()
	tw.tween_method(func(x): zones[i].light = x, zones[i].light, v, t)

## Nervosité d'un rival (0-1) : la tête bouge plus vite et plus sec.
func nerve(zone_name: String, v: float) -> void:
	var i: int = named.get(zone_name, -1)
	if i >= 0: zones[i].nerve = v

func agitate(v := 0.6) -> void:
	stir = maxf(stir, v)

# --- Animation -------------------------------------------------------------------------

func _process(dt: float) -> void:
	if _mat == null: return
	_t += dt
	stir = move_toward(stir, 0.0, dt * 0.45)
	var calm := 0.35 if reduce_motion else 1.0
	_move.resize(zones.size())
	_zone.resize(zones.size())
	_pivot.resize(zones.size())
	for i in zones.size():
		var z: Dictionary = zones[i]
		var s: float = z.speed * (1.0 + z.nerve * 2.2 + stir * 0.8)
		var a: float = z.amp * calm * (1.0 + stir * 1.5 + z.nerve)
		var ph: float = _t * s + z.phase
		var m := Vector4.ZERO
		match z.kind:
			"sway":
				m.z = (sin(ph) * 0.6 + sin(ph * 2.3) * 0.25) * 0.035 * a
				m.x = sin(ph * 0.7) * 1.6 * a
				m.y = -z.lift * 14.0
			"breath":
				m.y = sin(ph) * 1.6 * a
			"bob":
				m.y = sin(ph) * 2.0 * a - z.lift * 46.0
				m.z = sin(ph * 0.8) * 0.03 * a
			"flicker":
				m.w = (sin(ph * 7.0) * 0.5 + sin(ph * 13.0) * 0.3 + sin(ph * 2.0) * 0.2) * 0.07 * z.amp
		m.w += z.light
		_move[i] = m
		_zone[i] = Vector4(z.c.x, z.c.y, z.r.x, z.r.y)
		_pivot[i] = z.pivot
	_mat.set_shader_parameter("count", zones.size())
	_mat.set_shader_parameter("zone", _zone)
	_mat.set_shader_parameter("move", _move)
	_mat.set_shader_parameter("pivot", _pivot)
	if _arm:
		_arm.rotation = _arm_angle + sin(_t * 1.3) * 0.02 * calm

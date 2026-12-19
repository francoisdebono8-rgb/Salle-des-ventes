class_name Grenier3D
extends SubViewportContainer
## Le grenier de l'oncle, rue de Seine, sous les toits : maquette 3D construite en code.
## Au fond, le mur de plâtre et l'œil-de-bœuf par où entre le soleil du soir (poussière
## dans le rayon). À gauche, l'étal : trois toiles encrassées posées sur un tréteau.
## Au centre, le chevalet sous l'ampoule. À droite, le mur vert et ses 12 cadres, le panneau
## d'outils au-dessus, la caisse « pour samedi » par terre. Devant à gauche, la trappe de
## l'escalier où attend le brocanteur. En haut, l'horloge de Vautrin.

const PLASTER := Color("c4ad86")
const WALL_GREEN := Color("3a5a4c")
const EASEL_Z := 1.7
const WALL_COLS := 4
const WALL_ROWS := 3

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var _t := 0.0
var _mouse := Vector2.ZERO
var _cam_base := Vector3(0, 1.9, 8.6)
var _cam_target := Vector3(0, 1.85, 0)
var reduce_motion := false

## Les toiles de l'étal (3D), les cadres du mur, la caisse.
var lot_nodes: Array[Node3D] = []
var wall_frames: Array[MeshInstance3D] = []   # la toile de chaque cadre
var wall_points: Array[Vector3] = []
var crate_nodes: Array[Node3D] = []
var _crate_anchor := Vector3(2.9, 0, 2.6)
var dealer: Figure3D
var vautrin: Figure3D
var _hand: Node3D
var _bulb: OmniLight3D
var _easel: Node3D
var _easel_ledge: Node3D
var _easel_clamp: Node3D
var _easel_rect := Rect2()

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	reduce_motion = Juice.setting("reduce_motion", false)
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/painted.gdshader")
	material = pm
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	viewport.own_world_3d = true
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	camera = Camera3D.new()
	camera.fov = 56
	camera.position = _cam_base
	world.add_child(camera)
	camera.look_at(_cam_target)
	_environment()
	_room()
	_window()
	_wall_of_frames()
	_tool_board()
	_clock()
	_easel_build()
	_trestle()
	_crate()
	_stairs_and_dealer()
	_clutter()
	_lights()

# --- Lumière et air ---------------------------------------------------------------------

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("2a1d14")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b39a7a")
	env.ambient_light_energy = 0.75
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.6
	env.glow_bloom = 0.05
	env.glow_hdr_threshold = 1.2
	env.fog_enabled = true
	env.fog_light_color = Color("8a6a48")
	env.fog_density = 0.008
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

func _lights() -> void:
	# Le soleil du soir par l'œil-de-bœuf.
	var sun := DirectionalLight3D.new()
	sun.light_color = Color("ffcf96")
	sun.light_energy = 1.0
	sun.directional_shadow_max_distance = 16.0
	sun.shadow_blur = 1.5
	sun.shadow_enabled = true
	world.add_child(sun)
	sun.look_at_from_position(Vector3(-3.3, 3.1, -1.0), Vector3(-0.4, 0.4, 2.6))
	# L'ampoule nue au-dessus du chevalet.
	var wire := Mat3D.color(Color("1a1410"), 0.6)
	Mat3D.cyl(world, 0.006, 0.006, 1.6, Vector3(0.05, 4.1, EASEL_Z + 0.2), wire)
	Mat3D.cyl(world, 0.035, 0.035, 0.08, Vector3(0.05, 3.28, EASEL_Z + 0.2), Mat3D.color(Color("2a2420"), 0.4, 0.5))
	Mat3D.sphere(world, 0.06, Vector3(0.05, 3.2, EASEL_Z + 0.2), Mat3D.emissive(Color("ffd9a0"), 6.0), Vector3(1, 1.2, 1))
	_bulb = OmniLight3D.new()
	_bulb.position = Vector3(0.05, 3.1, EASEL_Z + 0.25)
	_bulb.light_color = Color("ffcf90")
	_bulb.light_energy = 2.2
	_bulb.omni_range = 6.5
	_bulb.shadow_enabled = true
	world.add_child(_bulb)
	var fill := OmniLight3D.new()
	fill.position = Vector3(1.5, 2.2, 5.5)
	fill.light_color = Color("ffe2c0")
	fill.light_energy = 0.9
	fill.omni_range = 10.0
	world.add_child(fill)
	var green_lamp := OmniLight3D.new()
	green_lamp.position = Vector3(3.7, 3.4, 1.3)
	green_lamp.light_color = Color("ffe6c0")
	green_lamp.light_energy = 1.2
	green_lamp.omni_range = 4.0
	world.add_child(green_lamp)

# --- La pièce ------------------------------------------------------------------------------

func _room() -> void:
	# Plancher de lattes.
	for i in 22:
		var x := -6.6 + i * 0.6
		var c := Color("8a6440").darkened(0.08 * (i % 3)).lightened(0.03 * (i % 2))
		Mat3D.box(world, Vector3(0.58, 0.05, 9.0), Vector3(x, -0.025, 4.2), Mat3D.color(c, 0.75))
	var plaster := Mat3D.color(PLASTER, 0.95)
	# Mur du fond (pignon) et murs bas des côtés.
	Mat3D.box(world, Vector3(13.4, 5.2, 0.2), Vector3(0, 2.6, -0.1), plaster)
	for sx in [-1.0, 1.0]:
		Mat3D.box(world, Vector3(0.2, 3.3, 9), Vector3(6.7 * sx, 1.65, 4.3), plaster)
		# Pans du toit, lambrissés, et chevrons.
		var slope := Node3D.new()
		slope.position = Vector3(5.2 * sx, 4.05, 4.3)
		slope.rotation = Vector3(0, 0, -0.62 * sx)
		world.add_child(slope)
		Mat3D.box(slope, Vector3(3.6, 0.08, 9), Vector3.ZERO, Mat3D.color(Color("9a7650"), 0.85))
		for z in range(0, 9, 1):
			Mat3D.box(slope, Vector3(3.6, 0.16, 0.12), Vector3(0, -0.1, float(z) - 0.2), Mat3D.dark_wood())
	# Plinthe.
	Mat3D.box(world, Vector3(13.4, 0.16, 0.04), Vector3(0, 0.08, 0.02), Mat3D.dark_wood())
	# La grosse poutre (entrait) et deux poteaux.
	Mat3D.box(world, Vector3(13.4, 0.3, 0.32), Vector3(0, 4.55, 0.4), Mat3D.dark_wood())
	for sx in [-1.0, 1.0]:
		Mat3D.box(world, Vector3(0.26, 4.6, 0.26), Vector3(6.1 * sx, 2.3, 0.45), Mat3D.dark_wood())
		var brace := Mat3D.box(world, Vector3(0.18, 1.3, 0.18), Vector3(5.65 * sx, 4.05, 0.45), Mat3D.dark_wood())
		brace.rotation = Vector3(0, 0, 0.75 * sx)
	# Taches et coulures sur le plâtre (un vieux grenier).
	for p in [Vector3(-1.6, 3.9, 0.01), Vector3(1.3, 0.6, 0.01), Vector3(-5.2, 1.0, 0.01)]:
		var stain := Mat3D.cyl(world, 0.5, 0.5, 0.005, p, Mat3D.color(PLASTER.darkened(0.12), 1.0), 24)
		stain.rotation = Vector3(PI / 2, 0, 0)
		stain.scale = Vector3(1.4, 1, 0.8)

func _window() -> void:
	# L'œil-de-bœuf : le ciel du soir sur les toits de Paris.
	var c := Vector3(-3.3, 3.15, 0.0)
	var sky := Mat3D.emissive(Color("f08a4a"), 1.1)
	var disk := Mat3D.cyl(world, 0.78, 0.78, 0.04, c + Vector3(0, 0, 0.02), sky, 40)
	disk.rotation = Vector3(PI / 2, 0, 0)
	# Toits et cheminées en ombre chinoise dans la vitre.
	var roof := Mat3D.color(Color("3a2a2a"), 0.9)
	Mat3D.box(world, Vector3(1.5, 0.35, 0.02), c + Vector3(0, -0.5, 0.05), roof)
	Mat3D.box(world, Vector3(0.6, 0.3, 0.02), c + Vector3(-0.35, -0.25, 0.05), roof)
	Mat3D.box(world, Vector3(0.08, 0.22, 0.02), c + Vector3(0.25, -0.2, 0.05), roof)
	Mat3D.box(world, Vector3(0.08, 0.16, 0.02), c + Vector3(0.38, -0.24, 0.05), roof)
	var dome := Mat3D.sphere(world, 0.18, c + Vector3(0.35, -0.42, 0.05), roof, Vector3(1, 1, 0.1))
	dome.position.y += 0.05
	var ring := Mat3D.torus(world, 0.78, 0.9, c + Vector3(0, 0, 0.06), Mat3D.dark_wood())
	ring.rotation = Vector3(PI / 2, 0, 0)
	Mat3D.box(world, Vector3(1.56, 0.05, 0.05), c + Vector3(0, 0, 0.08), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(0.05, 1.56, 0.05), c + Vector3(0, 0, 0.08), Mat3D.dark_wood())
	# Le rayon de soleil et sa poussière.
	var beam := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 1.0
	var from := c + Vector3(0, 0, 0.1)
	var to := Vector3(-0.6, 0.0, 3.0)
	cm.height = from.distance_to(to)
	beam.mesh = cm
	beam.material_override = Mat3D.beam(Color("ffd49a"), 0.045)
	world.add_child(beam)
	beam.position = (from + to) / 2
	beam.look_at(to)
	beam.rotate_object_local(Vector3.RIGHT, -PI / 2)
	var dust := CPUParticles3D.new()
	dust.amount = 90
	dust.lifetime = 8.0
	dust.preprocess = 8.0
	dust.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	dust.emission_box_extents = Vector3(1.2, 1.4, 1.4)
	dust.gravity = Vector3(0, -0.01, 0)
	dust.initial_velocity_min = 0.01
	dust.initial_velocity_max = 0.05
	dust.direction = Vector3(0.3, 0.2, 0.2)
	dust.spread = 180
	dust.scale_amount_min = 0.6
	dust.scale_amount_max = 1.4
	var qm := QuadMesh.new()
	qm.size = Vector2(0.012, 0.012)
	var dm := StandardMaterial3D.new()
	dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	dm.albedo_color = Color(1.0, 0.9, 0.7, 0.8)
	qm.material = dm
	dust.mesh = qm
	dust.position = (from + to) / 2
	world.add_child(dust)

func _wall_of_frames() -> void:
	# Le mur vert de l'oncle : 12 cadres, vides au départ (« ? »).
	Mat3D.box(world, Vector3(3.9, 2.45, 0.05), Vector3(3.75, 2.1, 0.03), Mat3D.color(WALL_GREEN, 0.95))
	Mat3D.box(world, Vector3(4.0, 0.06, 0.08), Vector3(3.75, 3.35, 0.06), Mat3D.gold())
	Mat3D.box(world, Vector3(4.0, 0.06, 0.08), Vector3(3.75, 0.86, 0.06), Mat3D.dark_gold())
	for r in WALL_ROWS:
		for col in WALL_COLS:
			var p := Vector3(2.3 + col * 0.96, 2.85 - r * 0.76, 0.08)
			var fr := Node3D.new()
			fr.position = p
			world.add_child(fr)
			var g := Mat3D.gold()
			var w := 0.74
			var h := 0.56
			var b := 0.06
			Mat3D.box(fr, Vector3(w, b, 0.05), Vector3(0, h / 2 - b / 2, 0), g)
			Mat3D.box(fr, Vector3(w, b, 0.05), Vector3(0, -h / 2 + b / 2, 0), g)
			Mat3D.box(fr, Vector3(b, h, 0.05), Vector3(-w / 2 + b / 2, 0, 0), g)
			Mat3D.box(fr, Vector3(b, h, 0.05), Vector3(w / 2 - b / 2, 0, 0), g)
			var canvas := MeshInstance3D.new()
			var q := QuadMesh.new()
			q.size = Vector2(w - b * 2, h - b * 2)
			canvas.mesh = q
			canvas.position = Vector3(0, 0, 0.005)
			canvas.material_override = _empty_frame_mat()
			fr.add_child(canvas)
			var mark := Label3D.new()
			mark.text = "?"
			mark.font = UI.F_DISPLAY
			mark.font_size = 96
			mark.pixel_size = 0.002
			mark.modulate = Color(0.9, 0.86, 0.75, 0.35)
			mark.outline_size = 0
			mark.position = Vector3(0, 0, 0.012)
			mark.name = "Mark"
			fr.add_child(mark)
			wall_frames.append(canvas)
			wall_points.append(p)

func _empty_frame_mat() -> StandardMaterial3D:
	return Mat3D.color(WALL_GREEN.darkened(0.35), 0.95)

func _tool_board() -> void:
	# Panneau perforé au-dessus du mur vert : les outils y ont leur silhouette.
	Mat3D.box(world, Vector3(2.9, 0.78, 0.04), Vector3(3.75, 3.85, 0.03), Mat3D.color(Color("b89a6a"), 0.9))
	for i in 14:
		for j in 4:
			var hole := Mat3D.cyl(world, 0.012, 0.012, 0.01, Vector3(2.4 + i * 0.2, 3.56 + j * 0.19, 0.055), Mat3D.color(Color("3a2a1a"), 1.0), 8)
			hole.rotation = Vector3(PI / 2, 0, 0)

func _clock() -> void:
	# L'horloge de Vautrin : cadran crème, zone rouge, une aiguille.
	var c := Vector3(-0.95, 3.75, 0.05)
	var face := Mat3D.cyl(world, 0.42, 0.42, 0.06, c, Mat3D.color(Color("efe3c8"), 0.6), 48)
	face.rotation = Vector3(PI / 2, 0, 0)
	var rim := Mat3D.torus(world, 0.42, 0.48, c + Vector3(0, 0, 0.02), Mat3D.dark_wood())
	rim.rotation = Vector3(PI / 2, 0, 0)
	# Zone rouge : de 330° à 360° (un quartier de cadran).
	for k in 8:
		var a := deg_to_rad(330.0 + k * 3.75)
		var seg := Mat3D.box(world, Vector3(0.05, 0.34, 0.01), c + Vector3(sin(a) * 0.2, cos(a) * 0.2, 0.035), Mat3D.color(Color("e0412b"), 0.6))
		seg.rotation = Vector3(0, 0, -a)
	for k in 12:
		var a := TAU * k / 12.0
		Mat3D.box(world, Vector3(0.02, 0.06, 0.01), c + Vector3(sin(a) * 0.36, cos(a) * 0.36, 0.04), Mat3D.color(Color("2b1a12"), 0.5)).rotation = Vector3(0, 0, -a)
	_hand = Node3D.new()
	_hand.position = c + Vector3(0, 0, 0.05)
	world.add_child(_hand)
	Mat3D.box(_hand, Vector3(0.035, 0.34, 0.01), Vector3(0, 0.15, 0), Mat3D.color(Color("1b1714"), 0.4))
	Mat3D.cyl(world, 0.03, 0.03, 0.03, c + Vector3(0, 0, 0.06), Mat3D.gold()).rotation = Vector3(PI / 2, 0, 0)

func _easel_build() -> void:
	_easel = Node3D.new()
	_easel.position = Vector3(0, 0, EASEL_Z)
	world.add_child(_easel)
	var wood := Mat3D.color(Color("7a5434"), 0.7)
	for sx in [-1.0, 1.0]:
		var leg := Mat3D.box(_easel, Vector3(0.07, 2.9, 0.07), Vector3(0.48 * sx, 1.4, 0), wood)
		leg.rotation = Vector3(0, 0, 0.1 * sx)
	var back := Mat3D.box(_easel, Vector3(0.07, 2.6, 0.07), Vector3(0, 1.2, 0.55), wood)
	back.rotation = Vector3(-0.3, 0, 0)
	Mat3D.box(_easel, Vector3(0.06, 2.6, 0.05), Vector3(0, 1.6, -0.03), wood)
	_easel_ledge = Node3D.new()
	_easel.add_child(_easel_ledge)
	Mat3D.box(_easel_ledge, Vector3(1.3, 0.05, 0.16), Vector3(0, 0, 0.0), wood)
	Mat3D.box(_easel_ledge, Vector3(1.3, 0.06, 0.03), Vector3(0, 0.04, -0.07), wood)
	_easel_clamp = Node3D.new()
	_easel.add_child(_easel_clamp)
	Mat3D.box(_easel_clamp, Vector3(0.22, 0.06, 0.12), Vector3.ZERO, wood)
	# Tabouret, pots et chiffons à côté du chevalet.
	var stool := Vector3(1.05, 0, EASEL_Z + 0.35)
	Mat3D.cyl(world, 0.22, 0.22, 0.05, stool + Vector3(0, 0.62, 0), Mat3D.dark_wood())
	for k in 3:
		var a := TAU * k / 3.0
		Mat3D.box(world, Vector3(0.04, 0.62, 0.04), stool + Vector3(cos(a) * 0.15, 0.31, sin(a) * 0.15), Mat3D.dark_wood())
	Mat3D.cyl(world, 0.05, 0.06, 0.18, stool + Vector3(-0.08, 0.74, 0), Mat3D.color(Color("2e6b4f"), 0.3, 0.2))
	Mat3D.cyl(world, 0.06, 0.06, 0.12, stool + Vector3(0.09, 0.71, 0.05), Mat3D.color(Color("c9b48a"), 0.5))
	Mat3D.sphere(world, 0.11, stool + Vector3(0.02, 0.68, -0.1), Mat3D.cloth(Color("d8ccb0")), Vector3(1.3, 0.4, 1.0))

## Place le chevalet pour qu'il porte la toile dessinée en 2D dans `rect` (pixels d'écran).
func easel_fit(rect: Rect2) -> void:
	_easel_rect = rect
	_apply_easel()

func _apply_easel() -> void:
	if _easel_rect.size == Vector2.ZERO: return
	var rect := _easel_rect
	var bottom := _on_plane(Vector2(rect.get_center().x, rect.end.y + 6), EASEL_Z)
	var top := _on_plane(Vector2(rect.get_center().x, rect.position.y - 4), EASEL_Z)
	_easel_ledge.position = Vector3(bottom.x, bottom.y - 0.03, 0.05)
	_easel_clamp.position = Vector3(top.x, top.y + 0.03, 0.04)

func _on_plane(screen: Vector2, z: float) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var t := (z - from.z) / dir.z
	return from + dir * t

func _trestle() -> void:
	# Le tréteau de l'étal, à gauche, et une ardoise « ce matin tu chines à ».
	var x0 := -3.4
	var z0 := 0.9
	Mat3D.box(world, Vector3(3.6, 0.06, 0.5), Vector3(x0, 0.62, z0), Mat3D.color(Color("6a4a30"), 0.75))
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var leg := Mat3D.box(world, Vector3(0.05, 0.66, 0.05), Vector3(x0 + 1.6 * sx, 0.31, z0 + 0.18 * sz), Mat3D.dark_wood())
			leg.rotation = Vector3(0.12 * sz, 0, 0)

## Les trois lots de l'étal : chacun dans son cadre, sous sa crasse.
func set_etal(lots: Array) -> void:
	for n in lot_nodes: n.queue_free()
	lot_nodes.clear()
	for i in lots.size():
		lot_nodes.append(_lot_node(lots[i], lot_anchor(i)))

func lot_anchor(i: int) -> Vector3:
	return Vector3(-4.6 + i * 1.2, 0.66, 0.85)

func _lot_node(lot: Dictionary, at: Vector3) -> Node3D:
	var n := Node3D.new()
	n.position = at
	n.rotation = Vector3(-0.16, 0, 0)
	world.add_child(n)
	var land: bool = lot.get("landscape", true)
	if int(lot.tier) == 2:
		var tex := CrouteArt.texture_for(lot)
		land = tex.get_width() >= tex.get_height()
	var w := 0.92 if land else 0.7
	var h := 0.7 if land else 0.92
	_frame3d(n, w, h, String(lot.frame), Vector3(0, h / 2, 0))
	var q := QuadMesh.new()
	q.size = Vector2(w - 0.1, h - 0.1)
	var canvas := MeshInstance3D.new()
	canvas.mesh = q
	canvas.position = Vector3(0, h / 2, 0.01)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/grime3d.gdshader")
	m.set_shader_parameter("painting", CrouteArt.texture_for(lot))
	m.set_shader_parameter("level", float(lot.dirt))
	m.set_shader_parameter("seed", float(int(lot.art_seed) % 97))
	canvas.material_override = m
	n.add_child(canvas)
	return n

## Un cadre en 3D selon sa richesse : nu (simple baguette), bois, doré, baroque.
func _frame3d(parent: Node3D, w: float, h: float, kind: String, c: Vector3) -> void:
	var mat: Material
	var b := 0.05
	match kind:
		"nu": mat = Mat3D.color(Color("cdb894"), 0.8); b = 0.025
		"bois": mat = Mat3D.color(Color("7a5030"), 0.7)
		"dore": mat = Mat3D.gold(); b = 0.065
		_: mat = Mat3D.gold(); b = 0.09
	Mat3D.box(parent, Vector3(w, b, 0.05), c + Vector3(0, h / 2 - b / 2, 0), mat)
	Mat3D.box(parent, Vector3(w, b, 0.05), c + Vector3(0, -h / 2 + b / 2, 0), mat)
	Mat3D.box(parent, Vector3(b, h, 0.05), c + Vector3(-w / 2 + b / 2, 0, 0), mat)
	Mat3D.box(parent, Vector3(b, h, 0.05), c + Vector3(w / 2 - b / 2, 0, 0), mat)
	if kind == "baroque":
		for corner in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			Mat3D.sphere(parent, 0.05, c + Vector3(corner.x * (w / 2 - 0.04), corner.y * (h / 2 - 0.04), 0.03), mat)

func _crate() -> void:
	var a := _crate_anchor
	var wood := Mat3D.color(Color("9a7044"), 0.8)
	Mat3D.box(world, Vector3(1.7, 0.05, 0.7), a + Vector3(0, 0.03, 0), wood)
	Mat3D.box(world, Vector3(1.7, 0.42, 0.04), a + Vector3(0, 0.23, 0.34), wood)
	Mat3D.box(world, Vector3(1.7, 0.42, 0.04), a + Vector3(0, 0.23, -0.34), wood)
	for sx in [-1.0, 1.0]:
		Mat3D.box(world, Vector3(0.04, 0.42, 0.7), a + Vector3(0.83 * sx, 0.23, 0), wood)
	for sx in [-1.0, 1.0]:
		Mat3D.box(world, Vector3(0.03, 0.36, 0.66), a + Vector3(0.28 * sx, 0.2, 0), wood)
	var stencil := Label3D.new()
	stencil.text = "SAMEDI · DROUOT"
	stencil.font = UI.F_DISPLAY
	stencil.font_size = 56
	stencil.pixel_size = 0.0035
	stencil.modulate = Color(0.16, 0.1, 0.06, 0.85)
	stencil.outline_size = 0
	stencil.position = a + Vector3(0, 0.24, 0.365)
	stencil.shaded = true
	world.add_child(stencil)

## Les toiles gardées pour la vente, debout dans la caisse.
func set_crate(items: Array) -> void:
	for n in crate_nodes: n.queue_free()
	crate_nodes.clear()
	for i in items.size():
		var c: Dictionary = items[i]
		var n := Node3D.new()
		n.position = _crate_anchor + Vector3(-0.56 + i * 0.56, 0.1, 0)
		n.rotation = Vector3(-0.08, 0.04 * (i - 1), 0)
		world.add_child(n)
		var tex := CrouteArt.texture_for(c)
		var land := tex.get_width() >= tex.get_height()
		var w := 0.5 if land else 0.4
		var h := 0.4 if land else 0.52
		_frame3d(n, w, h, String(c.frame), Vector3(0, h / 2, 0))
		var q := QuadMesh.new()
		q.size = Vector2(w - 0.08, h - 0.08)
		var cm := MeshInstance3D.new()
		cm.mesh = q
		cm.position = Vector3(0, h / 2, 0.01)
		cm.material_override = Mat3D.painting(tex)
		n.add_child(cm)
		crate_nodes.append(n)

func _stairs_and_dealer() -> void:
	# La trappe de l'escalier, devant à gauche, avec sa rambarde.
	var a := Vector3(-4.3, 0, 3.4)
	Mat3D.box(world, Vector3(1.6, 0.02, 1.2), a + Vector3(0, 0.005, 0), Mat3D.color(Color("120c08"), 1.0))
	for k in 3:
		Mat3D.box(world, Vector3(1.4, 0.04, 0.3), a + Vector3(0, -0.15 - k * 0.2, -0.35 + k * 0.3), Mat3D.wood())
	Mat3D.box(world, Vector3(0.05, 0.9, 0.05), a + Vector3(0.8, 0.45, -0.6), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(0.05, 0.9, 0.05), a + Vector3(0.8, 0.45, 0.6), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(0.05, 0.05, 1.25), a + Vector3(0.8, 0.9, 0), Mat3D.dark_wood())
	# Le brocanteur, casquette et tablier, qui monte voir ce que tu as.
	dealer = Figure3D.new()
	dealer.seated = false
	dealer.legs = true
	dealer.hat = "casquette"
	dealer.coat = Color("6a5a3e")
	dealer.hat_color = Color("2e4a38")
	dealer.hair = Color("5a4a3a")
	dealer.face = true
	world.add_child(dealer)
	dealer.build()
	dealer.position = a + Vector3(0.1, -0.3, 0.1)
	dealer.rotation = Vector3(0, PI + 0.5, 0)
	dealer.look_at_world_x(0.0)
	# Vautrin attend en bas, invisible tant qu'il ne monte pas.
	vautrin = Figure3D.new()
	vautrin.seated = false
	vautrin.legs = true
	vautrin.hat = "melon"
	vautrin.coat = Color("16161a")
	vautrin.hat_color = Color("0e0e10")
	vautrin.face = true
	world.add_child(vautrin)
	vautrin.build()
	vautrin.scale = Vector3.ONE * 1.08
	vautrin.position = a + Vector3(-0.2, -1.8, 0.2)
	vautrin.rotation = Vector3(0, PI + 0.3, 0)
	vautrin.visible = false

func _clutter() -> void:
	# Une malle, des cadres vides contre le mur, un tapis roulé : le grenier d'un marchand.
	var trunk := Vector3(5.2, 0, 3.6)
	Mat3D.box(world, Vector3(1.0, 0.55, 0.6), trunk + Vector3(0, 0.28, 0), Mat3D.color(Color("5a3a24"), 0.7))
	Mat3D.box(world, Vector3(1.02, 0.12, 0.62), trunk + Vector3(0, 0.6, 0), Mat3D.color(Color("4a2e1c"), 0.7))
	for sx in [-0.3, 0.3]:
		Mat3D.box(world, Vector3(0.05, 0.68, 0.64), trunk + Vector3(sx, 0.33, 0), Mat3D.color(Color("8a7a5a"), 0.4, 0.6))
	for k in 4:
		var f := Node3D.new()
		f.position = Vector3(-5.8 + k * 0.08, 0, 1.6 + k * 0.18)
		f.rotation = Vector3(0, 1.45, -0.18)
		world.add_child(f)
		_frame3d(f, 0.9 - k * 0.12, 0.7 - k * 0.08, ["dore", "bois", "nu", "baroque"][k], Vector3(0, 0.4, 0))
	var rug := Mat3D.cyl(world, 0.16, 0.16, 2.2, Vector3(5.6, 0.16, 1.4), Mat3D.cloth(Color("7a2a2a")))
	rug.rotation = Vector3(PI / 2, 0.3, 0)

# --- Commandes ----------------------------------------------------------------------------

## L'aiguille de l'horloge : 0 = l'échéance commence, 1 = elle touche le rouge.
## Cadrages de la caméra : la pièce entière, le chevalet (on frotte), le mur (on accroche).
const POSES := {
	"room": [Vector3(0, 1.9, 8.6), Vector3(0, 1.85, 0), 56.0],
	"easel": [Vector3(0, 1.8, 5.2), Vector3(0, 1.72, 0), 50.0],
}
var _focus_k := 0.0
var _focus_tw: Tween

## Glisse la caméra vers un cadrage. Renvoie le tween (à attendre si besoin).
func focus(what: String, dur := 0.75) -> Tween:
	var pose: Array
	if what == "wall":
		var c := Vector3.ZERO
		for p in wall_points: c += p
		c /= maxf(1.0, wall_points.size())
		pose = [c + Vector3(-0.4, 0.1, 4.2), c, 50.0]
	else:
		pose = POSES.get(what, POSES.room)
	if _focus_tw: _focus_tw.kill()
	_focus_tw = create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	if reduce_motion: dur = 0.01
	_focus_tw.tween_property(self, "_cam_base", pose[0], dur)
	_focus_tw.tween_property(self, "_cam_target", pose[1], dur)
	_focus_tw.tween_property(camera, "fov", pose[2], dur)
	_focus_tw.tween_property(self, "_focus_k", 0.0 if what == "room" else 1.0, dur)
	return _focus_tw

func set_clock(frac: float) -> void:
	_hand.rotation.z = -clampf(frac, 0.0, 1.0) * deg_to_rad(330.0)

## Accroche (ou décroche) un chef-d'œuvre dans un cadre du mur.
func set_wall(pids: Array) -> void:
	for i in wall_frames.size():
		var canvas := wall_frames[i]
		var mark: Label3D = canvas.get_parent().get_node("Mark")
		if i < pids.size():
			var p: PaintingData = Game.db.painting(StringName(pids[i]))
			canvas.material_override = Mat3D.painting(p.image) if p else _empty_frame_mat()
			mark.visible = false
		else:
			canvas.material_override = _empty_frame_mat()
			mark.visible = true

func screen_pos(p: Vector3) -> Vector2:
	return camera.unproject_position(p)

func screen_rect(points: Array) -> Rect2:
	var r := Rect2(screen_pos(points[0]), Vector2.ZERO)
	for p in points:
		r = r.expand(screen_pos(p))
	return r

func lot_rect(i: int) -> Rect2:
	var a := lot_anchor(i)
	return screen_rect([a + Vector3(-0.48, 0, 0), a + Vector3(0.48, 1.0, -0.1)])

func wall_rect() -> Rect2:
	return screen_rect([Vector3(1.8, 0.85, 0.05), Vector3(5.7, 3.35, 0.05)])

func wall_slot_screen(i: int) -> Vector2:
	return screen_pos(wall_points[clampi(i, 0, wall_points.size() - 1)])

func crate_rect() -> Rect2:
	var a := _crate_anchor
	return screen_rect([a + Vector3(-0.9, 0, 0.35), a + Vector3(0.9, 0.9, -0.35)])

func dealer_rect() -> Rect2:
	var a := dealer.global_position
	return screen_rect([a + Vector3(-0.5, 0, 0.3), a + Vector3(0.5, 1.9, -0.3)])

func clock_screen() -> Vector2:
	return screen_pos(Vector3(-0.95, 3.75, 0.05))

func board_rect() -> Rect2:
	return screen_rect([Vector3(2.3, 3.46, 0.05), Vector3(5.2, 4.24, 0.05)])

## Vautrin monte l'escalier, regarde le mur, puis redescend.
func vautrin_visit(duration := 2.6) -> void:
	var a := Vector3(-4.3, 0, 3.4)
	vautrin.visible = true
	vautrin.position = a + Vector3(-0.2, -1.8, 0.2)
	vautrin.walking = 1.0
	var tw := create_tween()
	tw.tween_property(vautrin, "position", a + Vector3(0.4, 0.0, -0.2), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): vautrin.walking = 0.0; vautrin.look_at_world_x(3.7))
	tw.tween_interval(duration)
	tw.tween_callback(func(): vautrin.walking = 1.0)
	tw.tween_property(vautrin, "position", a + Vector3(-0.2, -1.8, 0.2), 0.9).set_trans(Tween.TRANS_SINE)
	tw.tween_callback(func(): vautrin.visible = false)

## Le brocanteur tend la main (il vient de payer).
func dealer_nod() -> void:
	dealer.startle()
	dealer.raise_paddle(true)
	get_tree().create_timer(0.7).timeout.connect(func(): dealer.raise_paddle(false))

func _process(dt: float) -> void:
	if camera == null: return
	_t += dt
	if not reduce_motion:
		var m := get_viewport().get_mouse_position() / Vector2(1920, 1080) - Vector2(0.5, 0.5)
		# Zoomé sur le chevalet, la caméra ne flotte plus : la toile reste sous la main.
		var calm := 1.0 - _focus_k
		_mouse = _mouse.lerp(m, dt * 1.5)
		camera.position = _cam_base + Vector3(_mouse.x * 0.12 + sin(_t * 0.25) * 0.03, -_mouse.y * 0.06 + sin(_t * 0.4) * 0.01, 0) * calm
		camera.look_at(_cam_target + Vector3(_mouse.x * 0.05, 0, 0) * calm)
	else:
		camera.position = _cam_base
		camera.look_at(_cam_target)
	_apply_easel()
	# L'ampoule vacille à peine.
	_bulb.light_energy = 2.2 * (1.0 + sin(_t * 13.0) * 0.015 + sin(_t * 31.0) * 0.01)

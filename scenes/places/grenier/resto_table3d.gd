class_name RestoTable3D
extends SubViewportContainer
## La table de restauration, vue de dessus : la toile au centre prend la moitié de l'écran,
## les vrais outils sont posés à droite, la lampe d'atelier éclaire tout. Rendu « peint ».
## La toile elle-même est dessinée en 2D par-dessus (ScrubCanvas) ; ici on pose son ombre
## et son châssis à l'endroit exact où elle apparaît.

const TOOLS := ["plumeau", "eponge", "coton", "scalpel", "pinceau"]

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var tool_nodes := {}          # id -> Node3D
var tool_rest := {}           # id -> Vector3 (position de repos sur la table)
var _bed: Node3D              # châssis + ombre sous la toile 2D
var _bed_rect := Rect2()
var _lamp: SpotLight3D
var _t := 0.0
var reduce_motion := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	reduce_motion = Juice.setting("reduce_motion", false)
	var pm := ShaderMaterial.new()
	pm.shader = preload("res://shaders/painted.gdshader")
	pm.set_shader_parameter("edge_threshold", 0.2)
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
	camera.fov = 38
	world.add_child(camera)
	camera.position = Vector3(0, 6.2, 2.9)
	camera.look_at(Vector3(0, 0, 0.15))
	_environment()
	_table()
	_bed_build()
	_tools()
	_props()
	_lights()

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1c120c")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("b09070")
	env.ambient_light_energy = 0.7
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 0.95
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.3
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

func _lights() -> void:
	# La lampe d'atelier, à gauche, penchée sur la toile.
	_lamp = SpotLight3D.new()
	_lamp.light_color = Color("ffdca8")
	_lamp.light_energy = 3.2
	_lamp.spot_range = 9.0
	_lamp.spot_angle = 48.0
	_lamp.spot_attenuation = 0.6
	_lamp.shadow_enabled = true
	world.add_child(_lamp)
	_lamp.look_at_from_position(Vector3(-2.6, 3.4, -1.2), Vector3(-0.3, 0, 0.2))
	var day := DirectionalLight3D.new()
	day.light_color = Color("fff0dc")
	day.light_energy = 0.55
	day.shadow_enabled = true
	world.add_child(day)
	day.look_at_from_position(Vector3(3, 6, -2), Vector3.ZERO)

# --- La table --------------------------------------------------------------------------

func _table() -> void:
	# Un plateau de chêne en larges planches, usé, avec ses taches.
	var planks := 7
	var w := 8.4
	var d := 5.2
	for i in planks:
		var z := -d / 2 + (i + 0.5) * d / planks
		var oak := ShaderMaterial.new()
		oak.shader = preload("res://shaders/oak.gdshader")
		oak.set_shader_parameter("seed", float(i) * 3.7)
		Mat3D.box(world, Vector3(w, 0.2, d / planks - 0.025), Vector3(0, -0.1, z), oak)
	# Taches de peinture et d'eau, et une règle en laiton.
	var spots := [[Vector3(2.6, 0.002, 1.6), 0.18, Color("7a2c1c")], [Vector3(-3.2, 0.002, -1.4), 0.12, Color("2e4a6a")],
		[Vector3(3.4, 0.002, -1.9), 0.25, Color("6a4a2a")], [Vector3(-2.9, 0.002, 1.9), 0.1, Color("c8a040")]]
	for s in spots:
		var m := Mat3D.cyl(world, s[1], s[1], 0.004, s[0], Mat3D.color(s[2], 0.5), 18)
		m.scale = Vector3(1.3, 1, 0.8)
	Mat3D.box(world, Vector3(2.6, 0.02, 0.12), Vector3(-0.4, 0.01, 2.15), Mat3D.color(Color("b8913e"), 0.4, 0.6), Vector3(0, deg_to_rad(4), 0))

## Le châssis et l'ombre de la toile, posés sous le dessin 2D.
func _bed_build() -> void:
	_bed = Node3D.new()
	world.add_child(_bed)
	var shadow := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1, 1)
	shadow.mesh = qm
	shadow.rotation_degrees = Vector3(-90, 0, 0)
	var sm := StandardMaterial3D.new()
	sm.albedo_color = Color(0, 0, 0, 0.45)
	sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sm
	shadow.name = "Shadow"
	_bed.add_child(shadow)

## Place l'ombre de la toile sous le rectangle 2D (pixels d'écran).
func bed_fit(rect: Rect2) -> void:
	_bed_rect = rect
	var a := _on_table(rect.position + Vector2(10, 14))
	var b := _on_table(rect.end + Vector2(10, 14))
	var s: MeshInstance3D = _bed.get_node("Shadow")
	s.position = (a + b) / 2 + Vector3(0, 0.003, 0)
	s.scale = Vector3(absf(b.x - a.x), absf(b.z - a.z), 1)

func _on_table(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var t := -from.y / dir.y
	return from + dir * t

func screen_pos(p: Vector3) -> Vector2:
	return camera.unproject_position(p)

# --- Les outils --------------------------------------------------------------------------

func _tools() -> void:
	var x := 3.05
	var zs := {"plumeau": -1.75, "eponge": -0.75, "coton": 0.15, "scalpel": 0.95, "pinceau": 1.7}
	for id in TOOLS:
		var n := Node3D.new()
		world.add_child(n)
		n.position = Vector3(x, 0, zs[id])
		tool_rest[id] = n.position
		tool_nodes[id] = n
		call("_tool_" + id, n)

func _tool_plumeau(n: Node3D) -> void:
	# Le plumeau : un manche de bois tourné et un bouquet de plumes d'autruche grises.
	var h := Mat3D.cyl(n, 0.045, 0.055, 1.0, Vector3(-0.35, 0.06, 0), Mat3D.color(Color("6a3a1c"), 0.5))
	h.rotation_degrees = Vector3(0, 0, 90)
	Mat3D.cyl(n, 0.07, 0.07, 0.08, Vector3(0.15, 0.07, 0), Mat3D.color(Color("b8913e"), 0.4, 0.6)).rotation_degrees = Vector3(0, 0, 90)
	for k in 9:
		var a := k * 0.7
		Mat3D.sphere(n, 0.17, Vector3(0.42 + 0.12 * cos(a), 0.12, 0.13 * sin(a)), Mat3D.color(Color("5a544c").lightened(0.06 * (k % 3)), 0.95), Vector3(1.6, 0.6, 1.0))

func _tool_eponge(n: Node3D) -> void:
	# L'éponge naturelle dans une coupelle d'eau savonneuse.
	Mat3D.cyl(n, 0.42, 0.36, 0.14, Vector3(0.15, 0.07, 0), Mat3D.color(Color("d8d0c0"), 0.3))
	Mat3D.cyl(n, 0.37, 0.37, 0.01, Vector3(0.15, 0.13, 0), Mat3D.color(Color("9ab0b0"), 0.1))
	Mat3D.sphere(n, 0.22, Vector3(-0.3, 0.12, 0.05), Mat3D.color(Color("d9a648"), 0.95), Vector3(1.3, 0.7, 1.0))

func _tool_coton(n: Node3D) -> void:
	# Le flacon de solvant (verre brun, bouchon de liège) et les tampons de coton.
	Mat3D.cyl(n, 0.13, 0.13, 0.42, Vector3(0.3, 0.21, 0), Mat3D.color(Color("5a2e12"), 0.15, 0.1))
	Mat3D.cyl(n, 0.07, 0.07, 0.08, Vector3(0.3, 0.46, 0), Mat3D.color(Color("b08a5a"), 0.9))
	for k in 4:
		Mat3D.sphere(n, 0.09, Vector3(-0.15 - 0.17 * k, 0.07, 0.06 * (k % 2)), Mat3D.color(Color("f4eee2"), 1.0), Vector3(1, 0.8, 1))

func _tool_scalpel(n: Node3D) -> void:
	Mat3D.box(n, Vector3(0.8, 0.04, 0.07), Vector3(-0.1, 0.03, 0), Mat3D.color(Color("8a8a90"), 0.3, 0.8))
	Mat3D.box(n, Vector3(0.22, 0.02, 0.06), Vector3(0.4, 0.03, 0.01), Mat3D.color(Color("d8dce0"), 0.15, 0.9))

func _tool_pinceau(n: Node3D) -> void:
	var h := Mat3D.cyl(n, 0.03, 0.04, 0.9, Vector3(-0.2, 0.04, 0), Mat3D.color(Color("2a1a10"), 0.4))
	h.rotation_degrees = Vector3(0, 0, 90)
	Mat3D.cyl(n, 0.045, 0.04, 0.12, Vector3(0.3, 0.04, 0), Mat3D.color(Color("b8913e"), 0.4, 0.6)).rotation_degrees = Vector3(0, 0, 90)
	var tip := Mat3D.cyl(n, 0.045, 0.005, 0.18, Vector3(0.45, 0.04, 0), Mat3D.color(Color("7a2c1c"), 0.8))
	tip.rotation_degrees = Vector3(0, 0, -90)

func _props() -> void:
	# À gauche : la loupe, le carnet de l'oncle, une tasse de café. Des pigments en haut.
	Mat3D.torus(world, 0.24, 0.3, Vector3(-3.1, 0.03, 0.9), Mat3D.color(Color("2a2420"), 0.4))
	Mat3D.box(world, Vector3(0.08, 0.05, 0.6), Vector3(-3.1, 0.03, 1.45), Mat3D.color(Color("2a1a10"), 0.5))
	var book := Mat3D.box(world, Vector3(1.0, 0.12, 1.35), Vector3(-3.15, 0.06, -0.55), Mat3D.color(Color("5e1622"), 0.8), Vector3(0, deg_to_rad(-8), 0))
	book.name = "Carnet"
	Mat3D.box(world, Vector3(0.9, 0.06, 1.25), Vector3(-3.17, 0.1, -0.55), Mat3D.color(Color("5e1622"), 0.8), Vector3(0, deg_to_rad(-8), 0))
	Mat3D.cyl(world, 0.22, 0.18, 0.3, Vector3(-3.3, 0.15, -1.95), Mat3D.color(Color("2e5a4a"), 0.4))
	Mat3D.cyl(world, 0.19, 0.19, 0.01, Vector3(-3.3, 0.29, -1.95), Mat3D.color(Color("2a1408"), 0.2))
	var cols := [Color("b23a24"), Color("2a5a9a"), Color("d8a43a"), Color("3a6a3a"), Color("efe3c8")]
	for k in cols.size():
		Mat3D.cyl(world, 0.12, 0.12, 0.2, Vector3(-1.6 + 0.4 * k, 0.1, -2.25), Mat3D.color(Color("d8d0c0"), 0.3))
		Mat3D.cyl(world, 0.1, 0.1, 0.01, Vector3(-1.6 + 0.4 * k, 0.205, -2.25), Mat3D.color(cols[k], 0.9))

## Rectangle à l'écran d'un outil posé (pour le cliquer).
func tool_rect(id: String) -> Rect2:
	var p: Vector3 = tool_rest[id]
	var a := screen_pos(p + Vector3(-0.75, 0, -0.42))
	var b := screen_pos(p + Vector3(0.75, 0, 0.42))
	return Rect2(a, b - a).abs()

## L'outil quitte la table (il est dans la main) ou y revient.
func lift_tool(id: String, up: bool) -> void:
	var n: Node3D = tool_nodes.get(id)
	if n == null: return
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(n, "position", tool_rest[id] + (Vector3(0, 0.9, 0) if up else Vector3.ZERO), 0.25)
	tw.parallel().tween_property(n, "rotation_degrees", Vector3(0, 0, -12) if up else Vector3.ZERO, 0.25)

func _process(dt: float) -> void:
	_t += dt
	if _lamp and not reduce_motion:
		_lamp.light_energy = 3.2 * (1.0 + sin(_t * 11.0) * 0.01)
	if _bed_rect.size != Vector2.ZERO:
		bed_fit(_bed_rect)

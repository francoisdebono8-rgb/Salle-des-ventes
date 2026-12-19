class_name Galerie3D
extends SubViewportContainer
## La galerie de l'oncle, rue de Seine, en maquette 3D construite en code.
## Un mur vert sombre face à la caméra (les toiles du joueur s'y accrochent), un projecteur
## au plafond pour chaque cadre, la vitrine sur la rue à gauche, la porte vitrée à droite.
## Au vernissage, la porte s'ouvre et les visiteurs entrent, puis se pressent devant
## les toiles qui rapportent.

const WALL_GREEN := Color("3a5a4c")
const VISITORS := 11

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var slot_points: Array[Vector3] = []   # centre de chaque cadre sur le mur (monde)
var _spots: Array[SpotLight3D] = []
var _spot_to: Array[float] = []
var _door: Node3D
var _door_to := 0.0
var visitors: Array[Figure3D] = []
var _targets: Array[Vector3] = []
var _house: OmniLight3D
var _house_to := 1.3
var _t := 0.0
var _mouse := Vector2.ZERO
var _cam_base := Vector3(0, 1.5, 6.0)
var _cam_target := Vector3(0, 0.71, 0)
var H := 4.4          # hauteur sous plafond (calculée pour cadrer le mur)
var reduce_motion := false

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

## slot_centers : centre de chaque cadre à l'écran (pixels 1920×1080), donnés par la vue 2D.
func build(slot_centers: Array) -> void:
	reduce_motion = Juice.setting("reduce_motion", false)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	viewport.own_world_3d = true
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	camera = Camera3D.new()
	camera.fov = 46
	camera.position = _cam_base
	world.add_child(camera)
	camera.look_at(_cam_target)
	_environment()
	_room()
	for c in slot_centers:
		slot_points.append(_on_wall(c))
	_slot_lights()
	_visitors()

func _on_wall(screen: Vector2) -> Vector3:
	var from := camera.project_ray_origin(screen)
	var dir := camera.project_ray_normal(screen)
	var t := (0.02 - from.z) / dir.z
	return from + dir * t

# --- Construction ----------------------------------------------------------------------

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("120c0a")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("8a7a66")
	env.ambient_light_energy = 1.2
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.15
	env.glow_enabled = true
	env.glow_intensity = 0.5
	env.glow_hdr_threshold = 1.4
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

func _room() -> void:
	# Le mur est cadré pour l'interface : cimaise au-dessus des cadres, soubassement
	# juste sous la recette, plafond au ras de l'écran.
	H = _on_wall(Vector2(960, 20)).y
	var rail := _on_wall(Vector2(960, 105)).y
	var dado := _on_wall(Vector2(960, 640)).y
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(14, 14)
	floor.mesh = pm
	floor.material_override = Mat3D.parquet()
	floor.position = Vector3(0, 0, 6)
	world.add_child(floor)
	var green := Mat3D.color(WALL_GREEN, 0.95)
	var cream := Mat3D.color(Color("e6dcc4"), 0.85)
	# Mur du fond : vert sombre, soubassement crème, cimaise et corniche.
	Mat3D.box(world, Vector3(14, H, 0.2), Vector3(0, H / 2, -0.1), green)
	Mat3D.box(world, Vector3(14, dado, 0.06), Vector3(0, dado / 2, 0.03), cream)
	Mat3D.box(world, Vector3(14, 0.05, 0.08), Vector3(0, dado + 0.02, 0.05), Mat3D.gold())
	Mat3D.box(world, Vector3(14, 0.06, 0.06), Vector3(0, rail, 0.03), Mat3D.dark_gold())
	Mat3D.box(world, Vector3(14, 0.25, 0.2), Vector3(0, H - 0.1, 0.05), cream)
	for i in 9:
		Mat3D.box(world, Vector3(0.55, dado * 0.6, 0.02), Vector3(-6.0 + i * 1.5, dado * 0.5, 0.07), Mat3D.color(Color("d8ccb0"), 0.85))
	# Plafond et rail des projecteurs.
	Mat3D.box(world, Vector3(14, 0.2, 14), Vector3(0, H + 0.1, 6), cream)
	Mat3D.box(world, Vector3(12, 0.05, 0.08), Vector3(0, H - 0.12, 1.5), Mat3D.color(Color("1a1816"), 0.4, 0.6))
	# Mur gauche : la vitrine sur la rue de Seine, la nuit.
	Mat3D.box(world, Vector3(0.2, H, 14), Vector3(-7, H / 2, 6), green)
	Mat3D.box(world, Vector3(0.05, 2.6, 4.2), Vector3(-6.88, 1.9, 4.5), Mat3D.emissive(Color("1c2a48"), 0.6))
	for z in [2.5, 4.5, 6.5]:
		Mat3D.box(world, Vector3(0.1, 2.7, 0.08), Vector3(-6.84, 1.9, z), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(0.1, 0.08, 4.3), Vector3(-6.84, 3.22, 4.5), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(0.1, 0.08, 4.3), Vector3(-6.84, 0.58, 4.5), Mat3D.dark_wood())
	for p in [Vector3(-6.86, 2.6, 3.4), Vector3(-6.86, 2.4, 5.8)]:
		Mat3D.sphere(world, 0.05, p, Mat3D.emissive(Color("ffcf88"), 5.0))
	# Mur droit : la porte vitrée, qui s'ouvre au vernissage.
	Mat3D.box(world, Vector3(0.2, H, 14), Vector3(7, H / 2, 6), green)
	Mat3D.box(world, Vector3(0.06, 2.5, 1.5), Vector3(6.9, 1.25, 4.0), Mat3D.emissive(Color("161e30"), 0.4))
	_door = Node3D.new()
	_door.position = Vector3(6.86, 0, 3.25)
	world.add_child(_door)
	Mat3D.box(_door, Vector3(0.06, 2.4, 1.4), Vector3(0, 1.2, 0.7), Mat3D.dark_wood())
	Mat3D.box(_door, Vector3(0.07, 1.6, 1.0), Vector3(0, 1.4, 0.7), Mat3D.emissive(Color("2a3450"), 0.5))
	Mat3D.sphere(_door, 0.04, Vector3(-0.06, 1.1, 1.25), Mat3D.gold())
	# Un banc de velours au milieu, et une console avec le champagne.
	Mat3D.box(world, Vector3(1.8, 0.4, 0.6), Vector3(-0.6, 0.35, 4.6), Mat3D.cloth(Color("5a1622")))
	for sx in [-1.0, 1.0]:
		Mat3D.box(world, Vector3(0.08, 0.35, 0.5), Vector3(-0.6 + 0.8 * sx, 0.17, 4.6), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(1.4, 0.06, 0.5), Vector3(-5.2, 0.95, 1.2), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(1.3, 0.9, 0.42), Vector3(-5.2, 0.47, 1.2), Mat3D.color(Color("e6dcc4"), 0.8))
	for i in 5:
		var gx := -5.7 + i * 0.25
		Mat3D.cyl(world, 0.03, 0.01, 0.12, Vector3(gx, 1.05, 1.2), Mat3D.color(Color(1, 0.95, 0.8, 0.6), 0.1))
	Mat3D.cyl(world, 0.045, 0.05, 0.3, Vector3(-4.75, 1.13, 1.2), Mat3D.color(Color("1d3a24"), 0.2, 0.3))
	# Lumière générale de la salle (monte quand les portes s'ouvrent).
	_house = OmniLight3D.new()
	_house.position = Vector3(0, H - 0.6, 5.0)
	_house.light_color = Color("ffe0b8")
	_house.light_energy = _house_to
	_house.omni_range = 12.0
	world.add_child(_house)
	var street := OmniLight3D.new()
	street.position = Vector3(-6.0, 2.2, 4.5)
	street.light_color = Color("7a90c8")
	street.light_energy = 0.6
	street.omni_range = 5.0
	world.add_child(street)

func _slot_lights() -> void:
	for p in slot_points:
		var head := Vector3(p.x, H - 0.07, 1.5)
		Mat3D.cyl(world, 0.07, 0.1, 0.2, head + Vector3(0, -0.12, 0), Mat3D.color(Color("1a1816"), 0.4, 0.6))
		Mat3D.sphere(world, 0.06, head + Vector3(0, -0.24, 0), Mat3D.emissive(Color("fff0d0"), 4.0))
		var s := SpotLight3D.new()
		s.position = head + Vector3(0, -0.25, 0)
		world.add_child(s)
		s.look_at(p + Vector3(0, -0.1, 0))
		s.light_color = Color("ffe6c0")
		s.light_energy = 2.2
		s.spot_range = 6.0
		s.spot_angle = 20.0
		s.spot_angle_attenuation = 0.6
		s.shadow_enabled = false
		_spots.append(s)
		_spot_to.append(2.2)

func _visitors() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1906
	var coats := [Color("2a2622"), Color("4a4f58"), Color("1f2a40"), Color("6e5640"), Color("5c2228"), Color("8a8676"), Color("a08a68"), Color("2e3a2e")]
	var hats := ["feutre", "melon", "cloche", "plume", "aucun", "feutre", "cloche"]
	var hat_cols := [Color("2b2724"), Color("6a5a48"), Color("7a2430"), Color("c8b896"), Color("1a1818"), Color("2a3448")]
	for i in VISITORS:
		var f := Figure3D.new()
		f.seated = false
		f.legs = true
		f.hat = hats[rng.randi() % hats.size()]
		f.coat = coats[rng.randi() % coats.size()]
		f.hat_color = hat_cols[rng.randi() % hat_cols.size()]
		f.hair = [Color("2a1c12"), Color("4a3a2a"), Color("8a8070"), Color("141010")][rng.randi() % 4]
		world.add_child(f)
		f.build()
		f.scale = Vector3.ONE * rng.randf_range(0.95, 1.05)
		f.position = Vector3(8.5 + i * 0.6, 0, 4.0)   # dehors, sur le trottoir
		f.visible = false
		visitors.append(f)
		_targets.append(f.position)

# --- Commandes ----------------------------------------------------------------------------

## Les portes s'ouvrent : la salle s'éclaire, les visiteurs entrent un à un.
func open_doors() -> void:
	_door_to = 1.0
	_house_to = 2.4
	Audio.whisper()
	for i in visitors.size():
		var f := visitors[i]
		var delay := 0.2 + i * 0.15
		get_tree().create_timer(delay).timeout.connect(func():
			f.visible = true
			f.position = Vector3(7.6, 0, 3.95)
			# D'abord au milieu de la salle, devant le mur.
			var k := float(i) / float(visitors.size() - 1)
			walk_to(i, Vector3(lerpf(-4.2, 4.2, k) + randf_range(-0.3, 0.3), 0, 1.7 + (i % 3) * 0.5)))

func walk_to(i: int, p: Vector3) -> void:
	_targets[i] = p

## Un cadre s'allume : son projecteur claque, deux ou trois visiteurs s'approchent.
func light_slot(slot: int, strong := true) -> void:
	if slot < 0 or slot >= _spots.size(): return
	_spots[slot].light_energy = 6.0 if strong else 3.0
	_spot_to[slot] = 3.0
	var p := slot_points[slot]
	var near := _nearest(p, 3)
	for k in near.size():
		walk_to(near[k], Vector3(p.x + (k - 1) * 0.5, 0, 1.3 + k % 2 * 0.4))

## Un faux démasqué : les visiteurs reculent et se détournent.
func shun_slot(slot: int) -> void:
	if slot < 0 or slot >= _spots.size(): return
	_spot_to[slot] = 0.5
	var p := slot_points[slot]
	for i in visitors.size():
		if visitors[i].position.distance_to(Vector3(p.x, 0, 2)) < 1.8:
			walk_to(i, visitors[i].position + Vector3(randf_range(-1.2, 1.2), 0, 1.6))
			visitors[i].startle()

## Une combinaison : murmure d'admiration, tout le monde sursaute un peu.
func cheer() -> void:
	for f in visitors:
		if f.visible: f.startle()

func _nearest(p: Vector3, n: int) -> Array:
	var idx := []
	for i in visitors.size(): idx.append(i)
	idx.sort_custom(func(a, b): return _targets[a].distance_to(p) < _targets[b].distance_to(p))
	return idx.slice(0, n)

func _process(dt: float) -> void:
	if camera == null: return
	_t += dt
	# Caméra : léger balancement et parallaxe à la souris.
	if not reduce_motion:
		var m := get_viewport().get_mouse_position() / Vector2(1920, 1080) - Vector2(0.5, 0.5)
		_mouse = _mouse.lerp(m, dt * 2.0)
		camera.position = _cam_base + Vector3(_mouse.x * 0.25 + sin(_t * 0.3) * 0.04, -_mouse.y * 0.1, 0)
		camera.look_at(_cam_target + Vector3(_mouse.x * 0.08, 0, 0))
	_door.rotation.y = lerp_angle(_door.rotation.y, -_door_to * 1.4, dt * 3.0)
	_house.light_energy = move_toward(_house.light_energy, _house_to, dt * 1.2)
	for i in _spots.size():
		_spots[i].light_energy = move_toward(_spots[i].light_energy, _spot_to[i], dt * 4.0)
	# Les visiteurs marchent vers leur place, puis se tournent vers le mur.
	for i in visitors.size():
		var f := visitors[i]
		if not f.visible: continue
		var d := _targets[i] - f.position
		d.y = 0
		var dist := d.length()
		if dist > 0.05:
			var step := minf(dist, dt * 2.4)
			f.position += d / dist * step
			f.walking = move_toward(f.walking, 1.0, dt * 4.0)
			var yaw := atan2(-d.x, -d.z)
			f.rotation.y = lerp_angle(f.rotation.y, yaw, dt * 6.0)
		else:
			f.walking = move_toward(f.walking, 0.0, dt * 3.0)
			f.rotation.y = lerp_angle(f.rotation.y, 0.0, dt * 3.0)
			f.look_at_world_x(_look_x(f))

func _look_x(f: Figure3D) -> float:
	var best := f.position.x
	var bd := 99.0
	for i in slot_points.size():
		var dd := absf(slot_points[i].x - f.position.x)
		if dd < bd and _spot_to[i] > 1.0:
			bd = dd
			best = slot_points[i].x
	return best

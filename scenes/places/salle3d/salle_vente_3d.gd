class_name SalleVente3D
extends SubViewportContainer
## La salle 7 de l'Hôtel Drouot en maquette 3D, construite entièrement en code.
## L'estrade du commissaire-priseur au fond, la toile sur son chevalet doré, la foule en
## chapeaux sur des rangées de chaises, les lustres qui vacillent, la fumée, la poussière
## dans les projecteurs. La caméra est assise au milieu de la salle, derrière le joueur.
##
## Repère : l'estrade est vers z = 0, le public vers z positif, la caméra à z ≈ 13.

const SEAT_X := 0.85
const ROWS := [4.8, 6.0, 7.2, 8.4, 9.6, 10.8]
## Les rivaux ont leur place, au rang juste devant la caméra.
const RIVALS := {
	"marchand": {"x": -2.15, "hat": "melon", "coat": Color("3a3a3e"), "hat_color": Color("141212"), "number": 12},
	"baronne": {"x": -1.3, "hat": "plume", "coat": Color("5a1420"), "hat_color": Color("6e1a28"), "number": 44},
	"jeune": {"x": 1.25, "hat": "aucun", "coat": Color("1e2a44"), "hat_color": Color.BLACK, "number": 8},
	"americain": {"x": 2.1, "hat": "feutre", "coat": Color("8a7356"), "hat_color": Color("d8c8a4"), "number": 63},
}

var viewport: SubViewport
var world: Node3D
var camera: Camera3D
var auctioneer: Figure3D
var clerk: Figure3D
var rivals: Dictionary = {}          # id -> Figure3D
var crowd: Array[Figure3D] = []
var price_label: Label3D
var lot_label: Label3D
var canvas_mesh: MeshInstance3D
var _gavel_arm: Node3D
var _arm_angle := 0.0
var _flames: Array[OmniLight3D] = []
var _chandeliers: Array[Node3D] = []
var _t := 0.0
var _cam_base := Vector3(0.35, 1.55, 12.2)
var _cam_target := Vector3(0.9, 2.05, 1.6)
var _mouse := Vector2.ZERO
var reduce_motion := false
## Vue depuis l'estrade : c'est le joueur qui tient le marteau (vente du samedi de l'atelier).
var rostrum := false
var zoomed := false
var _zoom := 0.0
var _canvas_h := 1.55
signal zoom_changed(on: bool)

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	stretch = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE

func _ready() -> void:
	reduce_motion = Juice.setting("reduce_motion", false)
	viewport = SubViewport.new()
	viewport.size = Vector2i(1920, 1080)
	viewport.msaa_3d = Viewport.MSAA_4X
	viewport.handle_input_locally = false
	viewport.own_world_3d = true
	add_child(viewport)
	world = Node3D.new()
	viewport.add_child(world)
	_environment()
	_room()
	_stage()
	_easel()
	_audience()
	_lights()
	if rostrum:
		_rostrum_view()
	camera = Camera3D.new()
	camera.fov = 48
	camera.position = _cam_base
	world.add_child(camera)
	camera.look_at(_cam_target)

# --- Construction ----------------------------------------------------------------------

func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("1a0c08")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("a07c5c")
	env.ambient_light_energy = 1.0
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.2
	env.glow_enabled = true
	env.glow_intensity = 0.7
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 1.3
	env.fog_enabled = true
	env.fog_light_color = Color("6a4a32")
	env.fog_density = 0.007
	env.adjustment_enabled = true
	env.adjustment_saturation = 0.92
	env.adjustment_contrast = 1.08
	var we := WorldEnvironment.new()
	we.environment = env
	world.add_child(we)

func _room() -> void:
	var floor := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(16, 22)
	floor.mesh = pm
	floor.material_override = Mat3D.parquet()
	floor.position = Vector3(0, 0, 9)
	world.add_child(floor)
	var velvet := Mat3D.velvet_wall()
	# Fond (derrière l'estrade) et murs latéraux.
	Mat3D.box(world, Vector3(16, 7.5, 0.2), Vector3(0, 3.75, -0.1), velvet)
	for sx in [-1.0, 1.0]:
		Mat3D.box(world, Vector3(0.2, 7.5, 22), Vector3(8.0 * sx, 3.75, 9), velvet)
		# Lambris, cimaise dorée, pilastres.
		Mat3D.box(world, Vector3(0.12, 1.2, 22), Vector3(7.88 * sx, 0.6, 9), Mat3D.wood())
		Mat3D.box(world, Vector3(0.1, 0.06, 22), Vector3(7.85 * sx, 1.22, 9), Mat3D.gold())
		for z in range(1, 21, 3):
			Mat3D.box(world, Vector3(0.18, 7.5, 0.38), Vector3(7.85 * sx, 3.75, z), Mat3D.dark_wood())
			Mat3D.box(world, Vector3(0.2, 0.12, 0.42), Vector3(7.84 * sx, 6.6, z), Mat3D.dark_gold())
	Mat3D.box(world, Vector3(16, 1.2, 0.12), Vector3(0, 0.6, 0.02), Mat3D.wood())
	# Plafond à caissons.
	# Plafond de plâtre crème à caissons dorés, et la verrière de Drouot au milieu :
	# la lumière du jour tombe sur la salle.
	var plaster := Mat3D.color(Color("d8c6a2"), 0.9)
	Mat3D.box(world, Vector3(16, 0.2, 22), Vector3(0, 7.5, 9), plaster)
	for z in range(0, 21, 2):
		Mat3D.box(world, Vector3(16, 0.35, 0.25), Vector3(0, 7.25, z), Mat3D.color(Color("c9b48a"), 0.8))
	for x in [-5.0, 0.0, 5.0]:
		Mat3D.box(world, Vector3(0.25, 0.35, 22), Vector3(x, 7.25, 9), Mat3D.dark_gold())
	Mat3D.box(world, Vector3(6.0, 0.05, 12.0), Vector3(0, 7.38, 8.0), Mat3D.emissive(Color("fff1d8"), 1.6))
	for z in range(3, 14, 2):
		Mat3D.box(world, Vector3(6.0, 0.08, 0.06), Vector3(0, 7.34, z), Mat3D.dark_wood())
	var day := DirectionalLight3D.new()
	day.light_color = Color("fff0dc")
	day.light_energy = 0.55
	day.shadow_enabled = true
	day.rotation_degrees = Vector3(-72, 8, 0)
	world.add_child(day)
	# Le grand rideau derrière l'estrade : des plis de velours.
	var curtain := Mat3D.cloth(Color("4a0c16"))
	var n := 26
	for i in n:
		var x := -3.6 + 7.2 * i / float(n - 1)
		var c := Mat3D.cyl(world, 0.15, 0.17, 6.4, Vector3(x, 3.7, 0.18 + 0.05 * sin(i * 1.7)), curtain, 10)
		c.scale = Vector3(1.0, 1.0, 0.55)
	Mat3D.box(world, Vector3(7.8, 0.5, 0.35), Vector3(0, 6.95, 0.3), Mat3D.dark_gold())
	# Tableaux accrochés aux murs latéraux (de vrais chefs-d'œuvre du domaine public).
	var pics := ["monet_impression", "vangogh_terrasse", "seurat_cirque", "monet_pie", "cezanne_joueurs", "gauguin_femmes"]
	var i := 0
	for sx in [-1.0, 1.0]:
		for z in [3.0, 7.5, 12.0]:
			var tex: Texture2D = load("res://assets/paintings/%s.jpg" % pics[i % pics.size()])
			i += 1
			_hang(tex, Vector3(7.82 * sx, 3.3, z), sx, 1.7)

## Un tableau doré accroché au mur latéral (sx = -1 à gauche, 1 à droite).
func _hang(tex: Texture2D, pos: Vector3, sx: float, h: float) -> void:
	var ratio := float(tex.get_width()) / tex.get_height()
	var w := h * ratio
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = -PI / 2 * sx
	world.add_child(holder)
	var q := MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(w, h)
	q.mesh = qm
	q.material_override = Mat3D.painting(tex)
	q.position = Vector3(0, 0, 0.05)
	holder.add_child(q)
	_frame(holder, w, h, 0.12, 0.03)

## Un cadre doré autour d'un rectangle w × h, centré sur le parent.
func _frame(parent: Node3D, w: float, h: float, b: float, z: float) -> void:
	var g := Mat3D.gold()
	Mat3D.box(parent, Vector3(w + b * 2, b, 0.1), Vector3(0, h / 2 + b / 2, z), g)
	Mat3D.box(parent, Vector3(w + b * 2, b, 0.1), Vector3(0, -h / 2 - b / 2, z), g)
	Mat3D.box(parent, Vector3(b, h, 0.1), Vector3(-w / 2 - b / 2, 0, z), g)
	Mat3D.box(parent, Vector3(b, h, 0.1), Vector3(w / 2 + b / 2, 0, z), g)
	var inner := Mat3D.dark_gold()
	Mat3D.box(parent, Vector3(w + 0.04, 0.03, 0.12), Vector3(0, h / 2 + 0.015, z), inner)
	Mat3D.box(parent, Vector3(w + 0.04, 0.03, 0.12), Vector3(0, -h / 2 - 0.015, z), inner)

func _stage() -> void:
	var wood := Mat3D.wood()
	Mat3D.box(world, Vector3(8, 0.5, 3.4), Vector3(0, 0.25, 1.7), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(8.04, 0.06, 0.06), Vector3(0, 0.5, 3.4), Mat3D.gold())
	# Le pupitre du commissaire-priseur, et la plaque où s'affiche le prix.
	Mat3D.box(world, Vector3(1.7, 1.2, 0.7), Vector3(0.1, 1.1, 2.35), wood)
	Mat3D.box(world, Vector3(1.85, 0.08, 0.85), Vector3(0.1, 1.74, 2.35), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(1.4, 0.5, 0.04), Vector3(0.1, 1.15, 2.72), Mat3D.color(Color("120a06"), 0.4))
	Mat3D.box(world, Vector3(1.46, 0.56, 0.03), Vector3(0.1, 1.15, 2.71), Mat3D.gold())
	price_label = Label3D.new()
	price_label.font = UI.F_DISPLAY
	price_label.font_size = 96
	price_label.pixel_size = 0.0034
	price_label.modulate = Color("f3e8d2")
	price_label.outline_size = 0
	price_label.position = Vector3(0.1, 1.15, 2.745)
	price_label.text = ""
	world.add_child(price_label)
	# Le clerc à sa table, à gauche.
	Mat3D.box(world, Vector3(1.6, 0.85, 0.6), Vector3(-2.2, 0.92, 2.5), wood)
	Mat3D.box(world, Vector3(0.5, 0.02, 0.35), Vector3(-2.1, 1.36, 2.45), Mat3D.color(Color("efe3c8"), 0.9))
	clerk = Figure3D.new()
	clerk.hat = "aucun"
	clerk.coat = Color("4a3a2a")
	clerk.seated = true
	clerk.position = Vector3(-2.2, 0.5, 2.0)
	clerk.rotation.y = PI
	world.add_child(clerk.build())
	_face(clerk)
	# Le commissaire-priseur, debout derrière son pupitre, le marteau à la main.
	auctioneer = Figure3D.new()
	auctioneer.hat = "aucun"
	auctioneer.coat = Color("1c1c22")
	auctioneer.hair = Color("1a120c")
	auctioneer.seated = false
	Mat3D.box(world, Vector3(1.4, 0.45, 0.9), Vector3(0.1, 0.72, 1.75), Mat3D.dark_wood())
	auctioneer.position = Vector3(0.1, 1.0, 1.75)
	auctioneer.rotation.y = PI
	world.add_child(auctioneer.build())
	auctioneer.scale = Vector3(1.3, 1.3, 1.3)
	_gavel_arm = auctioneer._arm
	var handle := Mat3D.cyl(_gavel_arm, 0.014, 0.014, 0.3, Vector3(0, -0.42, -0.12), Mat3D.wood())
	handle.rotation = Vector3(-0.5, 0, 0)
	var head := Mat3D.cyl(_gavel_arm, 0.045, 0.045, 0.16, Vector3(0, -0.3, -0.24), Mat3D.dark_wood())
	head.rotation = Vector3(0, 0, PI / 2)
	_face(auctioneer)
	# Chemise blanche et cravate, pour qu'on le lise de loin.
	Mat3D.box(auctioneer._torso, Vector3(0.12, 0.3, 0.02), Vector3(0, 0.62, -0.2), Mat3D.color(Color("efe9dd"), 0.8))
	Mat3D.box(auctioneer._torso, Vector3(0.04, 0.24, 0.025), Vector3(0, 0.6, -0.21), Mat3D.cloth(Color("6e1a28")))

## Un visage simple (sourcils, yeux, nez, moustache) pour ceux qu'on voit de face.
func _face(f: Figure3D) -> void:
	var h := f._head
	var dark := Mat3D.cloth(Color("1a120c"))
	for sx in [-1.0, 1.0]:
		Mat3D.sphere(h, 0.014, Vector3(0.035 * sx, 0.085, -0.088), Mat3D.color(Color("120a06"), 0.3))
		var brow := Mat3D.box(h, Vector3(0.045, 0.012, 0.02), Vector3(0.037 * sx, 0.115, -0.09), dark)
		brow.rotation.z = 0.25 * sx
	Mat3D.box(h, Vector3(0.022, 0.045, 0.03), Vector3(0, 0.06, -0.1), Mat3D.skin())
	Mat3D.box(h, Vector3(0.07, 0.014, 0.02), Vector3(0, 0.025, -0.095), dark)
	# Les cheveux plaqués, vus de face.
	Mat3D.sphere(h, 0.104, Vector3(0, 0.1, 0.01), Mat3D.cloth(Color("1a120c")), Vector3(1.0, 0.75, 1.0))

func _easel() -> void:
	var e := Node3D.new()
	e.position = Vector3(3.3, 0.5, 2.0)
	e.rotation.y = -0.28
	world.add_child(e)
	var w := Mat3D.wood()
	for lx in [-0.55, 0.55]:
		var leg := Mat3D.box(e, Vector3(0.07, 2.7, 0.07), Vector3(lx, 1.3, 0.0), w)
		leg.rotation.z = -lx * 0.12
	var back := Mat3D.box(e, Vector3(0.07, 2.6, 0.07), Vector3(0, 1.25, -0.5), w)
	back.rotation.x = -0.2
	Mat3D.box(e, Vector3(1.4, 0.08, 0.25), Vector3(0, 0.95, 0.08), w)
	var holder := Node3D.new()
	holder.position = Vector3(0, 1.85, 0.12)
	e.add_child(holder)
	canvas_mesh = MeshInstance3D.new()
	var qm := QuadMesh.new()
	qm.size = Vector2(1.6, 1.6)
	canvas_mesh.mesh = qm
	holder.add_child(canvas_mesh)
	canvas_mesh.position.z = 0.02
	holder.set_meta("frame", true)
	lot_label = Label3D.new()
	lot_label.font = UI.F_HAND
	lot_label.font_size = 40
	lot_label.pixel_size = 0.004
	lot_label.modulate = Color("e8c877")
	lot_label.position = Vector3(0, 0.72, 0.2)
	lot_label.visible = false
	e.add_child(lot_label)

func _audience() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1958
	var coats := [Color("2a2622"), Color("4a4f58"), Color("1f2a40"), Color("6e5640"), Color("2b2b2b"), Color("5c2228"), Color("8a8676"), Color("3a4a3a"), Color("a08a68")]
	var hats := ["feutre", "feutre", "feutre", "melon", "cloche", "cloche", "plume", "aucun"]
	var hat_cols := [Color("2b2724"), Color("5a5048"), Color("1a1818"), Color("6a5a48"), Color("7a2430"), Color("c8b896"), Color("2a3448")]
	var rival_xs := {}
	for id in RIVALS:
		rival_xs[RIVALS[id].x] = id
	for zi in ROWS.size():
		var z: float = ROWS[zi]
		var x := -6.4
		while x <= 6.45:
			if absf(x - 0.15) > 0.6:
				_chair(Vector3(x, 0, z))
				var rid := ""
				if zi == 3:
					for rx in rival_xs:
						if absf(rx - x) < SEAT_X / 2:
							rid = rival_xs[rx]
				if rid != "":
					var r: Dictionary = RIVALS[rid]
					var f := Figure3D.new()
					f.hat = r.hat
					f.coat = r.coat
					f.hat_color = r.hat_color
					f.paddle_number = r.number
					f.face = rostrum
					f.position = Vector3(r.x, 0, z)
					world.add_child(f.build())
					rivals[rid] = f
				elif rng.randf() < 0.72:
					var f := Figure3D.new()
					f.hat = hats[rng.randi() % hats.size()]
					f.coat = coats[rng.randi() % coats.size()]
					f.hat_color = hat_cols[rng.randi() % hat_cols.size()]
					f.breath_speed = rng.randf_range(0.7, 1.3)
					f.paddle_number = 0
					f.face = rostrum
					f.position = Vector3(x + rng.randf_range(-0.06, 0.06), 0, z + rng.randf_range(-0.05, 0.05))
					f.rotation.y = rng.randf_range(-0.12, 0.12)
					world.add_child(f.build())
					crowd.append(f)
			x += SEAT_X
	# Quelques fumeurs.
	for i in 5:
		var f: Figure3D = crowd[rng.randi() % crowd.size()]
		_smoke(f.position + Vector3(0.15, 1.25, -0.1))

func _chair(at: Vector3) -> void:
	var w := Mat3D.wood()
	Mat3D.box(world, Vector3(0.48, 0.05, 0.45), at + Vector3(0, 0.45, 0), w)
	for dx in [-0.21, 0.21]:
		Mat3D.box(world, Vector3(0.035, 0.55, 0.035), at + Vector3(dx, 0.75, 0.22), w)
	Mat3D.box(world, Vector3(0.46, 0.07, 0.035), at + Vector3(0, 1.0, 0.22), w)
	for dx in [-0.2, 0.2]:
		Mat3D.box(world, Vector3(0.04, 0.45, 0.04), at + Vector3(dx, 0.22, -0.18), w)

func _lights() -> void:
	# Projecteurs : sur la toile et sur le commissaire-priseur.
	_spot(Vector3(2.0, 6.8, 6.5), Vector3(3.3, 2.4, 2.0), 1.6, 18.0, Color("ffe2b0"), true)
	_spot(Vector3(-0.5, 7.0, 5.5), Vector3(0.1, 2.0, 1.9), 2.6, 16.0, Color("ffd9a0"), true)
	# Un contre-jour chaud venu de l'estrade, pour détacher les silhouettes du public.
	var rim := OmniLight3D.new()
	rim.position = Vector3(0.5, 2.6, 3.6)
	rim.light_color = Color("ffb070")
	rim.light_energy = 1.6
	rim.omni_range = 11.0
	rim.omni_attenuation = 1.4
	world.add_child(rim)
	# Une lumière douce au-dessus du public, pour lire les chapeaux et les épaules.
	var fill := OmniLight3D.new()
	fill.position = Vector3(0.5, 4.5, 8.5)
	fill.light_color = Color("ffc890")
	fill.light_energy = 1.8
	fill.omni_range = 9.0
	world.add_child(fill)
	# Les lustres.
	for p in [Vector3(-3.4, 4.7, 6.5), Vector3(3.6, 4.9, 5.5), Vector3(-0.6, 5.0, 9.5)]:
		_chandelier(p)
	# Les appliques aux murs.
	for sx in [-1.0, 1.0]:
		for z in [4.5, 9.5, 14.5]:
			var p := Vector3(7.7 * sx, 2.7, z)
			Mat3D.box(world, Vector3(0.08, 0.3, 0.12), p, Mat3D.gold())
			for dz in [-0.12, 0.12]:
				Mat3D.cyl(world, 0.015, 0.015, 0.12, p + Vector3(-0.1 * sx, 0.22, dz), Mat3D.color(Color("efe9dd")))
				Mat3D.sphere(world, 0.025, p + Vector3(-0.1 * sx, 0.31, dz), Mat3D.emissive(Color("ffc070"), 6.0))
			var l := OmniLight3D.new()
			l.position = p + Vector3(-0.3 * sx, 0.3, 0)
			l.light_color = Color("ffb060")
			l.light_energy = 1.2
			l.omni_range = 4.5
			world.add_child(l)
			_flames.append(l)
	_dust(Vector3(3.0, 3.6, 3.6), Vector3(1.4, 2.6, 1.6))
	_dust(Vector3(0.0, 3.8, 3.2), Vector3(1.2, 2.8, 1.4))

func _spot(from: Vector3, to: Vector3, energy: float, angle: float, col: Color, shadow: bool) -> void:
	var s := SpotLight3D.new()
	s.position = from
	s.light_color = col
	s.light_energy = energy
	s.spot_range = from.distance_to(to) * 1.6
	s.spot_angle = angle
	s.spot_attenuation = 0.6
	s.shadow_enabled = shadow
	world.add_child(s)
	s.look_at(to)
	# Le faisceau visible dans la fumée de la salle.
	var len := from.distance_to(to)
	var beam := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = 0.08
	c.bottom_radius = tan(deg_to_rad(angle)) * len * 0.9
	c.height = len
	c.cap_top = false
	c.cap_bottom = false
	beam.mesh = c
	beam.material_override = Mat3D.beam(col, 0.018)
	beam.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	world.add_child(beam)
	beam.position = (from + to) / 2
	beam.look_at(to)
	beam.rotate_object_local(Vector3.RIGHT, -PI / 2)

func _chandelier(p: Vector3) -> void:
	var c := Node3D.new()
	c.position = p
	world.add_child(c)
	_chandeliers.append(c)
	var g := Mat3D.gold()
	Mat3D.cyl(c, 0.015, 0.015, 7.4 - p.y, Vector3(0, (7.4 - p.y) / 2, 0), Mat3D.dark_gold())
	Mat3D.torus(c, 0.5, 0.56, Vector3.ZERO, g)
	Mat3D.torus(c, 0.28, 0.33, Vector3(0, 0.35, 0), g)
	Mat3D.sphere(c, 0.16, Vector3(0, -0.12, 0), g, Vector3(1, 1.4, 1))
	var crystal := StandardMaterial3D.new()
	crystal.albedo_color = Color(1, 0.95, 0.85, 0.5)
	crystal.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	crystal.roughness = 0.05
	crystal.metallic = 0.3
	crystal.emission_enabled = true
	crystal.emission = Color("ffcf8a")
	crystal.emission_energy_multiplier = 1.4
	for ring in [[0.53, 12, 0.0], [0.3, 8, 0.35]]:
		for i in ring[1]:
			var a: float = TAU * i / ring[1]
			var cp := Vector3(cos(a) * ring[0], ring[2], sin(a) * ring[0])
			Mat3D.cyl(c, 0.018, 0.02, 0.1, cp + Vector3(0, 0.07, 0), Mat3D.color(Color("efe9dd")))
			Mat3D.sphere(c, 0.03, cp + Vector3(0, 0.15, 0), Mat3D.emissive(Color("ffc878"), 7.0), Vector3(0.8, 1.4, 0.8))
			Mat3D.sphere(c, 0.025, cp + Vector3(0, -0.12, 0), crystal, Vector3(0.7, 1.6, 0.7))
	var l := OmniLight3D.new()
	l.position = Vector3(0, 0.2, 0)
	l.light_color = Color("ffc07a")
	l.light_energy = 3.0
	l.omni_range = 11.0
	l.omni_attenuation = 1.2
	c.add_child(l)
	_flames.append(l)

func _soft_material(col: Color, add := false) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = LivingDecor._soft_dot(64)
	m.albedo_color = col
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return m

func _smoke(at: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = at
	p.amount = 10
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.direction = Vector3(0.1, 1, 0)
	p.spread = 14
	p.gravity = Vector3(0.02, 0.06, 0)
	p.initial_velocity_min = 0.08
	p.initial_velocity_max = 0.16
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.0
	var sc := Curve.new()
	sc.add_point(Vector2(0, 0.2))
	sc.add_point(Vector2(1, 1.0))
	p.scale_amount_curve = sc
	var qm := QuadMesh.new()
	qm.size = Vector2(0.3, 0.3)
	qm.material = _soft_material(Color(0.85, 0.8, 0.72, 0.35))
	p.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.2, Color(1, 1, 1, 0.05))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	world.add_child(p)

func _dust(center: Vector3, extents: Vector3) -> void:
	var p := CPUParticles3D.new()
	p.position = center
	p.amount = 60
	p.lifetime = 10.0
	p.preprocess = 10.0
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = extents
	p.direction = Vector3(0.2, -0.3, 0.1)
	p.spread = 180
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.01
	p.initial_velocity_max = 0.04
	var qm := QuadMesh.new()
	qm.size = Vector2(0.022, 0.022)
	qm.material = _soft_material(Color(1, 0.9, 0.7, 1), true)
	p.mesh = qm
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.add_point(0.5, Color(1, 1, 1, 0.8))
	g.set_color(1, Color(1, 1, 1, 0))
	p.color_ramp = g
	world.add_child(p)

## Depuis l'estrade : on voit toute la salle de face, le pupitre au premier plan,
## et le fond de la salle (portes, galerie) au loin.
func _rostrum_view() -> void:
	set_view(true, false)
	price_label.visible = false
	if lot_label: lot_label.visible = false
	var velvet := Mat3D.velvet_wall()
	Mat3D.box(world, Vector3(16, 7.5, 0.2), Vector3(0, 3.75, 19.6), velvet)
	Mat3D.box(world, Vector3(16, 1.2, 0.12), Vector3(0, 0.6, 19.45), Mat3D.wood())
	for x in [-4.5, 4.5]:
		# Les doubles portes du fond, entrouvertes sur le couloir éclairé.
		Mat3D.box(world, Vector3(2.0, 3.4, 0.1), Vector3(x, 1.7, 19.42), Mat3D.emissive(Color("ffdca8"), 0.9))
		Mat3D.box(world, Vector3(0.9, 3.3, 0.08), Vector3(x - 0.55, 1.65, 19.3), Mat3D.dark_wood())
		Mat3D.box(world, Vector3(0.9, 3.3, 0.08), Vector3(x + 0.62, 1.65, 19.1), Mat3D.dark_wood())
		Mat3D.box(world, Vector3(2.3, 0.18, 0.2), Vector3(x, 3.5, 19.35), Mat3D.dark_gold())
	# La galerie du public debout, au fond.
	Mat3D.box(world, Vector3(16, 0.25, 1.6), Vector3(0, 4.1, 18.8), Mat3D.dark_wood())
	Mat3D.box(world, Vector3(16, 0.08, 0.08), Vector3(0, 4.85, 18.0), Mat3D.gold())
	for x in range(-7, 8):
		Mat3D.box(world, Vector3(0.05, 0.7, 0.05), Vector3(x, 4.5, 18.0), Mat3D.gold())
	var fill := OmniLight3D.new()
	fill.position = Vector3(0, 4.5, 6.0)
	fill.light_color = Color("ffd6a0")
	fill.light_energy = 1.4
	fill.omni_range = 12.0
	world.add_child(fill)
	var face_light := SpotLight3D.new()
	face_light.position = Vector3(0, 6.0, 2.5)
	face_light.light_color = Color("ffe6c0")
	face_light.light_energy = 2.2
	face_light.spot_range = 16.0
	face_light.spot_angle = 50.0
	world.add_child(face_light)
	face_light.look_at(Vector3(0, 1.0, 8.4))

## Change de place dans la salle : sur l'estrade (tu vends) ou dans le public (tu achètes).
## La caméra glisse d'une place à l'autre.
func set_view(on_rostrum: bool, animate := true) -> void:
	var base := Vector3(0.1, 3.7, 1.0) if on_rostrum else Vector3(0.35, 1.75, 11.0)
	var target := Vector3(0.0, 0.7, 11.5) if on_rostrum else Vector3(0.6, 2.0, 1.6)
	auctioneer.visible = not on_rostrum
	if not animate or reduce_motion:
		_cam_base = base
		_cam_target = target
		return
	# On passe par-dessus la foule : un petit arc de grue.
	var tw := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	tw.tween_property(self, "_cam_base", base, 1.4)
	tw.tween_method(func(k: float): _cam_target = _cam_target.lerp(target, k), 0.0, 1.0, 1.4)

# --- Commandes -------------------------------------------------------------------------

## Pose la toile mise en vente sur le chevalet (le cadre s'adapte à son format).
func set_lot(tex: Texture2D, caption := "") -> void:
	var holder := canvas_mesh.get_parent() as Node3D
	for c in holder.get_children():
		if c != canvas_mesh:
			c.queue_free()
	var ratio := float(tex.get_width()) / tex.get_height()
	var h := 1.55
	var w := h * ratio
	if w > 1.9:
		w = 1.9
		h = w / ratio
	(canvas_mesh.mesh as QuadMesh).size = Vector2(w, h)
	var m := Mat3D.painting(tex)
	# La toile garde ses vraies couleurs : elle n'est pas brûlée par le projecteur.
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.9, 0.86, 0.8)
	canvas_mesh.material_override = m
	_frame(holder, w, h, 0.14, 0.0)
	_canvas_h = h
	lot_label.text = caption

func set_price(text: String) -> void:
	price_label.text = text
	var tw := create_tween()
	price_label.scale = Vector3(1.12, 1.12, 1.12)
	tw.tween_property(price_label, "scale", Vector3.ONE, 0.18)

## Coup de marteau. `on_hit` est appelé à l'impact (son, tampon, tremblement).
func strike(on_hit: Callable = Callable()) -> void:
	var tw := create_tween()
	tw.tween_property(self, "_arm_angle", 2.4, 0.22).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_arm_angle", 0.9, 0.09).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.tween_callback(func():
		for f in crowd: f.startle()
		for f in rivals.values(): f.startle())
	if on_hit.is_valid():
		tw.tween_callback(on_hit)
	tw.tween_interval(0.4)
	tw.tween_property(self, "_arm_angle", 0.0, 0.7).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)

## Le commissaire-priseur lève son marteau vers la salle (« une fois… »).
func gesture(n := 1) -> void:
	var tw := create_tween().set_trans(Tween.TRANS_SINE)
	tw.tween_property(self, "_arm_angle", 1.6 + 0.25 * n, 0.25).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_arm_angle", 0.0, 0.6).set_ease(Tween.EASE_IN_OUT)

## Toute la salle tourne la tête vers celui qui enchérit (x du monde).
func all_look(x: float) -> void:
	for f in crowd:
		f.look_at_world_x(x)
	for f in rivals.values():
		f.look_at_world_x(x)
	auctioneer.look_at_world_x(x)

func rival_x(id: String) -> float:
	var f: Figure3D = rivals.get(id)
	return f.global_position.x if f else 0.0

## Position à l'écran (pixels 1920 × 1080) d'un point de la salle.
func screen_pos(p: Vector3) -> Vector2:
	return camera.unproject_position(p) * Vector2(1920.0 / viewport.size.x, 1080.0 / viewport.size.y)

## Au-dessus de la tête d'un rival, à l'écran.
func rival_tag_pos(id: String) -> Vector2:
	var f: Figure3D = rivals.get(id)
	if f == null: return Vector2(-999, -999)
	return screen_pos(f.global_position + Vector3(0, 1.45, 0))

## Rapproche la caméra de la toile (ou revient à sa place dans la salle).
func zoom_painting(on: bool) -> void:
	if on == zoomed: return
	zoomed = on
	zoom_changed.emit(on)

## La toile à l'écran (pixels), pour savoir si on clique dessus.
func painting_rect() -> Rect2:
	var c := canvas_mesh.global_position
	var q := (canvas_mesh.mesh as QuadMesh).size
	var b := canvas_mesh.global_basis
	var a := screen_pos(c - b.x * q.x / 2 + b.y * q.y / 2)
	var z := screen_pos(c + b.x * q.x / 2 - b.y * q.y / 2)
	return Rect2(a, z - a).abs()

func _zoom_pose() -> Array:
	var c := canvas_mesh.global_position
	var n := canvas_mesh.global_basis.z.normalized()
	var d := _canvas_h / (2.0 * tan(deg_to_rad(36.0) / 2.0) * 0.74)
	return [c + n * d, c]

func _input(e: InputEvent) -> void:
	if rostrum and e is InputEventMouseMotion:
		_mouse = (e.position / Vector2(get_viewport().get_visible_rect().size)) * 2.0 - Vector2.ONE
	if rostrum: return
	if e is InputEventMouseButton and e.pressed:
		var pos: Vector2 = e.position * Vector2(1920, 1080) / get_viewport().get_visible_rect().size
		if e.button_index == MOUSE_BUTTON_WHEEL_UP and not zoomed:
			zoom_painting(true)
		elif e.button_index == MOUSE_BUTTON_WHEEL_DOWN and zoomed:
			zoom_painting(false)
		elif e.button_index == MOUSE_BUTTON_LEFT and (zoomed or painting_rect().has_point(pos)):
			zoom_painting(not zoomed)
	if e is InputEventKey and e.pressed and not e.echo and e.keycode == KEY_Z:
		zoom_painting(not zoomed)
	if e is InputEventMouseMotion:
		_mouse = (e.position / Vector2(get_viewport().get_visible_rect().size)) * 2.0 - Vector2.ONE

func _process(dt: float) -> void:
	_t += dt
	var calm := 0.3 if reduce_motion else 1.0
	# Caméra : on est assis, on respire, on suit un peu la souris (profondeur).
	var sway := Vector3(sin(_t * 0.31) * 0.05, sin(_t * 0.47) * 0.03, 0) * calm
	var par := Vector3(_mouse.x * (-0.35 if rostrum else 0.35), -_mouse.y * 0.15, 0) * calm
	_zoom = move_toward(_zoom, 1.0 if zoomed else 0.0, dt * (3.0 if reduce_motion else 1.6))
	var k := ease(_zoom, -2.4)
	var pose := _zoom_pose()
	var want: Vector3 = (_cam_base + sway + par).lerp(pose[0] + sway * 0.2, k)
	camera.position = camera.position.lerp(want, minf(1.0, dt * (3.0 + 9.0 * k)))
	camera.fov = lerpf(48.0, 36.0, k)
	camera.look_at((_cam_target + par * 0.3).lerp(pose[1], k))
	for i in _flames.size():
		var l: OmniLight3D = _flames[i]
		l.light_energy = (3.0 if i < 3 else 1.2) * (1.0 + (sin(_t * 9.0 + i) * 0.5 + sin(_t * 15.0 + i * 2.0) * 0.3) * 0.08)
	for i in _chandeliers.size():
		_chandeliers[i].rotation.z = sin(_t * 0.6 + i) * 0.012 * calm
	if _gavel_arm:
		_gavel_arm.rotation = Vector3(_arm_angle, 0, 0.15 + sin(_t * 1.1) * 0.03)

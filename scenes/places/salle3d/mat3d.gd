class_name Mat3D
extends RefCounted
## Matières de la maquette 3D (velours, bois, dorure, parquet, drap). Tout est fait ici,
## sans texture importée : des matériaux standard et deux petits shaders de motif.

const VELVET_WALL := preload("res://shaders/damask.gdshader")
const PARQUET := preload("res://shaders/parquet.gdshader")

static var _cache: Dictionary = {}

static func color(c: Color, rough := 0.8, metal := 0.0) -> StandardMaterial3D:
	var key := "c%s%.2f%.2f" % [c.to_html(), rough, metal]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	# Rendu peint : les ombres tombent en aplats nets, les reflets en taches.
	m.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	m.specular_mode = BaseMaterial3D.SPECULAR_TOON
	_cache[key] = m
	return m

static func gold() -> StandardMaterial3D:
	return color(Color("b8913e"), 0.5, 0.6)

static func dark_gold() -> StandardMaterial3D:
	return color(Color("8a6a2a"), 0.45, 0.7)

static func wood() -> StandardMaterial3D:
	return color(Color("4a2a16"), 0.55)

static func dark_wood() -> StandardMaterial3D:
	return color(Color("24140b"), 0.6)

static func cloth(c: Color) -> StandardMaterial3D:
	return color(c, 0.95)

static func skin() -> StandardMaterial3D:
	return color(Color("c99a7c"), 0.7)

static func emissive(c: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "e%s%.1f" % [c.to_html(), energy]
	if _cache.has(key):
		return _cache[key]
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_cache[key] = m
	return m

## Faisceau de lumière : un cône additif très léger.
static func beam(c: Color, a := 0.05) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = Color(c, a)
	m.no_depth_test = false
	m.disable_receive_shadows = true
	return m

static func velvet_wall() -> ShaderMaterial:
	if _cache.has("velvet"):
		return _cache["velvet"]
	var m := ShaderMaterial.new()
	m.shader = VELVET_WALL
	_cache["velvet"] = m
	return m

static func parquet() -> ShaderMaterial:
	if _cache.has("parquet"):
		return _cache["parquet"]
	var m := ShaderMaterial.new()
	m.shader = PARQUET
	_cache["parquet"] = m
	return m

static func painting(tex: Texture2D) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.roughness = 0.65
	return m

## Un pavé, ajouté à `parent`.
static func box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func cyl(parent: Node3D, r_top: float, r_bottom: float, h: float, pos: Vector3, mat: Material, segs := 20) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CylinderMesh.new()
	c.top_radius = r_top
	c.bottom_radius = r_bottom
	c.height = h
	c.radial_segments = segs
	c.rings = 1
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

static func sphere(parent: Node3D, r: float, pos: Vector3, mat: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2
	s.radial_segments = 20
	s.rings = 12
	mi.mesh = s
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi

static func capsule(parent: Node3D, r: float, h: float, pos: Vector3, mat: Material, scale := Vector3.ONE) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var c := CapsuleMesh.new()
	c.radius = r
	c.height = h
	c.radial_segments = 16
	c.rings = 6
	mi.mesh = c
	mi.material_override = mat
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi

static func torus(parent: Node3D, inner: float, outer: float, pos: Vector3, mat: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var t := TorusMesh.new()
	t.inner_radius = inner
	t.outer_radius = outer
	t.rings = 24
	t.ring_segments = 8
	mi.mesh = t
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

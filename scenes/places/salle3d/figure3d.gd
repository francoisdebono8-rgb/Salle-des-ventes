class_name Figure3D
extends Node3D
## Un personnage de la maquette, en formes simples : manteau, épaules, tête, chapeau.
## Il respire, tourne la tête vers ce qui se passe, lève sa palette, se tasse quand il lâche.
## Assis (le public) ou debout (le commissaire-priseur, le clerc).

var hat := "feutre"          # feutre, cloche, melon, plume, aucun
var coat := Color("2a2622")
var hat_color := Color("2b2724")
var hair := Color("2a1c12")
var seated := true
var paddle_number := 0       # 0 = pas de palette
var breath_speed := 1.0
var face := false            # yeux, sourcils, moustache (vu de face)
var legs := false            # debout en entier (visiteurs de la galerie) : jambes et marche
var walking := 0.0           # 0 = immobile, 1 = marche (balancement des jambes)

var look_at_x := 0.0         # où il regarde (x du monde), lissé
var lift := 0.0              # palette levée (0-1), lissé
var slump := 0.0             # tassé dans l'ombre (0-1), lissé
var nerve := 0.0             # nervosité (0-1)
var _lift_to := 0.0
var _slump_to := 0.0
var _look_to := 0.0
var _t := randf() * 10.0
var _torso: Node3D
var _head: Node3D
var _arm: Node3D
var _legs: Array[Node3D] = []

func build() -> Figure3D:
	var y0 := 0.45 if seated else (0.8 if legs else 0.0)
	if legs and not seated:
		for sx in [-1.0, 1.0]:
			var hip := Node3D.new()
			hip.position = Vector3(0.08 * sx, 0.82, 0)
			add_child(hip)
			Mat3D.cyl(hip, 0.065, 0.055, 0.78, Vector3(0, -0.39, 0), Mat3D.cloth(coat.darkened(0.35)))
			Mat3D.box(hip, Vector3(0.1, 0.06, 0.2), Vector3(0, -0.79, -0.04), Mat3D.color(Color("140c08"), 0.4))
			_legs.append(hip)
	_torso = Node3D.new()
	_torso.position = Vector3(0, y0, 0)
	add_child(_torso)
	var coat_m := Mat3D.cloth(coat)
	# Manteau : un tronc évasé et des épaules arrondies.
	var body_h := 0.62 if seated else 0.78
	Mat3D.cyl(_torso, 0.17, 0.25, body_h, Vector3(0, body_h / 2, 0), coat_m)
	Mat3D.sphere(_torso, 0.2, Vector3(0, body_h - 0.02, 0), coat_m, Vector3(1.25, 0.55, 0.85))
	if seated:
		# Les cuisses, vers l'avant (vers l'estrade, -z).
		Mat3D.box(_torso, Vector3(0.36, 0.14, 0.42), Vector3(0, 0.02, -0.2), coat_m)
	# Tête.
	_head = Node3D.new()
	_head.position = Vector3(0, body_h + 0.13, 0)
	_torso.add_child(_head)
	Mat3D.cyl(_head, 0.05, 0.06, 0.1, Vector3(0, -0.06, 0), Mat3D.skin())
	Mat3D.sphere(_head, 0.1, Vector3(0, 0.06, 0), Mat3D.skin(), Vector3(0.95, 1.12, 1.0))
	Mat3D.sphere(_head, 0.106, Vector3(0, 0.07, 0.025), Mat3D.cloth(hair), Vector3(1.04, 1.06, 0.98))
	_build_hat()
	if face:
		var ink := Mat3D.color(Color("1a120c"), 0.5)
		for sx in [-1.0, 1.0]:
			Mat3D.sphere(_head, 0.013, Vector3(0.035 * sx, 0.075, -0.093), ink)
			Mat3D.box(_head, Vector3(0.035, 0.008, 0.01), Vector3(0.035 * sx, 0.105, -0.092), Mat3D.cloth(hair))
		Mat3D.sphere(_head, 0.018, Vector3(0, 0.05, -0.102), Mat3D.skin(), Vector3(0.8, 1.2, 1))
		Mat3D.box(_head, Vector3(0.06, 0.012, 0.012), Vector3(0, 0.022, -0.095), Mat3D.cloth(hair.darkened(0.2)))
	# Bras droit (côté +x) : il porte la palette.
	_arm = Node3D.new()
	_arm.position = Vector3(0.21, body_h - 0.06, 0)
	_torso.add_child(_arm)
	var sleeve := Mat3D.capsule(_arm, 0.055, 0.5, Vector3(0, -0.2, -0.04), coat_m)
	sleeve.rotation = Vector3(-0.35, 0, 0)
	if paddle_number > 0:
		var stick := Mat3D.cyl(_arm, 0.012, 0.012, 0.34, Vector3(0, -0.36, -0.28), Mat3D.wood())
		stick.rotation = Vector3(-1.2, 0, 0)
		var pad := Node3D.new()
		pad.position = Vector3(0, -0.29, -0.46)
		_arm.add_child(pad)
		var disk := Mat3D.cyl(pad, 0.11, 0.11, 0.012, Vector3.ZERO, Mat3D.color(Color("efe3c8"), 0.7))
		disk.rotation = Vector3(PI / 2, 0, 0)
		for side in [-1.0, 1.0]:
			var l := Label3D.new()
			l.text = str(paddle_number)
			l.font = UI.F_DISPLAY
			l.font_size = 64
			l.pixel_size = 0.0016
			l.modulate = Color("2b1a12")
			l.outline_size = 0
			l.position = Vector3(0, 0, 0.008 * side)
			l.rotation = Vector3(0, 0.0 if side > 0 else PI, 0)
			l.shaded = true
			pad.add_child(l)
	return self

func _build_hat() -> void:
	var m := Mat3D.cloth(hat_color)
	var band := Mat3D.cloth(hat_color.darkened(0.5))
	match hat:
		"feutre":
			Mat3D.cyl(_head, 0.085, 0.11, 0.11, Vector3(0, 0.2, 0.0), m)
			Mat3D.cyl(_head, 0.19, 0.2, 0.012, Vector3(0, 0.145, 0.0), m)
			Mat3D.cyl(_head, 0.112, 0.112, 0.025, Vector3(0, 0.165, 0.0), band)
		"melon":
			Mat3D.sphere(_head, 0.115, Vector3(0, 0.17, 0), m, Vector3(1, 0.85, 1))
			Mat3D.torus(_head, 0.11, 0.17, Vector3(0, 0.13, 0), m)
		"casquette":
			Mat3D.sphere(_head, 0.115, Vector3(0, 0.14, 0.0), m, Vector3(1.1, 0.5, 1.15))
			Mat3D.box(_head, Vector3(0.16, 0.012, 0.09), Vector3(0, 0.12, -0.13), m)
		"cloche":
			Mat3D.sphere(_head, 0.125, Vector3(0, 0.12, 0.01), m, Vector3(1.05, 0.95, 1.05))
			Mat3D.cyl(_head, 0.15, 0.16, 0.012, Vector3(0, 0.06, 0.01), m)
		"plume":
			Mat3D.sphere(_head, 0.12, Vector3(0, 0.13, 0.01), m, Vector3(1.05, 0.8, 1.05))
			Mat3D.cyl(_head, 0.17, 0.18, 0.012, Vector3(0, 0.08, 0.01), m)
			var f := Mat3D.capsule(_head, 0.018, 0.3, Vector3(0.09, 0.25, 0.04), Mat3D.cloth(Color("e8dcc0")))
			f.rotation = Vector3(0.3, 0, -0.6)
		_:
			pass

# --- Commandes ---------------------------------------------------------------------------

func raise_paddle(on := true) -> void:
	_lift_to = 1.0 if on else 0.0

func drop_out() -> void:
	_lift_to = 0.0
	_slump_to = 1.0

func reset() -> void:
	_lift_to = 0.0
	_slump_to = 0.0
	nerve = 0.0

func look_at_world_x(x: float) -> void:
	_look_to = x

## Sursaut (au coup de marteau).
func startle() -> void:
	if _torso == null: return
	var tw := create_tween()
	tw.tween_property(_torso, "position:y", _torso.position.y + 0.04, 0.08)
	tw.tween_property(_torso, "position:y", _torso.position.y, 0.3).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)

func _process(dt: float) -> void:
	if _torso == null: return
	_t += dt * breath_speed * (1.0 + nerve * 1.5)
	lift = move_toward(lift, _lift_to, dt * 4.0)
	slump = move_toward(slump, _slump_to, dt * 1.5)
	look_at_x = lerpf(look_at_x, _look_to, dt * 3.0)
	var breathe := sin(_t * 1.6) * 0.008
	_torso.scale = Vector3(1.0 + breathe, 1.0 - breathe * 0.5 - slump * 0.06, 1.0 + breathe)
	_torso.rotation.x = slump * 0.18
	if not _legs.is_empty():
		var sw := sin(_t * 7.0) * 0.45 * walking
		_legs[0].rotation.x = sw
		_legs[1].rotation.x = -sw
		_torso.position.y = 0.8 + absf(sin(_t * 7.0)) * 0.025 * walking
	# La tête se tourne vers ce qui l'intéresse, avec un petit tic quand il est nerveux.
	var dx := look_at_x - global_position.x
	var yaw := clampf(-dx * 0.18, -0.7, 0.7)
	_head.rotation.y = yaw + sin(_t * 9.0) * 0.04 * nerve
	_head.rotation.x = slump * 0.35 + sin(_t * 0.7) * 0.02
	# La palette se lève devant lui.
	var e := ease(lift, -2.0)
	_arm.rotation = Vector3(e * 2.1, 0, e * 0.25)

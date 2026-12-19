class_name Fx
extends RefCounted
## Boîte à outils du « jus ». Valeurs de départ dans data/balance.tres.

## Arrêt sur image : fige le jeu quelques millisecondes (coup de marteau, faux démasqué).
static func hitstop(tree: SceneTree, ms: int) -> void:
	Engine.time_scale = 0.05
	await tree.create_timer(ms / 1000.0, true, false, true).timeout
	Engine.time_scale = 1.0

## Tremblement à traumatisme : l'amplitude décroît, le tremblement suit le carré.
static func shake(node: Control, strength_px: float, duration: float = 0.25) -> void:
	var origin := node.position
	var t := 0.0
	while t < duration and is_instance_valid(node):
		var trauma := 1.0 - t / duration
		var a := strength_px * trauma * trauma
		node.position = origin + Vector2(randf_range(-a, a), randf_range(-a, a))
		await node.get_tree().process_frame
		t += node.get_process_delta_time()
	if is_instance_valid(node):
		node.position = origin

## Flash blanc sur un élément.
static func flash(node: CanvasItem) -> void:
	var tw := node.create_tween()
	node.modulate = Color(3, 3, 3)
	tw.tween_property(node, "modulate", Color.WHITE, 0.08)

## Écrasement puis retour élastique (boutons, tampons, jetons).
static func squash(node: Control, amount: float = 0.15) -> void:
	node.pivot_offset = node.size / 2
	var tw := node.create_tween().set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	node.scale = Vector2(1 + amount, 1 - amount)
	tw.tween_property(node, "scale", Vector2.ONE, 0.35)

## Compteur qui roule jusqu'à une valeur (0,4 s par défaut).
static func roll_label(label: Label, from: float, to: float, duration: float, fmt: Callable) -> Tween:
	var tw := label.create_tween()
	tw.tween_method(func(v): label.text = fmt.call(v), from, to, duration)\
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	return tw

static func francs(v: float) -> String:
	var n := int(round(v))
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = " " + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out + " F"

## Pluie de confettis dorés (adjugé, vernissage qui couvre la dette).
static func confetti(parent: Control, global_pos: Vector2, amount: int = 18) -> void:
	var p := CPUParticles2D.new()
	p.one_shot = true
	p.amount = amount
	p.lifetime = 1.2
	p.explosiveness = 0.95
	p.direction = Vector2(0, -1)
	p.spread = 70
	p.initial_velocity_min = 260
	p.initial_velocity_max = 520
	p.gravity = Vector2(0, 900)
	p.angular_velocity_min = -360
	p.angular_velocity_max = 360
	p.scale_amount_min = 6
	p.scale_amount_max = 11
	var grad := Gradient.new()
	grad.set_color(0, Color("d4a94e"))
	grad.set_color(1, Color("efe3c8", 0.0))
	p.color_ramp = grad
	parent.add_child(p)
	p.global_position = global_pos
	p.emitting = true
	parent.get_tree().create_timer(2.0).timeout.connect(p.queue_free)

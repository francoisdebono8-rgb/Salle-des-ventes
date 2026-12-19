class_name Juice
extends RefCounted
## Les retours d'action (cahier des charges, section 5), en un seul point d'entrée :
## Juice.feedback(niveau, position). Chaque action a un retour image + son en moins de 100 ms.
## Réglages respectés : tremblement 0-100 %, réduire les éclairs, réduire les mouvements.

enum { SMALL, MEDIUM, BIG }

static func _tree() -> SceneTree:
	return Engine.get_main_loop() as SceneTree

static func _game() -> Node:
	return _tree().root.get_node_or_null("Game")

static func _audio() -> Node:
	return _tree().root.get_node_or_null("Audio")

static func setting(name: String, default: Variant) -> Variant:
	var g := _game()
	return g.get(name) if g and g.get(name) != null else default

## Le point d'entrée unique. stage : le nœud qui tremble (la scène en cours).
static func feedback(level: int, pos: Vector2 = Vector2.ZERO, stage: Control = null, sound := "") -> void:
	var a := _audio()
	if a and sound != "" and a.has_method(sound):
		a.call(sound)
	var shake_k: float = setting("shake", 1.0)
	match level:
		SMALL:
			pass
		MEDIUM:
			Fx.hitstop(_tree(), 60)
			if stage and shake_k > 0:
				Fx.shake(stage, 8.0 * shake_k, 0.2)
		BIG:
			Fx.hitstop(_tree(), 120)
			if stage and shake_k > 0:
				Fx.shake(stage, 22.0 * shake_k, 0.5)
			if stage and not setting("reduce_flash", false):
				_flash(stage)
			if stage:
				Fx.confetti(stage, pos, 40)

static func _flash(stage: Control) -> void:
	var r := ColorRect.new()
	r.color = Color(1, 0.95, 0.8, 0.35)
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.set_anchors_preset(Control.PRESET_FULL_RECT)
	stage.add_child(r)
	var tw := r.create_tween()
	tw.tween_property(r, "color:a", 0.0, 0.25)
	tw.tween_callback(r.queue_free)

## Survol x1,03 en 150 ms, pression x0,95, clic sonore distinct (avancer / confirmer / annuler).
static func button(b: Control, click := "confirm") -> void:
	b.mouse_entered.connect(func():
		b.pivot_offset = b.size / 2
		b.create_tween().tween_property(b, "scale", Vector2(1.03, 1.03), 0.15))
	b.mouse_exited.connect(func():
		b.create_tween().tween_property(b, "scale", Vector2.ONE, 0.15))
	if b is BaseButton:
		b.button_down.connect(func():
			b.pivot_offset = b.size / 2
			b.scale = Vector2(0.95, 0.95)
			var a := _audio()
			if a: a.click(click))
		b.button_up.connect(func():
			b.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).tween_property(b, "scale", Vector2(1.03, 1.03), 0.18))

## Chiffre qui saute (x1,12 -> 1 en 250 ms).
static func bump(c: Control, amount := 1.12) -> void:
	c.pivot_offset = c.size / 2
	c.scale = Vector2(amount, amount)
	c.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT).tween_property(c, "scale", Vector2.ONE, 0.25)

## Mouvement d'entrée (glisse + fondu), sauf si l'on a demandé de réduire les mouvements.
static func enter(c: CanvasItem, from_offset := Vector2(0, 30), duration := 0.35, delay := 0.0) -> void:
	var still: bool = setting("reduce_motion", false)
	c.modulate.a = 0.0
	var tw := c.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	if delay > 0: tw.tween_interval(delay)
	if c is Control and not still:
		var target: Vector2 = c.position
		c.position = target + from_offset
		tw.tween_property(c, "position", target, duration)
		tw.parallel().tween_property(c, "modulate:a", 1.0, duration * 0.7)
	else:
		tw.tween_property(c, "modulate:a", 1.0, duration * 0.7)

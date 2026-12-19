class_name PhaseView
extends Control
## Un « temps » de la semaine. Reçoit les événements du cerveau et les met en scène.
## Quand il a fini, il appelle main.advance() qui ouvre le temps suivant.

var main: Node

func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_PASS

## Où la lumière tombe (centre et étendue de la zone éclairée, en UV d'écran).
func light() -> Array:
	return [Vector2(0.5, 0.45), Vector2(0.6, 0.75), 0.85]

func enter() -> void:
	pass

func on_event(_ev: Dictionary) -> void:
	pass

func s() -> RunState:
	return Game.state

func act(a: Dictionary) -> Array[Dictionary]:
	return Game.dispatch(a)

## Ajoute un enfant à une position absolue.
func put(c: Control, pos: Vector2, parent: Control = null) -> Control:
	(parent if parent else self).add_child(c)
	c.position = pos
	return c

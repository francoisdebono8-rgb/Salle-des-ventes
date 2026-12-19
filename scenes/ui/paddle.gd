class_name Paddle
extends Button
## La palette bleue n° 27 du joueur. Maintenir = palette levée. Lâcher = sortir.
## Elle se lève tant qu'on appuie (souris, espace, appui long, bouton A).

signal raised
signal lowered

var up := false
var lift := 0.0
var locked := false

func _init() -> void:
	flat = true
	action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(220, 330)
	size = Vector2(220, 330)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

func _ready() -> void:
	button_down.connect(lift_paddle)
	button_up.connect(release)

func lift_paddle() -> void:
	if up or locked: return
	up = true
	raised.emit()

func release() -> void:
	if not up: return
	up = false
	lowered.emit()

func _process(dt: float) -> void:
	lift = move_toward(lift, 1.0 if up else 0.0, dt * 8.0)
	queue_redraw()

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.keycode == KEY_SPACE and not e.echo:
		if e.pressed: lift_paddle()
		else: release()
		get_viewport().set_input_as_handled()
	elif e is InputEventJoypadButton and e.button_index == JOY_BUTTON_A:
		if e.pressed: lift_paddle()
		else: release()

func _draw() -> void:
	var y := 150.0 - lift * 110.0
	var c := Vector2(110, y)
	draw_line(c + Vector2(0, 60), Vector2(110, 330), Color("6e431e"), 16.0)
	draw_circle(c + Vector2(0, 8), 92, Color(0, 0, 0, 0.35))
	draw_circle(c, 92, UI.KLEIN if not locked else UI.KLEIN.darkened(0.5))
	draw_arc(c, 92, 0, TAU, 48, UI.KLEIN_DARK, 7.0)
	if up:
		draw_arc(c, 104, 0, TAU, 48, Color(UI.CREAM, 0.35), 4.0)
	var f: Font = UI.F_DISPLAY
	var w := f.get_string_size("27", HORIZONTAL_ALIGNMENT_LEFT, -1, 78).x
	draw_string(f, c + Vector2(-w / 2, 28), "27", HORIZONTAL_ALIGNMENT_LEFT, -1, 78, Color.WHITE)

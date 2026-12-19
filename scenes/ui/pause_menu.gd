class_name PauseMenu
extends CanvasLayer
## Menu pause (Échap) : le jeu se fige, le décor aussi.
## Reprendre, vitesse des animations, plein écran, volume, retour au titre, quitter.

signal to_title

var _root: Control
var _speed: Button
var _full: Button


func _ready() -> void:
	layer = 60
	process_mode = Node.PROCESS_MODE_ALWAYS
	visible = false
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.01, 0.02, 0.72)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(veil)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.add_child(center)
	var panel := DecoPanel.make(48, 0.94)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	v.custom_minimum_size.x = 460
	panel.add_child(v)
	var t := Palette.title("Pause", 64, Palette.GOLD)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	var resume := _item("Reprendre", Palette.BLUE)
	resume.pressed.connect(close)
	v.add_child(resume)
	_speed = _item("", Palette.RED)
	_speed.pressed.connect(func():
		Game.speed = {1.0: 2.0, 2.0: 4.0, 4.0: 1.0}[Game.speed]
		_sync())
	v.add_child(_speed)
	_full = _item("", Palette.RED)
	_full.pressed.connect(func():
		var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED if fs else DisplayServer.WINDOW_MODE_FULLSCREEN)
		_sync())
	v.add_child(_full)
	var vol := HBoxContainer.new()
	vol.add_theme_constant_override("separation", 16)
	vol.add_child(Palette.label("Volume", 22, Palette.CREAM))
	var slider := HSlider.new()
	slider.min_value = 0.0
	slider.max_value = 1.0
	slider.step = 0.05
	slider.value = db_to_linear(AudioServer.get_bus_volume_db(0))
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	slider.value_changed.connect(func(x): AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, 0.001))); AudioServer.set_bus_mute(0, x <= 0.0))
	vol.add_child(slider)
	v.add_child(vol)
	var back := _item("Retour au titre", Palette.RED)
	back.pressed.connect(func(): close(); to_title.emit())
	v.add_child(back)
	var quit := _item("Quitter le jeu", Palette.RED)
	quit.pressed.connect(func(): get_tree().quit())
	v.add_child(quit)
	v.add_child(Palette.label("La partie est sauvegardée à chaque action.", 17, Palette.MUTED))


func _item(text: String, color: Color) -> Button:
	var b := Palette.button(text, color, 24)
	b.custom_minimum_size = Vector2(460, 60)
	return b


func _sync() -> void:
	_speed.text = "Animations : ×%d" % int(Game.speed)
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
	_full.text = "Fenêtre" if fs else "Plein écran"


func open() -> void:
	_sync()
	visible = true
	get_tree().paused = true
	_root.modulate.a = 0.0
	create_tween().tween_property(_root, "modulate:a", 1.0, 0.15)


func close() -> void:
	visible = false
	get_tree().paused = false


func _unhandled_input(e: InputEvent) -> void:
	if e.is_action_pressed("ui_cancel") and visible:
		close()
		get_viewport().set_input_as_handled()

class_name PaintingCard
extends Control
## Une toile sous forme de carte. Image provisoire : un aplat de la couleur dominante.
## Le support (ce Control) reste fixe dans son conteneur ; le corps (_body) se soulève
## et grossit au survol et à la sélection (valeurs de la recherche UI).

signal clicked(card: PaintingCard)

const SIZE := Vector2(240, 340)

var lot: Lot
var selected := false:
	set(v):
		selected = v
		_apply_pose()
var _hover := false
var _body: PanelContainer
var _info: Label
var _canvas: ColorRect
var _stamp: Label

func setup(l: Lot, show_estimate := true, show_effect := false) -> PaintingCard:
	lot = l
	custom_minimum_size = SIZE
	_body = PanelContainer.new()
	_body.size = SIZE
	_body.custom_minimum_size = SIZE
	_body.pivot_offset = SIZE / 2
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_theme_stylebox_override("panel", Palette.panel(Color("2a231d")))
	add_child(_body)
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_body.add_child(v)
	_canvas = ColorRect.new()
	_canvas.color = Palette.PAINT.get(l.painting.color, Palette.MUTED)
	_canvas.custom_minimum_size = Vector2(208, 170)
	v.add_child(_canvas)
	var t := Palette.label(l.painting.title, 18)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	t.custom_minimum_size.x = 208
	v.add_child(t)
	v.add_child(Palette.label("%s, %d" % [l.painting.artist.display_name, l.painting.year], 15, Palette.MUTED))
	_info = Palette.label("Estimation : " + Fx.francs(l.estimate) if show_estimate else "", 16, Palette.GOLD)
	v.add_child(_info)
	if show_effect and not l.painting.effects.is_empty():
		var e := Palette.label(l.painting.effects[0].label, 14, Palette.CREAM)
		e.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		e.custom_minimum_size.x = 208
		v.add_child(e)
	_stamp = Palette.label("", 44, Palette.FAKE)
	_stamp.position = Vector2(40, 55)
	_stamp.visible = false
	_canvas.add_child(_stamp)
	for c in v.get_children():
		if c is Control: c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mouse_entered.connect(func(): _hover = true; _apply_pose())
	mouse_exited.connect(func(): _hover = false; _apply_pose())
	return self

func set_info(text: String, color := Palette.GOLD) -> void:
	_info.text = text
	_info.add_theme_color_override("font_color", color)

func stamp(text: String, color: Color) -> void:
	_stamp.text = text
	_stamp.add_theme_color_override("font_color", color)
	_stamp.visible = true
	_stamp.pivot_offset = Vector2(60, 25)
	_stamp.scale = Vector2(2.2, 2.2)
	_stamp.rotation = -0.2
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tw.tween_property(_stamp, "scale", Vector2.ONE, 0.18)

func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		clicked.emit(self)

func _apply_pose() -> void:
	if _body == null or not is_inside_tree():
		return
	var bal: Balance = Game.bal
	var lift := bal.select_lift_px if selected else (bal.hover_lift_px if _hover else 0.0)
	var sc := bal.select_scale if selected else (bal.hover_scale if _hover else 1.0)
	var tw := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT).set_parallel()
	tw.tween_property(_body, "scale", Vector2(sc, sc), 0.12)
	tw.tween_property(_body, "position:y", -lift, 0.12)
	tw.tween_property(_body, "modulate", Color(1.15, 1.1, 0.95) if selected else Color.WHITE, 0.12)

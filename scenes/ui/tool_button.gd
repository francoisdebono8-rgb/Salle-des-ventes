class_name ToolButton
extends Button
## Un outil de l'expert, en rond (loupe, lampe UV, radio). Dessiné, pas une boîte.

var tool := "uv"
var active := false:
	set(v):
		active = v
		queue_redraw()
var locked := false:
	set(v):
		locked = v
		queue_redraw()
var caption := ""
var _t := 0.0

const COL := {"uv": Color("9c7bff"), "loupe": Color("e8c877"), "radio": Color("bfe3ff")}

func _init() -> void:
	flat = true
	focus_mode = Control.FOCUS_ALL
	custom_minimum_size = Vector2(110, 130)
	size = Vector2(110, 130)
	for st in ["normal", "hover", "pressed", "focus", "disabled"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())

func _ready() -> void:
	Juice.button(self, "advance")

func _process(dt: float) -> void:
	_t += dt
	if active: queue_redraw()

func _draw() -> void:
	var c := Vector2(size.x / 2, 46)
	var r := 42.0 if active else 34.0
	var col: Color = COL.get(tool, UI.CREAM)
	if active:
		var pulse := 0.5 + 0.5 * sin(_t * 4.0)
		draw_circle(c, r + 6 + pulse * 8, Color(col, 0.18 * (1.0 - pulse)))
		draw_circle(c, r, col.darkened(0.7))
		draw_arc(c, r, 0, TAU, 48, col, 3.0)
	elif locked:
		for i in 16:
			var a := TAU * i / 16
			draw_arc(c, r, a, a + TAU / 32, 4, Color("8c7466"), 2.0)
	else:
		draw_circle(c, r, Color(1, 0.95, 0.85, 0.08))
		draw_arc(c, r, 0, TAU, 48, Color(col, 0.6), 2.0)
	var ic := col if not locked else Color("8c7466")
	match tool:
		"loupe":
			draw_arc(c + Vector2(-5, -5), 13, 0, TAU, 24, ic, 3.0)
			draw_line(c + Vector2(5, 5), c + Vector2(16, 16), ic, 4.0)
		"uv":
			draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -16), c + Vector2(9, -16), c + Vector2(5, 2), c + Vector2(-5, 2)]), ic)
			for a in [-0.6, 0.0, 0.6]:
				var d := Vector2(sin(a), cos(a))
				draw_line(c + Vector2(0, 6) + d * 6, c + Vector2(0, 6) + d * 16, ic, 2.5)
		"radio":
			if locked:
				draw_rect(Rect2(c + Vector2(-10, -2), Vector2(20, 16)), ic, false, 2.5)
				draw_arc(c + Vector2(0, -2), 7, PI, TAU, 12, ic, 2.5)
			else:
				draw_rect(Rect2(c + Vector2(-13, -15), Vector2(26, 30)), ic, false, 2.5)
				for i in 3:
					draw_line(c + Vector2(-7, -8 + i * 8), c + Vector2(7, -8 + i * 8), ic, 2.0)
	var f: Font = UI.F_BODY
	var fs := 18 if active else 16
	var tw := f.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	draw_string(f, Vector2(size.x / 2 - tw / 2, 116), caption, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col.lightened(0.3) if active else Color(UI.MUTED, 0.5 if locked else 0.9))

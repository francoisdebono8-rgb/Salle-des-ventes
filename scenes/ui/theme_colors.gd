class_name Palette
extends RefCounted
## Couleurs provisoires « film noir chic 1958 ». À remplacer par la bible artistique.

const BG := Color("14110f")
const PANEL := Color("201b17")
const CREAM := Color("e9dfc8")
const GOLD := Color("c9a24a")
const MUTED := Color("8c8170")
const BLUE := Color("2f5d8a")
const RED := Color("8a2f2f")
const FAKE := Color("c0392b")
const REAL := Color("3e8e5a")

const PAINT := {
	&"bleu": Color("2d4a7a"), &"rouge": Color("8e2b25"), &"ocre": Color("b07a32"),
	&"vert": Color("3d6b45"), &"noir": Color("2a2a2e"),
}

static func label(text: String, size: int = 22, color: Color = CREAM) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

static func button(text: String, color: Color, size: int = 26) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(320, 72)
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.12 if st == "hover" else 0.0).darkened(0.25 if st == "pressed" else 0.0)
		if st == "disabled":
			sb.bg_color = color.darkened(0.6)
		sb.set_corner_radius_all(6)
		sb.content_margin_left = 24
		sb.content_margin_right = 24
		b.add_theme_stylebox_override(st, sb)
	return b

static func panel(color: Color = PANEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(8)
	sb.set_content_margin_all(16)
	return sb

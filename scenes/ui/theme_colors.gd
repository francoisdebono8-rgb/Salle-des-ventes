class_name Palette
extends RefCounted
## Direction artistique B (choisie le 19/12) : affiche de cinéma années 50, façon Saul Bass.
## Aplats bordeaux, crème, noir et or.

const BG := Color("170d0f")
const PANEL := Color("2a1418")
const BURGUNDY := Color("6e1a1f")
const CREAM := Color("efe3c8")
const GOLD := Color("d4a94e")
const MUTED := Color("a8957a")
const BLUE := Color("2c4f6e")
const RED := Color("9e2328")

const DISPLAY_FONT := preload("res://assets/fonts/AbrilFatface-Regular.ttf")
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

## Titre en police d'affiche (Abril Fatface).
static func title(text: String, size: int = 48, color: Color = CREAM) -> Label:
	var l := label(text, size, color)
	l.add_theme_font_override("font", DISPLAY_FONT)
	return l

static func button(text: String, color: Color, size: int = 26) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_color_override("font_color", CREAM)
	b.add_theme_color_override("font_hover_color", Color.WHITE)
	b.custom_minimum_size = Vector2(320, 72)
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = color.lightened(0.12 if st == "hover" else 0.0).darkened(0.25 if st == "pressed" else 0.0)
		if st == "disabled":
			sb.bg_color = color.darkened(0.6)
		sb.set_corner_radius_all(2)
		sb.border_color = CREAM if st == "hover" else color.lightened(0.35)
		sb.set_border_width_all(3)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_offset = Vector2(6, 6)
		sb.shadow_size = 0
		sb.content_margin_left = 24
		sb.content_margin_right = 24
		b.add_theme_stylebox_override(st, sb)
	return b

## Cadre doré de tableau : passe-partout crème, bordure or, ombre portée franche.
static func gilded_frame() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = CREAM
	sb.border_color = GOLD
	sb.set_border_width_all(7)
	sb.set_content_margin_all(14)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_offset = Vector2(8, 10)
	sb.shadow_size = 1
	return sb

static func panel(color: Color = PANEL) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(2)
	sb.set_content_margin_all(16)
	return sb

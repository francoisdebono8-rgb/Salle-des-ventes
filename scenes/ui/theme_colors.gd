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

## Bouton Art déco : biseauté (skew), filet d'or, ombre franche.
## Couleur BLUE (ou absente) = action principale dorée ; RED = action secondaire, en creux.
static func button(text: String, color: Color = BLUE, size: int = 26) -> Button:
	var b := Button.new()
	b.text = text
	var primary := color == BLUE
	var secondary := color == RED
	b.add_theme_font_override("font", DISPLAY_FONT)
	b.add_theme_color_override("font_color", BG if primary else CREAM)
	b.add_theme_color_override("font_hover_color", BG if primary else Color.WHITE)
	b.add_theme_color_override("font_pressed_color", BG if primary else CREAM)
	b.add_theme_color_override("font_disabled_color", Color(CREAM, 0.35))
	b.add_theme_color_override("font_focus_color", BG if primary else CREAM)
	b.custom_minimum_size = Vector2(320, 72)
	b.add_theme_font_size_override("font_size", size)
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		var base: Color = GOLD if primary else (Color(BG, 0.7) if secondary else color)
		sb.bg_color = base.lightened(0.15 if st == "hover" else 0.0).darkened(0.2 if st == "pressed" else 0.0)
		if st == "disabled":
			sb.bg_color = Color(BG, 0.6)
		if st == "focus":
			sb.draw_center = false
		sb.skew = Vector2(0.22, 0.0)
		sb.border_color = CREAM if st in ["hover", "focus"] else (GOLD.lightened(0.25) if primary else GOLD)
		if st == "disabled":
			sb.border_color = Color(GOLD, 0.3)
		sb.set_border_width_all(2)
		sb.border_width_bottom = 5 if st != "pressed" else 2
		sb.shadow_color = Color(0, 0, 0, 0.55)
		sb.shadow_offset = Vector2(7, 7) if st != "pressed" else Vector2(2, 2)
		sb.shadow_size = 1
		sb.content_margin_left = 34
		sb.content_margin_right = 34
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		b.add_theme_stylebox_override(st, sb)
	return b

## Titre de section Art déco : police d'affiche entre deux filets d'or en gradins.
static func heading(text: String, size: int = 34) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	h.alignment = BoxContainer.ALIGNMENT_BEGIN
	var l := title(text, size, CREAM)
	h.add_child(l)
	var rule := Control.new()
	rule.custom_minimum_size = Vector2(160, size)
	rule.draw.connect(func():
		var y := rule.size.y * 0.55
		rule.draw_line(Vector2(0, y), Vector2(rule.size.x, y), GOLD, 2.0)
		rule.draw_line(Vector2(0, y + 6), Vector2(rule.size.x * 0.6, y + 6), Color(GOLD, 0.5), 1.0)
		rule.draw_colored_polygon(PackedVector2Array([Vector2(rule.size.x, y - 6), Vector2(rule.size.x + 6, y), Vector2(rule.size.x, y + 6), Vector2(rule.size.x - 6, y)]), GOLD))
	h.add_child(rule)
	return h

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

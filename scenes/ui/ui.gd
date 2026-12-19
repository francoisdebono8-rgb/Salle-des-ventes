class_name UI
extends RefCounted
## Kit visuel de la refonte (cahier des charges, section 4).
## Aucune barre latérale, aucun panneau rectangulaire : tout est un objet de la scène
## (papier épinglé, pièce, palette, silhouettes, médaillons, cadres dorés).
## Le bleu Klein ne sert qu'aux actions, le rouge qu'au danger.

const VELVET := Color("2b0a12")
const WALL := Color("5e1622")
const GOLD := Color("b8913e")
const GOLD_LIGHT := Color("e8c877")
const PAPER := Color("efe3c8")
const INK := Color("2b1a12")
const CREAM := Color("f3e8d2")
const MUTED := Color("d9c29a")
const KLEIN := Color("1f3bd1")
const KLEIN_DARK := Color("142682")
const DANGER := Color("e0412b")
const SEAL := Color("9e1b2b")
const GREEN := Color("2f7a3a")
const UV := Color("9c7bff")

const F_DISPLAY := preload("res://assets/fonts/AbrilFatface-Regular.ttf")
const F_HAND := preload("res://assets/fonts/SpecialElite-Regular.ttf")
const F_BODY := preload("res://assets/fonts/body.tres")

## Texte. kind : "display" (chiffres, titres), "hand" (notes, noms), "body".
static func text(t: String, size: int = 22, color: Color = CREAM, kind := "body", shadow := true) -> Label:
	var l := Label.new()
	l.text = t
	# Lisible sur Steam Deck et sur un portable : jamais moins de 21 px.
	l.add_theme_font_size_override("font_size", maxi(size, 21))
	l.add_theme_color_override("font_color", color)
	match kind:
		"display": l.add_theme_font_override("font", F_DISPLAY)
		"hand": l.add_theme_font_override("font", F_HAND)
		_: l.add_theme_font_override("font", F_BODY)
	if shadow:
		l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.75))
		l.add_theme_constant_override("shadow_offset_x", 0)
		l.add_theme_constant_override("shadow_offset_y", 3)
		l.add_theme_constant_override("shadow_outline_size", 10)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l

static func wrap(l: Label, width: float) -> Label:
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = width
	l.size.x = width
	return l

## Pilule d'action. primary : bleu Klein (avancer) ; danger : rouge (refuser) ;
## sinon une pilule crème discrète.
static func pill(t: String, kind := "primary", size: int = 24) -> Button:
	var b := Button.new()
	b.text = t
	b.focus_mode = Control.FOCUS_ALL
	b.add_theme_font_override("font", F_BODY)
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(0, 66)
	var bg := KLEIN
	var edge := KLEIN_DARK
	var fg := Color.WHITE
	match kind:
		"danger":
			bg = Color("7a1e2b"); edge = Color("4a0e18")
		"quiet":
			bg = Color(0.95, 0.91, 0.82, 0.10); edge = Color(0, 0, 0, 0.35); fg = CREAM
	for st in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = bg
		if st == "hover": sb.bg_color = bg.lightened(0.12)
		if st == "pressed": sb.bg_color = bg.darkened(0.15)
		if st == "disabled": sb.bg_color = bg.darkened(0.55)
		sb.set_corner_radius_all(40)
		sb.content_margin_left = 40
		sb.content_margin_right = 40
		sb.content_margin_top = 8
		sb.content_margin_bottom = 8
		if kind == "danger":
			sb.border_color = DANGER
			sb.set_border_width_all(2)
		if kind == "quiet":
			sb.border_color = Color(MUTED, 0.6)
			sb.set_border_width_all(2)
		if st == "focus":
			sb.draw_center = false
			sb.border_color = GOLD_LIGHT
			sb.set_border_width_all(3)
			sb.set_expand_margin_all(4)
		else:
			sb.shadow_color = edge
			sb.shadow_offset = Vector2(0, 0 if st == "pressed" else 6)
			sb.shadow_size = 0
		b.add_theme_stylebox_override(st, sb)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_focus_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(fg, 0.45))
	Juice.button(b, "confirm" if kind == "primary" else ("cancel" if kind == "danger" else "advance"))
	return b

## Image d'une toile dans un cadre doré (bordure peinte, pas un panneau).
static func framed(tex: Texture2D, size: Vector2, border: float = 12.0, cover := true) -> FramedPainting:
	var f := FramedPainting.new()
	f.setup(tex, size, border, cover)
	return f

static func francs(v: float) -> String:
	var n := int(round(v))
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "\u00a0" + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out + "\u00a0F"

static func center_x(c: Control, x: float) -> void:
	c.position.x = x - c.size.x / 2.0

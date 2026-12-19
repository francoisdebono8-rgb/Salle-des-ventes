class_name FramedPainting
extends Control
## Une toile dans son cadre doré : biseau, ombre portée, et un éventuel tampon.
## Le corps (l'image) peut recevoir un shader (lampe, projecteur).

var image: TextureRect
var border := 12.0
var dim := 0.0:
	set(v):
		dim = v
		queue_redraw()
		if image: image.modulate = Color(1, 1, 1).darkened(v)
var highlight := Color(0, 0, 0, 0):
	set(v):
		highlight = v
		queue_redraw()
var _stamp: Label

func setup(tex: Texture2D, sz: Vector2, b: float = 12.0, cover := true) -> void:
	border = b
	size = sz
	custom_minimum_size = sz
	pivot_offset = sz / 2
	image = TextureRect.new()
	image.texture = tex
	image.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	image.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED if cover else TextureRect.STRETCH_SCALE
	image.position = Vector2(b, b)
	image.size = sz - Vector2(b, b) * 2
	image.mouse_filter = Control.MOUSE_FILTER_IGNORE
	image.clip_contents = true
	add_child(image)

## Taille idéale pour garder les proportions de la toile dans une boîte.
static func fit(tex: Texture2D, box: Vector2, b: float = 12.0) -> Vector2:
	if tex == null:
		return box
	var ts := tex.get_size()
	var inner := box - Vector2(b, b) * 2
	var k := minf(inner.x / ts.x, inner.y / ts.y)
	return (ts * k).floor() + Vector2(b, b) * 2

func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Ombre portée franche (affiche années 50).
	draw_rect(Rect2(r.position + Vector2(10, 16), r.size), Color(0, 0, 0, 0.5))
	draw_rect(r, UI.GOLD)
	# Biseau : clair en haut à gauche, sombre en bas à droite.
	var b := border
	draw_colored_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x - b, b), Vector2(b, b), Vector2(b, size.y - b), Vector2(0, size.y)]), UI.GOLD_LIGHT.darkened(0.05))
	draw_colored_polygon(PackedVector2Array([Vector2(size.x, 0), size, Vector2(0, size.y), Vector2(b, size.y - b), size - Vector2(b, b), Vector2(size.x - b, b)]), UI.GOLD.darkened(0.35))
	draw_rect(Rect2(Vector2(b, b) - Vector2(2, 2), size - Vector2(b, b) * 2 + Vector2(4, 4)), Color("6e5320"), false, 2.0)
	if highlight.a > 0:
		draw_rect(r.grow(6), highlight, false, 4.0)

## Tampon (FAUX en rouge, ou un autre mot) posé de travers sur la toile.
func stamp(word: String, color: Color, font_size: int = 0, animate := true) -> Label:
	if _stamp:
		_stamp.queue_free()
	var fs := font_size if font_size > 0 else int(clampf(size.x * 0.2, 22, 110))
	var l := UI.text(word, fs, color, "display", false)
	l.add_theme_color_override("font_outline_color", Color(color, 0.9))
	l.add_theme_constant_override("outline_size", 3)
	add_child(l)
	l.reset_size()
	l.pivot_offset = l.size / 2
	l.position = size / 2 - l.size / 2
	l.rotation_degrees = -14
	_stamp = l
	var box := StampBox.new()
	box.color = color
	box.width = maxf(3.0, fs * 0.08)
	l.add_child(box)
	box.position = Vector2(-fs * 0.25, fs * 0.08)
	box.size = l.size + Vector2(fs * 0.5, -fs * 0.12)
	if animate:
		l.scale = Vector2(2.4, 2.4)
		l.modulate.a = 0
		var tw := l.create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(l, "scale", Vector2.ONE, 0.45)
		tw.parallel().tween_property(l, "modulate:a", 1.0, 0.12)
	return l

func clear_stamp() -> void:
	if _stamp:
		_stamp.queue_free()
		_stamp = null

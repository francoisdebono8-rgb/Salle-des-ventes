class_name DecoPanel
extends MarginContainer
## Panneau Art déco : coins coupés, double filet d'or, petit soleil en haut.
## Remplace les rectangles plats : le contenu flotte sur le décor sans le cacher.

@export var fill := Color(0.06, 0.03, 0.035, 0.82)
@export var line := Color("d4a94e")
@export var sunburst := true
const CUT := 22.0


static func make(pad: int = 30, alpha: float = 0.82) -> DecoPanel:
	var p := DecoPanel.new()
	p.fill.a = alpha
	for m in ["left", "right", "top", "bottom"]:
		p.add_theme_constant_override("margin_" + m, pad)
	return p


func _ready() -> void:
	resized.connect(queue_redraw)


func _shape(r: Rect2, cut: float) -> PackedVector2Array:
	var a := r.position
	var b := r.end
	return PackedVector2Array([Vector2(a.x + cut, a.y), Vector2(b.x - cut, a.y), Vector2(b.x, a.y + cut),
		Vector2(b.x, b.y - cut), Vector2(b.x - cut, b.y), Vector2(a.x + cut, b.y), Vector2(a.x, b.y - cut), Vector2(a.x, a.y + cut)])


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	# Ombre portée franche (affiche), puis le fond.
	draw_colored_polygon(_shape(Rect2(r.position + Vector2(8, 10), r.size), CUT), Color(0, 0, 0, 0.35))
	draw_colored_polygon(_shape(r, CUT), fill)
	var outer := _shape(r.grow(-4), CUT - 2)
	outer.append(outer[0])
	draw_polyline(outer, line, 2.0, true)
	var inner := _shape(r.grow(-11), CUT - 6)
	inner.append(inner[0])
	draw_polyline(inner, Color(line, 0.45), 1.0, true)
	# Gradins aux coins.
	for c in [Vector2(1, 1), Vector2(-1, 1), Vector2(1, -1), Vector2(-1, -1)]:
		var o := Vector2(0.0 if c.x > 0 else size.x, 0.0 if c.y > 0 else size.y)
		for k in 3:
			var d := 30.0 + k * 9.0
			draw_line(o + Vector2(d * c.x, 4 * c.y), o + Vector2(4 * c.x, d * c.y), Color(line, 0.3 - k * 0.08), 1.5)
	if sunburst and size.x > 160:
		var top := Vector2(size.x / 2, 4)
		for i in 9:
			var a := PI * (0.1 + 0.8 * i / 8.0)
			draw_line(top, top + Vector2(cos(a), sin(a)) * 18.0, Color(line, 0.6), 1.5)
		draw_circle(top, 5, line)

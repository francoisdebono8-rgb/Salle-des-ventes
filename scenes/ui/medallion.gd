class_name Medallion
extends Control
## Portrait rond d'une relation (ou une place libre à ta table).
var rel: RelationData
var radius := 44.0
var show_name := true
func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	size = Vector2(radius * 2 + 40, radius * 2 + (40 if show_name else 4))
	if rel:
		tooltip_text = "%s, %s\n%s" % [rel.display_name, rel.role, rel.text]
func _draw() -> void:
	var c := Vector2(size.x / 2, radius + 2)
	if rel == null:
		for i in 20:
			var a := TAU * i / 20
			draw_arc(c, radius, a, a + TAU / 40, 4, Color(UI.GOLD_LIGHT, 0.4), 2.0)
		return
	draw_circle(c + Vector2(0, 5), radius, Color(0, 0, 0, 0.45))
	draw_circle(c, radius, rel.color)
	# Buste en silhouette dans le médaillon.
	draw_circle(c + Vector2(0, -radius * 0.18), radius * 0.3, Color(0, 0, 0, 0.55))
	var pts := PackedVector2Array()
	for i in 17:
		var a := PI + PI * i / 16.0
		pts.append(c + Vector2(cos(a) * radius * 0.62, sin(a) * radius * 0.45 + radius * 0.62))
	draw_colored_polygon(pts, Color(0, 0, 0, 0.55))
	draw_arc(c, radius, 0, TAU, 48, UI.GOLD, 5.0)
	draw_arc(c, radius - 4, 0, TAU, 48, UI.GOLD_LIGHT.darkened(0.2), 1.5)
	if show_name:
		var f: Font = UI.F_HAND
		var nm := rel.display_name.trim_prefix("La ").trim_prefix("Le ")
		if nm.length() > 18: nm = nm.get_slice(" ", nm.get_slice_count(" ") - 1)
		var w := f.get_string_size(nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
		draw_string(f, Vector2(size.x / 2 - w / 2, radius * 2 + 26), nm, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, UI.CREAM)

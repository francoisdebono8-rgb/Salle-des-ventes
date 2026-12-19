class_name GalleryWall
extends Control
## Le mur de la galerie, rue de Seine : tenture bordeaux, cimaise dorée, parquet,
## et un projecteur au-dessus de chaque cadre.
var slots := 5
var slot_pos := Vector2(420, 140)
var slot_step := 296.0
var slot_size := Vector2(250, 290)

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = Vector2(1920, 1080)

func _draw() -> void:
	# Tenture.
	for y in range(0, 660, 6):
		var k := float(y) / 660.0
		draw_rect(Rect2(0, y, 1920, 6), UI.WALL.lerp(UI.VELVET, 0.25 + k * 0.5))
	for x in range(0, 1920, 48):
		draw_line(Vector2(x, 70), Vector2(x, 640), Color(0, 0, 0, 0.07), 18.0)
	# Cimaise et plinthe dorées.
	draw_rect(Rect2(0, 64, 1920, 10), UI.GOLD.darkened(0.2))
	draw_rect(Rect2(0, 74, 1920, 3), Color(0, 0, 0, 0.4))
	draw_rect(Rect2(0, 636, 1920, 14), UI.GOLD.darkened(0.35))
	# Parquet.
	draw_rect(Rect2(0, 650, 1920, 430), Color("1a0a08"))
	for i in 18:
		var x := -400 + i * 150
		draw_line(Vector2(960 + (x - 960) * 0.35, 650), Vector2(x, 1080), Color(0, 0, 0, 0.35), 3.0)
	# Projecteurs.
	for i in slots:
		var c := slot_pos + Vector2(i * slot_step + slot_size.x / 2, -40)
		var cone := PackedVector2Array([c, c + Vector2(slot_size.x * 0.75, slot_size.y + 80), c + Vector2(-slot_size.x * 0.75, slot_size.y + 80)])
		draw_colored_polygon(cone, Color(1, 0.9, 0.7, 0.05))
		draw_circle(c, 7, UI.GOLD_LIGHT.darkened(0.3))

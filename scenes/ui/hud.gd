class_name Hud
extends Control
## Le bandeau du haut, en un coup d'œil (niveau 1 seulement) :
##  - à gauche, l'agenda de la semaine : 7 médaillons, du lundi au dimanche, et le lieu ;
##  - au centre, l'argent contre la traite de dimanche (une jauge, un repère) ;
##  - à droite, les outils dessinés (loupe, lampe UV, radio) et les cadres de la galerie.
## Tout est dessiné en code : aucune boîte, aucun rectangle plat.

signal pause_pressed

const DAYS := [
	[RunState.Day.CATALOGUE, "LUN", "Catalogue"],
	[RunState.Day.INSPECTION, "MAR", "Atelier"],
	[RunState.Day.AUCTION, "MER", "Drouot"],
	[RunState.Day.APPRAISAL, "JEU", "Expert"],
	[RunState.Day.GALLERY, "VEN", "Vernissage"],
	[RunState.Day.SATURDAY, "SAM", "Puces"],
	[RunState.Day.SUNDAY, "DIM", "Vautrin"],
]
const HEIGHT := 120.0

var _money_shown := 0.0
var _money_target := 0.0
var _pulse := 0.0
var _t := 0.0
var _pause: Button


func _ready() -> void:
	custom_minimum_size.y = HEIGHT
	mouse_filter = Control.MOUSE_FILTER_PASS
	_pause = Button.new()
	_pause.text = "II"
	_pause.tooltip_text = "Pause (Échap)"
	_pause.flat = true
	_pause.add_theme_font_override("font", Palette.DISPLAY_FONT)
	_pause.add_theme_font_size_override("font_size", 30)
	_pause.add_theme_color_override("font_color", Palette.GOLD)
	_pause.add_theme_color_override("font_hover_color", Palette.CREAM)
	_pause.custom_minimum_size = Vector2(64, 64)
	_pause.pressed.connect(func(): pause_pressed.emit())
	add_child(_pause)
	resized.connect(func(): _pause.position = Vector2(size.x - 84, 24))


func refresh() -> void:
	var s := Game.state
	if s == null:
		return
	if int(_money_target) != s.money:
		_pulse = 1.0
	_money_target = s.money
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_pulse = maxf(0.0, _pulse - delta * 1.5)
	if absf(_money_shown - _money_target) > 0.5:
		_money_shown = lerpf(_money_shown, _money_target, minf(1.0, delta * 6.0))
	queue_redraw()


func _draw() -> void:
	var s := Game.state
	if s == null:
		return
	var w := size.x
	var font := Palette.DISPLAY_FONT
	var body := get_theme_default_font()
	# Bandeau : dégradé sombre qui se fond dans le décor, filet d'or, gradins au centre.
	draw_polygon(PackedVector2Array([Vector2(0, 0), Vector2(w, 0), Vector2(w, HEIGHT), Vector2(0, HEIGHT)]),
		PackedColorArray([Color(0.05, 0.02, 0.03, 0.95), Color(0.05, 0.02, 0.03, 0.95), Color(0.05, 0.02, 0.03, 0.55), Color(0.05, 0.02, 0.03, 0.55)]))
	draw_line(Vector2(0, HEIGHT), Vector2(w, HEIGHT), Palette.GOLD, 2.0)
	draw_line(Vector2(0, HEIGHT + 5), Vector2(w, HEIGHT + 5), Color(Palette.GOLD, 0.35), 1.0)

	# --- Agenda ---------------------------------------------------------------
	draw_string(font, Vector2(36, 44), "SEMAINE %d" % s.week, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, Palette.GOLD)
	var today := _day_index(s.day)
	for i in DAYS.size():
		var c := Vector2(60 + i * 74, 84)
		var is_today := i == today
		var past := i < today
		var col := Palette.GOLD if is_today else (Palette.MUTED.darkened(0.3) if past else Palette.MUTED)
		var r := 26.0 if is_today else 20.0
		if is_today:
			r += sin(_t * 3.0) * 1.5
			for g in [44.0, 36.0]:
				draw_circle(c, g, Color(Palette.GOLD, 0.06))
		var diamond := PackedVector2Array([c + Vector2(0, -r), c + Vector2(r, 0), c + Vector2(0, r), c + Vector2(-r, 0)])
		draw_colored_polygon(diamond, Color(Palette.BURGUNDY, 0.9) if is_today else Color(0, 0, 0, 0.5))
		diamond.append(diamond[0])
		draw_polyline(diamond, col, 2.5 if is_today else 1.5, true)
		draw_string(body, c + Vector2(-22, 6), DAYS[i][1], HORIZONTAL_ALIGNMENT_CENTER, 44, 15 if not is_today else 17, Palette.CREAM if is_today else col)
		if past:
			draw_line(c + Vector2(-12, 12), c + Vector2(12, -12), Color(Palette.GOLD, 0.35), 2.0)
	if today >= 0:
		draw_string(font, Vector2(36 + DAYS.size() * 74 + 12, 44), RunState.DAY_NAMES[s.day], HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Palette.CREAM)
		draw_string(body, Vector2(36 + DAYS.size() * 74 + 12, 78), DAYS[today][2] + _demand_text(s), HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.MUTED)

	# --- Argent contre traite ---------------------------------------------------
	var due := Economy.due(s, Game.bal)
	var ok := s.money >= due
	var gx := w * 0.5 - 40
	var gw := 420.0
	var money_col := Palette.CREAM.lerp(Palette.GOLD, _pulse) if ok else Palette.FAKE.lightened(0.15)
	draw_string(font, Vector2(gx, 52), Fx.francs(_money_shown), HORIZONTAL_ALIGNMENT_LEFT, -1, 40 + int(_pulse * 6), money_col)
	var gy := 74.0
	var full := maxf(float(due) * 2.0, float(s.money) * 1.1)
	draw_rect(Rect2(gx, gy, gw, 12), Color(0, 0, 0, 0.6))
	var fill := clampf(_money_shown / full, 0.0, 1.0) * gw
	draw_rect(Rect2(gx, gy, fill, 12), Palette.GOLD if ok else Palette.FAKE)
	var mark := gx + clampf(float(due) / full, 0.0, 1.0) * gw
	draw_line(Vector2(mark, gy - 8), Vector2(mark, gy + 20), Palette.CREAM, 3.0)
	draw_colored_polygon(PackedVector2Array([Vector2(mark - 7, gy - 14), Vector2(mark + 7, gy - 14), Vector2(mark, gy - 6)]), Palette.CREAM)
	var label := "Traite de dimanche : %s" % Fx.francs(due)
	if not ok:
		label = "▲ Il manque %s pour Vautrin" % Fx.francs(due - s.money)
	draw_string(body, Vector2(gx, gy + 40), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 19, Palette.CREAM if ok else Palette.FAKE.lightened(0.3))

	# --- Outils et cadres ------------------------------------------------------
	var tx := w - 560.0
	for t in Defects.TOOLS:
		var owned := s.tools.has(t)
		_draw_tool(t, Vector2(tx, 60), Palette.GOLD if owned else Color(Palette.MUTED, 0.35), owned)
		draw_string(body, Vector2(tx - 40, 108), {&"loupe": "Loupe", &"uv": "UV", &"radio": "Radio"}[t], HORIZONTAL_ALIGNMENT_CENTER, 80, 15, Palette.CREAM if owned else Color(Palette.MUTED, 0.5))
		tx += 92.0
	tx += 10.0
	var hung := 0
	for uid in s.gallery:
		if uid >= 0: hung += 1
	for i in s.frames:
		var fr := Rect2(tx + (i % 4) * 26, 34 + (i / 4) * 34, 20, 26)
		draw_rect(fr, Palette.GOLD, false, 2.0)
		if i < hung:
			draw_rect(fr.grow(-4), Palette.CREAM.darkened(0.2))
	draw_string(body, Vector2(tx, 108), "%d cadres · %d en réserve" % [s.frames, s.collection.size()], HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Palette.MUTED)


func _demand_text(s: RunState) -> String:
	if s.demand_tag == &"":
		return ""
	return "  ·  on demande : " + String(s.demand_tag).replace("_", " ")


func _day_index(d: int) -> int:
	for i in DAYS.size():
		if DAYS[i][0] == d:
			return i
	return -1


func _draw_tool(t: StringName, c: Vector2, col: Color, owned: bool) -> void:
	var wdt := 3.0
	match t:
		&"loupe":
			draw_arc(c + Vector2(-4, -4), 15, 0, TAU, 28, col, wdt, true)
			draw_line(c + Vector2(7, 7), c + Vector2(20, 20), col, 6.0)
			if owned:
				draw_circle(c + Vector2(-4, -4), 11, Color(0.7, 0.85, 1.0, 0.25))
		&"uv":
			draw_rect(Rect2(c + Vector2(-6, 2), Vector2(12, 22)), col)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -16), c + Vector2(14, -16), c + Vector2(6, 2), c + Vector2(-6, 2)]), col)
			if owned:
				var a := 0.25 + 0.15 * sin(_t * 4.0)
				draw_colored_polygon(PackedVector2Array([c + Vector2(-14, -16), c + Vector2(14, -16), c + Vector2(26, -40), c + Vector2(-26, -40)]), Color(0.7, 0.4, 1.0, a))
		&"radio":
			draw_rect(Rect2(c + Vector2(-16, -16), Vector2(32, 32)), col, false, wdt)
			draw_line(c + Vector2(-8, -8), c + Vector2(8, 8), col, 2.0)
			draw_line(c + Vector2(8, -8), c + Vector2(-8, 8), col, 2.0)
			if owned:
				for k in 3:
					draw_arc(c, 22.0 + k * 6 + fmod(_t * 12.0, 6.0), -0.6, 0.6, 8, Color(0.6, 1.0, 0.8, 0.4 - k * 0.12), 2.0)
			else:
				draw_string(get_theme_default_font(), c + Vector2(-6, 8), "?", HORIZONTAL_ALIGNMENT_LEFT, -1, 20, col)

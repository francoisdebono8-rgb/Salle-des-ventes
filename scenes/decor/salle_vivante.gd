extends Node2D
## La salle des ventes comme décor vivant, entièrement en code : aucune image générée.
## Formes vectorielles Art déco, animées en continu. Les vraies toiles (domaine public)
## sont accrochées au mur. Le jeu la pilote par rival_bid(), player_bid(), going(), hammer().
## En démonstration (auto_bids), la salle vit seule. Espace = palette, Entrée = marteau.

## La salle s'anime seule (écran titre, prototype). Le jeu la met à false et la pilote.
@export var auto_bids := true
## Force de la parallaxe à la souris (1 = prototype, plus faible derrière l'interface).
@export var parallax_strength := 1.0
## Décale l'estrade vers la droite pour la dégager de l'interface.
@export var stage_dx := 0.0
## Grain de film propre au décor (inutile dans le jeu, qui a déjà le sien).
@export var with_film := true

const W := 1920.0
const H := 1080.0
const WALL := Color("6e1a1f")
const WALL_DARK := Color("3a0d11")
const GOLD := Color("d4a94e")
const CREAM := Color("efe3c8")
const INK := Color("0e0809")
const NIGHT := Color("16233a")

var t := 0.0
var layers: Array = []          # [Node2D, facteur de parallaxe]
var crowd: Array[Bidder] = []
var auctioneer: Auctioneer
var chandeliers: Array[Chandelier] = []
var rain: Rain
var cone: LightCone
var flash_rect: ColorRect
var player_paddle: PlayerPaddle
var wall: Wall
var groups: Array = []          # [Node2D, lieu]
var back_crowd: Array[Bidder] = []
var front_crowd: Array[Bidder] = []
## Lieu affiché : drouot, atelier, galerie, puces, vautrin.
@export var place: StringName = &"drouot"
var _going := 0
var _next_bid := 2.0
var _next_strike := 7.0
var _next_lightning := 5.0


func _ready() -> void:
	randomize()
	var back := _layer(0.01)
	wall = Wall.new()
	back.add_child(wall)
	rain = Rain.new()
	back.add_child(rain)
	var mid := _layer(0.025)
	var stage := _layer(0.04)
	var back_row := _layer(0.07)
	var front_row := _layer(0.11)

	# --- Drouot : la salle des ventes --------------------------------------
	var d_back := _group(back, &"drouot")
	_hang_paintings(d_back, [["monet_impression", Rect2(560, 300, 220, 170)],
		["vangogh_nuit", Rect2(850, 250, 260, 210)], ["seurat_jatte", Rect2(1180, 300, 220, 170)]])
	var d_mid := _group(mid, &"drouot")
	for x in [560.0, 1180.0]:
		var c := Chandelier.new()
		c.position = Vector2(x, 0)
		c.phase = x * 0.01
		d_mid.add_child(c)
		chandeliers.append(c)
	var d_stage := _group(stage, &"drouot")
	cone = LightCone.new()
	cone.dx = stage_dx
	d_stage.add_child(cone)
	var dust := _dust()
	dust.position.x += stage_dx
	d_stage.add_child(dust)
	auctioneer = Auctioneer.new()
	auctioneer.position = Vector2(1500 + stage_dx, 470)
	d_stage.add_child(auctioneer)
	var rostrum := Rostrum.new()
	rostrum.dx = stage_dx
	d_stage.add_child(rostrum)

	# --- L'atelier d'expertise ----------------------------------------------
	var a_mid := _group(mid, &"atelier")
	var lamp := HangingLamp.new()
	lamp.position = Vector2(1360, 0)
	a_mid.add_child(lamp)
	var a_stage := _group(stage, &"atelier")
	var easel := Easel.new()
	easel.position = Vector2(1360, 520)
	a_stage.add_child(easel)
	var a_dust := _dust()
	a_dust.position = Vector2(1360, 420)
	a_stage.add_child(a_dust)

	# --- Ta galerie, rue de Seine ------------------------------------------
	var g_back := _group(back, &"galerie")
	_hang_paintings(g_back, [["monet_ombrelle", Rect2(620, 280, 180, 230)],
		["vangogh_tournesols", Rect2(900, 290, 170, 210)], ["cezanne_joueurs", Rect2(1160, 300, 240, 190)],
		["gauguin_femmes", Rect2(1500, 300, 240, 180)]])
	var g_mid := _group(mid, &"galerie")
	for x in [710.0, 985.0, 1280.0, 1620.0]:
		var sp := Spot.new()
		sp.position = Vector2(x, 120)
		g_mid.add_child(sp)

	# --- Les Puces de Saint-Ouen --------------------------------------------
	var p_back := _group(back, &"puces")
	p_back.add_child(Stalls.new())
	var p_mid := _group(mid, &"puces")
	p_mid.add_child(StringLights.new())

	# --- Le bureau de Vautrin -----------------------------------------------
	var v_back := _group(back, &"vautrin")
	v_back.add_child(Neon.new())
	var v_stage := _group(stage, &"vautrin")
	var vautrin := VautrinFigure.new()
	vautrin.position = Vector2(1180, 560)
	v_stage.add_child(vautrin)
	v_stage.add_child(_smoke(Vector2(1222, 470)))

	# --- La foule (salle des ventes, galerie, Puces) ------------------------
	for i in 9:
		var b := Bidder.new()
		b.position = Vector2(110 + i * 205 + randf_range(-30, 30), 830 + randf_range(-12, 12))
		b.scale = Vector2.ONE * 1.1
		b.shade = Color("1f1012")
		b.home_x = b.position.x
		back_row.add_child(b)
		crowd.append(b)
		back_crowd.append(b)
	for i in 7:
		var b := Bidder.new()
		b.position = Vector2(40 + i * 300 + randf_range(-40, 40), 1050)
		b.scale = Vector2.ONE * 1.6
		b.shade = INK
		b.home_x = b.position.x
		front_row.add_child(b)
		crowd.append(b)
		front_crowd.append(b)

	player_paddle = PlayerPaddle.new()
	player_paddle.position = Vector2(1040, 1320)
	front_row.add_child(player_paddle)

	flash_rect = ColorRect.new()
	flash_rect.color = Color(0.8, 0.85, 1.0, 0.0)
	flash_rect.position = Vector2(-200, -200)
	flash_rect.size = Vector2(W + 400, H + 400)
	flash_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(flash_rect)
	set_place(place)
	if not with_film:
		return
	var hud := CanvasLayer.new()
	add_child(hud)
	var film := ColorRect.new()
	film.size = Vector2(W, H)
	film.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/film.gdshader")
	film.material = mat
	hud.add_child(film)


## Change de lieu : les murs, les fenêtres, la foule et les objets suivent.
## Lieux : drouot, atelier, galerie, puces, vautrin.
func set_place(p: StringName) -> void:
	place = p
	if wall == null:
		return
	wall.place = p
	wall.queue_redraw()
	rain.windows = Wall.windows_for(p)
	for g in groups:
		g[0].visible = g[1] == p
	var crowd_on := p in [&"drouot", &"galerie", &"puces"]
	for b in back_crowd:
		b.visible = crowd_on
		b.walk = 0.0 if p == &"drouot" else randf_range(-28.0, 28.0)
	for b in front_crowd:
		b.visible = p == &"drouot"
		b.walk = 0.0
	player_paddle.visible = p == &"drouot"


func _group(layer: Node2D, p: StringName) -> Node2D:
	var g := Node2D.new()
	layer.add_child(g)
	groups.append([g, p])
	return g


func _smoke(at: Vector2) -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = at
	p.amount = 40
	p.lifetime = 5.0
	p.preprocess = 5.0
	p.gravity = Vector2(6, -18)
	p.initial_velocity_min = 4.0
	p.initial_velocity_max = 12.0
	p.direction = Vector2(0.3, -1)
	p.spread = 25.0
	p.scale_amount_min = 3.0
	p.scale_amount_max = 9.0
	p.color = Color(0.85, 0.82, 0.78, 0.18)
	return p


func _layer(factor: float) -> Node2D:
	var n := Node2D.new()
	add_child(n)
	layers.append([n, factor])
	return n


func _hang_paintings(parent: Node2D, list: Array) -> void:
	for it in list:
		var f := Frame.new()
		f.rect = it[1]
		var path := "res://assets/paintings/%s.jpg" % it[0]
		if ResourceLoader.exists(path):
			f.tex = load(path)
		parent.add_child(f)


func _dust() -> CPUParticles2D:
	var p := CPUParticles2D.new()
	p.position = Vector2(1450, 420)
	p.amount = 70
	p.lifetime = 9.0
	p.preprocess = 9.0
	p.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	p.emission_rect_extents = Vector2(260, 380)
	p.gravity = Vector2(0, -4)
	p.initial_velocity_min = 2.0
	p.initial_velocity_max = 8.0
	p.direction = Vector2(1, -0.3)
	p.spread = 180.0
	p.scale_amount_min = 1.0
	p.scale_amount_max = 2.5
	p.color = Color(1, 0.9, 0.7, 0.35)
	return p


func _process(delta: float) -> void:
	t += delta
	# Parallaxe à la souris : chaque couche suit un peu le regard.
	var m := (get_viewport().get_mouse_position() - Vector2(W, H) / 2.0)
	for l in layers:
		var target: Vector2 = -m * l[1] * parallax_strength
		l[0].position = l[0].position.lerp(target, 1.0 - exp(-4.0 * delta))
	# Les éclairs passent toujours ; le reste seulement en démonstration.
	_next_lightning -= delta
	if _next_lightning <= 0.0:
		_next_lightning = randf_range(9.0, 16.0)
		if not rain.windows.is_empty():
			_lightning()
	if not auto_bids or place != &"drouot":
		return
	_next_bid -= delta
	if _next_bid <= 0.0:
		_next_bid = randf_range(1.5, 4.0)
		raise_paddle()
	_next_strike -= delta
	if _next_strike <= 0.0:
		_next_strike = randf_range(8.0, 12.0)
		strike()


func _unhandled_input(e: InputEvent) -> void:
	if not auto_bids:
		return
	if e.is_action_pressed("ui_select"):
		raise_paddle()
	elif e.is_action_pressed("ui_accept"):
		strike()


# --- Ce que le jeu pilote ----------------------------------------------------

## Un rival enchérit : une silhouette de la salle lève sa palette.
func rival_bid() -> void:
	_calm()
	raise_paddle()


## Le joueur enchérit : sa palette monte au premier plan, le commissaire le désigne.
func player_bid() -> void:
	_calm()
	player_paddle.raise()
	for o in crowd:
		o.look_at_x(player_paddle.global_position.x)
	auctioneer.point_at(player_paddle.global_position)


## « Une fois… » (1) puis « Deux fois… » (2) : le marteau se lève, le faisceau se resserre.
func going(stage: int) -> void:
	if stage == _going:
		return
	_going = stage
	auctioneer.raise_hammer(stage)
	cone.focus(1.0 + 0.3 * stage)


## Adjugé : le marteau tombe.
func hammer() -> void:
	_going = 0
	strike()


## Nouveau lot : la salle se détend.
func new_lot() -> void:
	_calm()


func _calm() -> void:
	if _going != 0:
		_going = 0
		auctioneer.raise_hammer(0)
		cone.focus(1.0)


## Un rival lève la palette : toutes les têtes se tournent vers lui.
func raise_paddle() -> void:
	if place != &"drouot":
		return
	var b: Bidder = crowd.pick_random()
	b.raise()
	for o in crowd:
		if o != b:
			o.look_at_x(b.global_position.x)
	auctioneer.point_at(b.global_position)


## Coup de marteau : la salle se fige un instant, la poussière saute.
func strike() -> void:
	auctioneer.strike()
	await get_tree().create_timer(0.32).timeout
	cone.pulse()
	for c in chandeliers:
		c.jolt()
	for b in crowd:
		b.flinch()
	var tw := create_tween()
	position = Vector2(0, 6)
	tw.tween_property(self, "position", Vector2.ZERO, 0.25).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)


func _lightning() -> void:
	var tw := create_tween()
	tw.tween_property(flash_rect, "color:a", 0.18, 0.05)
	tw.tween_property(flash_rect, "color:a", 0.0, 0.1)
	tw.tween_property(flash_rect, "color:a", 0.12, 0.05)
	tw.tween_property(flash_rect, "color:a", 0.0, 0.4)
	rain.flash()


# --- Pièces du décor ---------------------------------------------------------

class Wall extends Node2D:
	var place: StringName = &"drouot"

	## Fenêtres où tombe la pluie, selon le lieu.
	static func windows_for(p: StringName) -> Array:
		match p:
			&"drouot": return [Rect2(90, 110, 170, 550), Rect2(330, 110, 170, 550)]
			&"atelier": return [Rect2(60, 150, 560, 400)]
			&"galerie": return [Rect2(60, 200, 380, 500)]
			&"vautrin": return [Rect2(1380, 150, 380, 560)]
		return []

	func _draw() -> void:
		match place:
			&"atelier": _atelier()
			&"galerie": _galerie()
			&"puces": _puces()
			&"vautrin": _vautrin()
			_: _drouot()

	func _shade_wall(top: float, bottom: float) -> void:
		draw_polygon(PackedVector2Array([Vector2(-100, bottom - 280), Vector2(W + 100, bottom - 280), Vector2(W + 100, bottom), Vector2(-100, bottom)]),
			PackedColorArray([Color(0, 0, 0, 0), Color(0, 0, 0, 0), Color(0, 0, 0, 0.45), Color(0, 0, 0, 0.45)]))
		draw_polygon(PackedVector2Array([Vector2(-100, top), Vector2(W + 100, top), Vector2(W + 100, top + 180), Vector2(-100, top + 180)]),
			PackedColorArray([Color(0, 0, 0, 0.35), Color(0, 0, 0, 0.35), Color(0, 0, 0, 0), Color(0, 0, 0, 0)]))

	func _floor(c: Color, line: Color) -> void:
		draw_rect(Rect2(-100, 768, W + 200, 420), c)
		for i in 14:
			var y := 768.0 + pow(i / 13.0, 1.8) * 320.0
			draw_line(Vector2(-100, y), Vector2(W + 100, y), line, 2.0)

	func _drouot() -> void:
		draw_rect(Rect2(-100, -100, W + 200, H + 200), WALL_DARK)
		draw_rect(Rect2(-100, 120, W + 200, 640), WALL)
		for x in range(-60, int(W) + 120, 240):
			draw_rect(Rect2(x, 120, 26, 640), WALL.darkened(0.25))
			draw_line(Vector2(x, 120), Vector2(x, 760), GOLD.darkened(0.3), 2.0)
			draw_line(Vector2(x + 26, 120), Vector2(x + 26, 760), GOLD.darkened(0.3), 2.0)
		_shade_wall(120, 760)
		for c in [Vector2(560, 300), Vector2(1180, 300)]:
			for r in [380.0, 260.0, 150.0]:
				draw_circle(c, r, Color(1.0, 0.75, 0.45, 0.035))
		draw_rect(Rect2(-100, 112, W + 200, 10), GOLD.darkened(0.2))
		draw_rect(Rect2(-100, 760, W + 200, 8), GOLD.darkened(0.35))
		for i in 5:
			draw_rect(Rect2(-100, 40 + i * 16, W + 200, 8), WALL_DARK.lightened(0.04 * i))
		_floor(Color("24120f"), Color("2f1813"))
		for x in [90.0, 330.0]:
			var r := Rect2(x, 190, 170, 470)
			draw_rect(r.grow(10), GOLD.darkened(0.45))
			draw_rect(r, NIGHT)
			draw_circle(Vector2(x + 85, 190), 85, NIGHT)
			draw_arc(Vector2(x + 85, 190), 95, PI, TAU, 32, GOLD.darkened(0.45), 10.0)


	func _atelier() -> void:
		var wallc := Color("2c2b25")
		draw_rect(Rect2(-100, -100, W + 200, H + 200), wallc.darkened(0.3))
		draw_rect(Rect2(-100, 80, W + 200, 690), wallc)
		# Lambris bas et étagères chargées de flacons.
		draw_rect(Rect2(-100, 600, W + 200, 170), wallc.darkened(0.25))
		draw_line(Vector2(-100, 600), Vector2(W + 100, 600), GOLD.darkened(0.55), 3.0)
		for sh in [Rect2(760, 240, 360, 10), Rect2(760, 380, 360, 10)]:
			draw_rect(sh, Color("4a3a28"))
			for k in 7:
				var x: float = sh.position.x + 20 + k * 48
				var hgt := 30.0 + float((k * 37) % 40)
				draw_rect(Rect2(x, sh.position.y - hgt, 22, hgt), Color(0.45, 0.55, 0.5, 0.55).lerp(GOLD, float(k % 3) * 0.2))
		_shade_wall(80, 770)
		_floor(Color("2a2118"), Color("33281d"))
		# Grande verrière d'atelier, au nord.
		var r := Rect2(60, 150, 560, 400)
		draw_rect(r.grow(10), Color("1a1a17"))
		draw_rect(r, NIGHT)

	func _galerie() -> void:
		var wallc := Color("d8ccb0")
		draw_rect(Rect2(-100, -100, W + 200, H + 200), wallc.darkened(0.5))
		draw_rect(Rect2(-100, 100, W + 200, 670), wallc)
		draw_rect(Rect2(-100, 160, W + 200, 4), GOLD.darkened(0.2))   # cimaise
		for x in range(520, int(W) + 120, 330):
			draw_rect(Rect2(x, 100, 10, 670), wallc.darkened(0.06))
		_shade_wall(100, 770)
		_floor(Color("5a3c24"), Color("6b4a2e"))
		# Vitrine sur la rue de Seine, la nuit.
		var r := Rect2(60, 200, 380, 500)
		draw_rect(r.grow(12), Color("2b1d14"))
		draw_rect(r, NIGHT)
		var font := ThemeDB.fallback_font
		draw_string(font, Vector2(90, 250), "GALERIE", HORIZONTAL_ALIGNMENT_LEFT, -1, 40, GOLD)

	func _puces() -> void:
		draw_polygon(PackedVector2Array([Vector2(-100, -100), Vector2(W + 100, -100), Vector2(W + 100, 780), Vector2(-100, 780)]),
			PackedColorArray([Color("0b1220"), Color("0b1220"), Color("26324e"), Color("26324e")]))
		# Toits de Saint-Ouen au loin.
		var pts := PackedVector2Array([Vector2(-100, 780)])
		var x := -100.0
		var k := 0
		while x < W + 100:
			var hgt := 520.0 + float((k * 53) % 120)
			pts.append(Vector2(x, hgt))
			pts.append(Vector2(x + 90, hgt))
			x += 90.0
			k += 1
		pts.append(Vector2(W + 100, 780))
		draw_colored_polygon(pts, Color("141a2a"))
		for i in 40:
			var p := Vector2(fmod(i * 137.0, W), 520.0 + fmod(i * 61.0, 200.0))
			draw_rect(Rect2(p, Vector2(8, 10)), Color(1.0, 0.8, 0.45, 0.5))
		draw_rect(Rect2(-100, 768, W + 200, 420), Color("1b1714"))
		for i in 30:
			for j in 6:
				draw_rect(Rect2(-100 + i * 72 + (j % 2) * 36, 790 + j * 48, 64, 40), Color("231e1a"))

	func _vautrin() -> void:
		var wallc := Color("1d1517")
		draw_rect(Rect2(-100, -100, W + 200, H + 200), wallc.darkened(0.4))
		draw_rect(Rect2(-100, 80, W + 200, 690), wallc)
		for x in range(-100, int(W) + 100, 36):
			draw_line(Vector2(x, 80), Vector2(x, 770), wallc.lightened(0.05), 6.0)
		_shade_wall(80, 770)
		_floor(Color("140e0e"), Color("1b1414"))
		# La porte entrouverte, la lumière du couloir.
		draw_rect(Rect2(1080, 250, 240, 520), Color("0a0708"))
		draw_colored_polygon(PackedVector2Array([Vector2(1080, 770), Vector2(1320, 770), Vector2(1500, 1100), Vector2(900, 1100)]), Color(1.0, 0.85, 0.55, 0.06))
		draw_rect(Rect2(1080, 250, 240, 520), Color(1.0, 0.85, 0.55, 0.12))
		# Grande fenêtre sur Pigalle.
		var r := Rect2(1380, 150, 380, 560)
		draw_rect(r.grow(10), Color("0d0a0b"))
		draw_rect(r, Color("1a1020"))
		# Bureau et lampe verte.
		draw_rect(Rect2(160, 640, 620, 40), Color("3a2418"))
		draw_rect(Rect2(190, 680, 560, 260), Color("2a190f"))
		draw_line(Vector2(300, 640), Vector2(300, 590), GOLD.darkened(0.3), 5.0)
		draw_colored_polygon(PackedVector2Array([Vector2(250, 590), Vector2(350, 590), Vector2(330, 560), Vector2(270, 560)]), Color("1f5a3a"))
		for rr in [160.0, 100.0, 60.0]:
			draw_circle(Vector2(300, 620), rr, Color(0.5, 1.0, 0.6, 0.03))


class Rain extends Node2D:
	var drops: Array = []
	var bright := 0.0
	var windows: Array = []
	func _ready() -> void:
		for i in 140:
			drops.append([randf_range(0, 1), randf_range(0, 1), randf_range(0.6, 1.4)])
	func flash() -> void:
		bright = 1.0
	func _process(delta: float) -> void:
		for d in drops:
			d[1] = fmod(d[1] + delta * 0.9 * d[2], 1.0)
		bright = maxf(0.0, bright - delta * 1.5)
		queue_redraw()
	func _draw() -> void:
		for r in windows:
			if bright > 0.0:
				draw_rect(r, Color(0.7, 0.8, 1.0, 0.35 * bright))
			for d in drops:
				var p := Vector2(r.position.x + d[0] * r.size.x, r.position.y + d[1] * r.size.y)
				draw_line(p, p + Vector2(-3, 16) * d[2], Color(0.6, 0.7, 0.9, 0.45), 1.5)
			# Croisillons par-dessus la pluie.
			var frame_c := GOLD.darkened(0.5)
			if r.size.x > 400:
				for k in range(1, 6):
					draw_line(Vector2(r.position.x + k * r.size.x / 6, r.position.y), Vector2(r.position.x + k * r.size.x / 6, r.end.y), Color("1a1a17"), 5.0)
				for k in range(1, 4):
					draw_line(Vector2(r.position.x, r.position.y + k * r.size.y / 4), Vector2(r.end.x, r.position.y + k * r.size.y / 4), Color("1a1a17"), 5.0)
			else:
				draw_line(Vector2(r.position.x + r.size.x / 2, r.position.y), Vector2(r.position.x + r.size.x / 2, r.end.y), frame_c, 4.0)
				for k in range(1, 5):
					draw_line(Vector2(r.position.x, r.position.y + k * r.size.y / 5), Vector2(r.end.x, r.position.y + k * r.size.y / 5), frame_c, 3.0)


class Frame extends Node2D:
	var rect: Rect2
	var tex: Texture2D
	func _draw() -> void:
		draw_rect(Rect2(rect.position + Vector2(10, 14), rect.size + Vector2(24, 24)), Color(0, 0, 0, 0.35))
		draw_rect(rect.grow(14), GOLD.darkened(0.15))
		draw_rect(rect.grow(6), GOLD.darkened(0.45))
		if tex:
			draw_texture_rect(tex, rect, false, Color(0.85, 0.8, 0.75))
		else:
			draw_rect(rect, CREAM.darkened(0.3))
		draw_line(rect.position + Vector2(rect.size.x / 2, -60), rect.position + Vector2(rect.size.x / 2, -14), GOLD.darkened(0.5), 2.0)


class Chandelier extends Node2D:
	var phase := 0.0
	var swing := 0.03
	var _t := 0.0
	func jolt() -> void:
		swing = 0.09
	func _process(delta: float) -> void:
		_t += delta
		swing = lerpf(swing, 0.03, delta * 0.6)
		rotation = sin(_t * 1.1 + phase) * swing
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2.ZERO, Vector2(0, 150), GOLD.darkened(0.4), 3.0)
		var flicker := 0.85 + 0.15 * sin(_t * 13.0 + phase) * sin(_t * 7.3)
		for r in [90.0, 60.0, 36.0]:
			draw_circle(Vector2(0, 190), r, Color(1.0, 0.8, 0.45, 0.05 * flicker))
		var pts := PackedVector2Array([Vector2(-70, 175), Vector2(70, 175), Vector2(40, 205), Vector2(-40, 205)])
		draw_colored_polygon(pts, GOLD.darkened(0.2))
		for i in 5:
			var x := -56 + i * 28
			draw_line(Vector2(x, 175), Vector2(x, 160), GOLD, 3.0)
			draw_circle(Vector2(x, 154), 6, Color(1.0, 0.9, 0.6, flicker))
		for i in 4:
			draw_line(Vector2(-36 + i * 24, 205), Vector2(-36 + i * 24, 228 + (i % 2) * 10), CREAM.darkened(0.2), 2.0)


class LightCone extends Node2D:
	var dx := 0.0
	var strength := 1.0
	var rest := 1.0
	var _t := 0.0
	func pulse() -> void:
		strength = 1.8
	func focus(level: float) -> void:
		rest = level
	func _process(delta: float) -> void:
		_t += delta
		strength = lerpf(strength, rest, delta * 2.0)
		queue_redraw()
	func _draw() -> void:
		draw_set_transform(Vector2(dx, 0))
		var a := (0.07 + 0.015 * sin(_t * 0.7)) * strength
		var pts := PackedVector2Array([Vector2(1420, -20), Vector2(1560, -20), Vector2(1800, 800), Vector2(1180, 800)])
		draw_colored_polygon(pts, Color(1.0, 0.88, 0.6, a))
		var inner := PackedVector2Array([Vector2(1460, -20), Vector2(1520, -20), Vector2(1660, 800), Vector2(1320, 800)])
		draw_colored_polygon(inner, Color(1.0, 0.9, 0.65, a * 0.8))


class Rostrum extends Node2D:
	var dx := 0.0
	func _draw() -> void:
		draw_set_transform(Vector2(dx, 0))
		var top := PackedVector2Array([Vector2(1260, 560), Vector2(1760, 560), Vector2(1790, 590), Vector2(1230, 590)])
		draw_colored_polygon(top, Color("4a2418"))
		draw_rect(Rect2(1240, 590, 540, 220), Color("3a1a12"))
		for i in 3:
			draw_rect(Rect2(1270 + i * 170, 615, 140, 170), Color("2e140e"))
			draw_rect(Rect2(1270 + i * 170, 615, 140, 170), GOLD.darkened(0.45), false, 2.0)
		draw_rect(Rect2(1230, 586, 560, 6), GOLD.darkened(0.2))
		# Lampe de bureau et micro.
		draw_line(Vector2(1330, 560), Vector2(1330, 520), GOLD.darkened(0.3), 4.0)
		draw_circle(Vector2(1330, 512), 12, GOLD.darkened(0.1))
		draw_line(Vector2(1700, 560), Vector2(1690, 500), INK, 3.0)
		draw_circle(Vector2(1688, 494), 9, INK)


class Auctioneer extends Node2D:
	var arm: Node2D
	var head_tilt := 0.0
	var _t := 0.0
	func _ready() -> void:
		arm = Node2D.new()
		arm.position = Vector2(40, -40)
		arm.rotation = -0.6
		add_child(arm)
		arm.draw.connect(func():
			arm.draw_line(Vector2.ZERO, Vector2(70, -10), INK, 22.0)
			arm.draw_line(Vector2(70, -10), Vector2(120, -40), INK, 18.0)
			arm.draw_line(Vector2(118, -40), Vector2(150, -70), Color("5a3320"), 7.0)
			arm.draw_rect(Rect2(138, -96, 34, 22), Color("5a3320")))
		arm.queue_redraw()
	func point_at(p: Vector2) -> void:
		var tw := create_tween()
		tw.tween_property(self, "head_tilt", clampf((p.x - global_position.x) / 2000.0, -0.25, 0.25), 0.3)
	func raise_hammer(stage: int) -> void:
		var tw := create_tween()
		tw.tween_property(arm, "rotation", [-0.6, -1.0, -1.45][clampi(stage, 0, 2)], 0.4).set_trans(Tween.TRANS_SINE)
	func strike() -> void:
		var tw := create_tween()
		tw.tween_property(arm, "rotation", -1.4, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_property(arm, "rotation", 0.25, 0.07).set_ease(Tween.EASE_IN)
		tw.tween_interval(0.25)
		tw.tween_property(arm, "rotation", -0.6, 0.6).set_trans(Tween.TRANS_SINE)
	func _process(delta: float) -> void:
		_t += delta
		position.y = 470 + sin(_t * 1.6) * 2.0
		queue_redraw()
	func _draw() -> void:
		var body := PackedVector2Array([Vector2(-70, 100), Vector2(-60, -40), Vector2(-20, -70), Vector2(30, -70), Vector2(60, -40), Vector2(70, 100)])
		draw_colored_polygon(body, INK)
		draw_line(Vector2(-60, -40), Vector2(-20, -70), Color(1.0, 0.85, 0.55, 0.6), 2.5)
		draw_set_transform(Vector2(0, -95), head_tilt, Vector2.ONE)
		draw_circle(Vector2.ZERO, 30, INK)
		draw_rect(Rect2(-6, 24, 12, 14), INK)
		draw_arc(Vector2.ZERO, 30, -2.6, -0.4, 16, Color(1.0, 0.85, 0.55, 0.8), 2.5)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
		# Col blanc et nœud papillon.
		draw_colored_polygon(PackedVector2Array([Vector2(-14, -68), Vector2(14, -68), Vector2(0, -40)]), CREAM.darkened(0.15))
		draw_colored_polygon(PackedVector2Array([Vector2(-12, -62), Vector2(0, -56), Vector2(12, -62), Vector2(12, -50), Vector2(0, -56), Vector2(-12, -50)]), INK)


class Bidder extends Node2D:
	var shade := INK
	## Vitesse de flânerie (galerie, Puces) ; 0 = immobile.
	var walk := 0.0
	var home_x := 0.0
	var hat := 0
	var paddle: Node2D
	var head_x := 0.0
	var _t := 0.0
	var _phase := 0.0
	var _lift := 0.0
	func _ready() -> void:
		hat = randi() % 3
		_phase = randf() * TAU
		paddle = Node2D.new()
		paddle.position = Vector2(40, -40)
		paddle.rotation = 0.9
		paddle.visible = false
		add_child(paddle)
		paddle.draw.connect(func():
			paddle.draw_line(Vector2.ZERO, Vector2(0, -120), shade, 14.0)
			paddle.draw_line(Vector2(0, -120), Vector2(0, -150), Color("7a6a50"), 4.0)
			paddle.draw_rect(Rect2(-24, -200, 48, 54), CREAM.darkened(0.25))
			paddle.draw_rect(Rect2(-24, -200, 48, 54), GOLD.darkened(0.4), false, 2.0))
		paddle.queue_redraw()
	func raise() -> void:
		paddle.visible = true
		var tw := create_tween()
		tw.tween_property(paddle, "rotation", 0.0, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_interval(1.1)
		tw.tween_property(paddle, "rotation", 0.9, 0.35)
		tw.tween_callback(func(): paddle.visible = false)
	func look_at_x(x: float) -> void:
		var tw := create_tween()
		tw.tween_property(self, "head_x", clampf((x - global_position.x) / 60.0, -10.0, 10.0), randf_range(0.2, 0.5))
		tw.tween_interval(randf_range(1.0, 2.0))
		tw.tween_property(self, "head_x", 0.0, 0.8)
	func flinch() -> void:
		_lift = 8.0
	func _process(delta: float) -> void:
		_t += delta
		if walk != 0.0:
			position.x += walk * delta
			position.y = 830 + absf(sin(_t * 4.0 + _phase)) * -4.0
			if position.x < -150 or position.x > W + 150:
				walk = -walk
		elif home_x != 0.0 and absf(position.x - home_x) > 1.0:
			position.x = lerpf(position.x, home_x, delta * 2.0)
		_lift = lerpf(_lift, 0.0, delta * 6.0)
		queue_redraw()
	func _draw() -> void:
		var breathe := sin(_t * 1.3 + _phase) * 2.5
		var shoulders := PackedVector2Array([Vector2(-80, 120), Vector2(-70, -10 + breathe), Vector2(-30, -40 + breathe), Vector2(30, -40 + breathe), Vector2(70, -10 + breathe), Vector2(80, 120)])
		draw_colored_polygon(shoulders, shade)
		var hp := Vector2(head_x, -80 + breathe - _lift)
		draw_circle(hp, 34, shade)
		draw_rect(Rect2(hp.x - 12, hp.y + 26, 24, 20), shade)
		# Liseré de lumière côté estrade : donne du volume aux silhouettes.
		var rim := Color(1.0, 0.78, 0.45, 0.55)
		draw_arc(hp, 34, -1.2, 0.6, 12, rim, 2.0)
		draw_line(Vector2(30, -40 + breathe), Vector2(70, -10 + breathe), rim, 2.0)
		match hat:
			0:  # feutre
				draw_rect(Rect2(hp.x - 56, hp.y - 18, 112, 10), shade)
				draw_colored_polygon(PackedVector2Array([hp + Vector2(-34, -16), hp + Vector2(-28, -58), hp + Vector2(28, -58), hp + Vector2(34, -16)]), shade)
				draw_rect(Rect2(hp.x - 33, hp.y - 26, 66, 7), shade.lightened(0.08))
			1:  # chapeau cloche
				draw_circle(hp + Vector2(0, -16), 38, shade)
				draw_rect(Rect2(hp.x - 46, hp.y - 12, 92, 8), shade)
			_:
				pass


## Ta palette, au premier plan : c'est toi qui enchéris.
class PlayerPaddle extends Node2D:
	var _tw: Tween
	func _draw() -> void:
		draw_line(Vector2(-30, 160), Vector2(0, 0), INK, 34.0)
		draw_line(Vector2(0, 0), Vector2(0, -60), Color("7a6a50"), 8.0)
		draw_rect(Rect2(-70, -190, 140, 140), CREAM.darkened(0.1))
		draw_rect(Rect2(-70, -190, 140, 140), GOLD.darkened(0.3), false, 4.0)
		draw_string(ThemeDB.fallback_font, Vector2(-30, -98), "58", HORIZONTAL_ALIGNMENT_CENTER, 60, 52, INK)
	func raise() -> void:
		if _tw:
			_tw.kill()
		_tw = create_tween()
		_tw.tween_property(self, "position:y", 1010.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		_tw.tween_interval(0.9)
		_tw.tween_property(self, "position:y", 1320.0, 0.4).set_trans(Tween.TRANS_SINE)


## Lampe suspendue de l'atelier : elle oscille et éclaire le chevalet.
class HangingLamp extends Node2D:
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		rotation = sin(_t * 0.9) * 0.05
		queue_redraw()
	func _draw() -> void:
		draw_line(Vector2.ZERO, Vector2(0, 240), INK, 3.0)
		draw_colored_polygon(PackedVector2Array([Vector2(-60, 300), Vector2(60, 300), Vector2(24, 240), Vector2(-24, 240)]), Color("2e4a3a"))
		draw_circle(Vector2(0, 300), 14, Color(1.0, 0.95, 0.75))
		draw_colored_polygon(PackedVector2Array([Vector2(-60, 300), Vector2(60, 300), Vector2(260, 900), Vector2(-260, 900)]), Color(1.0, 0.92, 0.7, 0.09 + 0.01 * sin(_t * 9.0)))


## Le chevalet de l'expert, une toile posée dessus, la loupe à côté.
class Easel extends Node2D:
	func _draw() -> void:
		var wood := Color("5a3a22")
		draw_line(Vector2(-150, 360), Vector2(-40, -260), wood, 14.0)
		draw_line(Vector2(150, 360), Vector2(40, -260), wood, 14.0)
		draw_line(Vector2(0, -280), Vector2(0, 360), wood.darkened(0.2), 10.0)
		draw_rect(Rect2(-170, 60, 340, 18), wood)
		draw_rect(Rect2(-150, -200, 300, 250), GOLD.darkened(0.2))
		draw_rect(Rect2(-138, -188, 276, 226), Color("3d5a7a").lerp(CREAM, 0.15))
		draw_rect(Rect2(-138, -188, 276, 226), Color(0, 0, 0, 0.25))
		draw_circle(Vector2(210, 320), 34, Color("1a1a17"))
		draw_circle(Vector2(210, 320), 26, Color(0.75, 0.85, 0.95, 0.5))
		draw_line(Vector2(234, 344), Vector2(290, 400), Color("1a1a17"), 10.0)


## Spot de galerie : un cône de lumière chaude sur chaque toile.
class Spot extends Node2D:
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		draw_rect(Rect2(-14, -20, 28, 22), Color("2a2a2a"))
		var a := 0.08 + 0.01 * sin(_t * 1.3 + position.x)
		draw_colored_polygon(PackedVector2Array([Vector2(-10, 0), Vector2(10, 0), Vector2(150, 440), Vector2(-150, 440)]), Color(1.0, 0.92, 0.75, a))


## Les étals des Puces : auvents rayés qui ondulent au vent.
class Stalls extends Node2D:
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		for i in 5:
			var x := 40.0 + i * 390.0
			var y := 430.0 + float((i * 41) % 60)
			draw_rect(Rect2(x + 20, y + 80, 300, 250), Color("2a1f18"))
			draw_rect(Rect2(x + 10, y + 300, 320, 40), Color("4a3524"))
			# Bric-à-brac : cadres, vases, horloge.
			for k in 4:
				var bx := x + 40 + k * 70
				draw_rect(Rect2(bx, y + 220 - (k % 2) * 40, 50, 80 + (k % 2) * 40), [GOLD.darkened(0.3), Color("6e1a1f"), Color("2d4a7a"), CREAM.darkened(0.3)][k])
			draw_circle(Vector2(x + 270, y + 170), 26, CREAM.darkened(0.2))
			draw_line(Vector2(x + 270, y + 170), Vector2(x + 270, y + 154), INK, 3.0)
			# Auvent rayé.
			var wave := sin(_t * 1.6 + i) * 6.0
			for k in 8:
				var c := Color("9e2328") if k % 2 == 0 else CREAM.darkened(0.15)
				var x0 := x + k * 42.0
				draw_colored_polygon(PackedVector2Array([Vector2(x0, y), Vector2(x0 + 42, y), Vector2(x0 + 42, y + 70 + wave), Vector2(x0, y + 70 + wave)]), c)
			for k in 8:
				draw_circle(Vector2(x + 21 + k * 42, y + 70 + wave), 21, Color("9e2328") if k % 2 == 0 else CREAM.darkened(0.15))


## Guirlande d'ampoules au-dessus des allées.
class StringLights extends Node2D:
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		for row in 2:
			var y0 := 120.0 + row * 140.0
			var prev := Vector2(-100, y0)
			for i in 26:
				var x := -100.0 + i * 85.0
				var p := Vector2(x, y0 + 50.0 * sin(float(i % 6) / 5.0 * PI) + sin(_t * 1.2 + i * 0.4 + row) * 4.0)
				draw_line(prev, p, INK.lightened(0.1), 2.0)
				var glow := 0.75 + 0.25 * sin(_t * 3.0 + i * 1.7 + row)
				draw_circle(p + Vector2(0, 12), 22, Color(1.0, 0.8, 0.45, 0.06 * glow))
				draw_circle(p + Vector2(0, 12), 7, Color(1.0, 0.85, 0.55, glow))
				prev = p


## L'enseigne au néon, de l'autre côté de la rue : rouge, elle grésille.
class Neon extends Node2D:
	var _t := 0.0
	var _off := 0.0
	func _process(delta: float) -> void:
		_t += delta
		_off = maxf(0.0, _off - delta)
		if randf() < 0.01:
			_off = randf_range(0.05, 0.25)
		queue_redraw()
	func _draw() -> void:
		var on := 0.15 if _off > 0.0 else 1.0
		var red := Color(1.0, 0.2, 0.25, on)
		var font := ThemeDB.fallback_font
		for g in [10.0, 6.0]:
			draw_string(font, Vector2(1430, 330), "HÔTEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, Color(1.0, 0.2, 0.25, 0.12 * on), g)
		draw_string(font, Vector2(1430, 330), "HÔTEL", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, red)
		draw_string(font, Vector2(1470, 420), "PIGALLE", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, Color(1.0, 0.6, 0.3, 0.8 * on))
		# Reflet rouge dans la pièce.
		draw_rect(Rect2(-100, 0, W + 200, H), Color(1.0, 0.1, 0.15, 0.04 * on))


## Vautrin, dans l'encadrement de la porte : il fume et attend.
class VautrinFigure extends Node2D:
	var _t := 0.0
	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
	func _draw() -> void:
		var b := sin(_t * 1.1) * 2.0
		var body := PackedVector2Array([Vector2(-90, 210), Vector2(-80, -60 + b), Vector2(-30, -100 + b), Vector2(30, -100 + b), Vector2(80, -60 + b), Vector2(90, 210)])
		draw_colored_polygon(body, INK)
		var hp := Vector2(0, -140 + b)
		draw_circle(hp, 38, INK)
		draw_rect(Rect2(hp.x - 70, hp.y - 24, 140, 12), INK)
		draw_colored_polygon(PackedVector2Array([hp + Vector2(-42, -20), hp + Vector2(-34, -72), hp + Vector2(34, -72), hp + Vector2(42, -20)]), INK)
		draw_line(hp + Vector2(30, 14), hp + Vector2(52, 12), Color("8a5a3a"), 5.0)
		var ember := 0.6 + 0.4 * sin(_t * 2.3)
		draw_circle(hp + Vector2(54, 12), 4, Color(1.0, 0.45, 0.1, ember))
		var rim := Color(1.0, 0.85, 0.55, 0.5)
		draw_arc(hp, 38, -2.8, -1.2, 12, rim, 2.0)
		draw_line(Vector2(-80, -60 + b), Vector2(-30, -100 + b), rim, 2.0)

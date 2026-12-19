extends PhaseView
## Mardi, l'exposition. 30 secondes pour promener la lampe sur les toiles du catalogue.
## Clic sur ce que l'outil révèle : tampon FAUX et note au carnet.

const KIND := {"signature": 1, "craquelures": 2, "toile_neuve": 3, "retouche": 4, "dessin_dessous": 5, "pigment": 6}
const HINT := {
	"uv": "Promène la lampe. Ce qui reste noir sous l'UV a été repeint ; un blanc trop vif trahit une toile neuve.",
	"loupe": "Regarde de près : un trait doublé, des craquelures trop régulières. Clique dessus.",
	"radio": "La radio voit sous la peinture : un autre tableau, un blanc trop moderne.",
}
const PAINT_BOX := Rect2(540, 96, 720, 720)

var lot_i := 0
var tool := "uv"
var painting: FramedPainting
var mat: ShaderMaterial
var title: Label
var detail: Label
var hint: Label
var note: PaperNote
var note_text: Label
var clock: Label
var thumbs: Array[FramedPainting] = []
var tools: Dictionary = {}
var next_btn: Button
var go_btn: Button
var _acc := 0.0
var _closing := false
## La une de L'Écho (événement de la semaine) : le chrono attend qu'on l'ait lue.
var news: NewsFlash
var _last_sec := -1

func light() -> Array:
	return [Vector2(0.47, 0.42), Vector2(0.42, 0.62), 0.95]

func enter() -> void:
	var hdr := UI.text("Mardi, l'exposition", 22, UI.GOLD_LIGHT, "hand")
	put(hdr, Vector2(1480, 34))
	if s().grand_rule != "":
		var gr := UI.text("Grande Vente", 34, UI.DANGER, "display")
		put(gr, Vector2(1300, 120))
		var why := UI.wrap(UI.text(_grand_text(), 18, UI.CREAM, "hand"), 360)
		put(why, Vector2(1300, 168))
	clock = UI.text("0:30", 52, UI.CREAM, "display")
	put(clock, Vector2(1740, 56))
	var dial := ClockIcon.new()
	put(dial, Vector2(1700, 92))
	# Les toiles du catalogue, en colonne à droite.
	for i in s().lots.size():
		var p := Game.db.painting(StringName(s().lots[i].pid))
		var sz := FramedPainting.fit(p.image, Vector2(130, 110), 6)
		var t := UI.framed(p.image, sz, 6)
		put(t, Vector2(1790 - sz.x / 2, 250 + i * 130 - sz.y / 2 + 55))
		t.mouse_filter = Control.MOUSE_FILTER_STOP
		t.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		t.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _show(i))
		thumbs.append(t)
		if s().lots[i].marked:
			t.stamp("FAUX", UI.DANGER, 26, false)
	hint = UI.wrap(UI.text("", 21, Color("e7ddff"), "hand"), 330)
	put(hint, Vector2(1300, 330))
	note = PaperNote.new()
	note.size = Vector2(330, 210)
	note.pin = true
	note.rotation_degrees = 2
	note.visible = false
	put(note, Vector2(1300, 300))
	note_text = UI.wrap(UI.text("", 19, UI.INK, "hand", false), 290)
	note_text.position = Vector2(22, 24)
	note.add_child(note_text)
	# Outils, en ronds en bas à droite.
	var tx := 1500.0
	for tname in ["loupe", "uv", "radio"]:
		var b := ToolButton.new()
		b.tool = tname
		b.caption = {"loupe": "Loupe  1", "uv": "Lampe UV  2", "radio": "Radio  3"}[tname]
		b.locked = not Game.rules.tool_allowed(s(), tname)
		if tname == "uv" and s().grand_rule == "panne": b.caption = "Panne !"
		b.pressed.connect(func(): _pick_tool(tname))
		put(b, Vector2(tx, 920))
		tools[tname] = b
		tx += 130
	next_btn = UI.pill("Toile suivante", "primary")
	next_btn.pressed.connect(func(): _show((lot_i + 1) % s().lots.size()))
	put(next_btn, Vector2(60, 970))
	go_btn = UI.pill("Aller à la vente", "quiet", 21)
	go_btn.pressed.connect(_close)
	put(go_btn, Vector2(340, 976))
	if not Game.rules.tool_allowed(s(), "uv"):
		tool = "loupe"
	_show(0)
	_pick_tool(tool)
	_front_page()

## Le lundi matin, L'Écho des Ventes annonce ce qui change cette semaine.
func _front_page() -> void:
	var e := Game.rules.event(s())
	var head := ""
	var body := ""
	if e:
		head = e.headline
		body = e.text
		var tag := UI.wrap(UI.text("À la une : " + e.text, 18, UI.GOLD_LIGHT, "hand"), 360)
		put(tag, Vector2(1300, 230 if s().grand_rule == "" else 260))
	elif s().grand_rule != "":
		head = "GRANDE VENTE À DROUOT"
		body = _grand_text()
	if head == "" or s().expo_time < Game.rules.bal.expo_seconds * 0.5:
		return
	news = NewsFlash.new()
	news.headline = head
	news.body = body
	news.week = s().week
	news.dismissed.connect(func(): news = null)
	# Par-dessus tout (HUD et boutons compris) : on lit la une avant de toucher à quoi que ce soit.
	if main and main.popups:
		main.popups.add_child(news)
	else:
		add_child(news)

func _grand_text() -> String:
	match s().grand_rule:
		"whitcomb": return "Mr. Whitcomb est en ville : il ne lâche jamais sous deux fois l'estimation. Fais-le payer."
		"panne": return "Panne de courant : pas de lampe UV ce soir. Loupe et radio seulement."
	return ""

func _show(i: int) -> void:
	lot_i = i
	if painting:
		painting.queue_free()
	var lot: Dictionary = s().lots[i]
	var p := Game.db.painting(StringName(lot.pid))
	var sz := FramedPainting.fit(p.image, PAINT_BOX.size, 16)
	painting = UI.framed(p.image, sz, 16, false)
	put(painting, PAINT_BOX.position + (PAINT_BOX.size - sz) / 2)
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/lens.gdshader")
	painting.image.material = mat
	painting.image.mouse_filter = Control.MOUSE_FILTER_STOP
	painting.image.mouse_default_cursor_shape = Control.CURSOR_CROSS
	painting.image.gui_input.connect(_on_canvas_input)
	painting.image.mouse_exited.connect(func(): mat.set_shader_parameter("lens_on", false))
	mat.set_shader_parameter("aspect", painting.image.size.x / painting.image.size.y)
	mat.set_shader_parameter("lens_on", false)
	_update_shader()
	if lot.marked:
		painting.stamp("FAUX", UI.DANGER, 0, false)
	Juice.enter(painting, Vector2(40, 0), 0.25)
	if title: title.queue_free()
	if detail: detail.queue_free()
	title = UI.text(p.title, 34, UI.CREAM, "display")
	detail = UI.text("attribuée à %s, %d, estimée %s" % [p.artist.display_name, p.year, UI.francs(lot.estimate)], 21, UI.MUTED)
	add_child(title)
	add_child(detail)
	title.reset_size()
	detail.reset_size()
	title.position = Vector2(900 - title.size.x / 2, PAINT_BOX.end.y + 26)
	detail.position = Vector2(900 - detail.size.x / 2, PAINT_BOX.end.y + 74)
	for k in thumbs.size():
		thumbs[k].highlight = UI.CREAM if k == i else Color(0, 0, 0, 0)
		thumbs[k].dim = 0.0 if (k == i or s().lots[k].looked) else 0.55
	_refresh_note()

func _update_shader() -> void:
	var lot: Dictionary = s().lots[lot_i]
	var defs := []
	for d in lot.defects.slice(0, 4):
		defs.append(Vector4(d.x, d.y, KIND.get(d.kind, 1), 1.0 if d.found else 0.0))
	while defs.size() < 4:
		defs.append(Vector4.ZERO)
	mat.set_shader_parameter("def", defs)
	mat.set_shader_parameter("count", mini(4, lot.defects.size()))
	mat.set_shader_parameter("mode", {"loupe": 1, "uv": 2, "radio": 3}[tool])
	mat.set_shader_parameter("radius", Game.rules.lens_radius(s()))

func _pick_tool(t: String) -> void:
	if not Game.rules.tool_allowed(s(), t):
		Audio.click("cancel")
		Fx.shake(tools[t], 6, 0.2)
		return
	tool = t
	for k in tools:
		tools[k].active = k == t
	hint.text = HINT[t]
	if mat: _update_shader()

func _on_canvas_input(e: InputEvent) -> void:
	if _closing:
		return
	if e is InputEventMouseMotion:
		var uv: Vector2 = e.position / painting.image.size
		mat.set_shader_parameter("lens", uv)
		mat.set_shader_parameter("lens_on", true)
	elif e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var uv: Vector2 = e.position / painting.image.size
		act({"type": "probe", "lot": lot_i, "tool": tool, "x": uv.x, "y": uv.y})

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and not e.echo:
		match e.keycode:
			KEY_1: _pick_tool("loupe")
			KEY_2: _pick_tool("uv")
			KEY_3: _pick_tool("radio")
			KEY_TAB: _show((lot_i + 1) % s().lots.size())

func _process(dt: float) -> void:
	if _closing or s().phase != "expo" or news != null:
		return
	_acc += dt
	if _acc >= 0.1:
		act({"type": "expo_tick", "dt": _acc})
		_acc = 0.0
	var t := s().expo_time
	var sec := int(ceil(t))
	clock.text = "%d:%02d" % [sec / 60, sec % 60]
	if sec != _last_sec:
		_last_sec = sec
		if sec <= 5 and sec > 0:
			clock.add_theme_color_override("font_color", UI.DANGER)
			Juice.bump(clock, 1.2)
			Audio.tick(20 - sec)

func on_event(ev: Dictionary) -> void:
	match ev.type:
		"fake_found":
			_on_fake(ev)
		"probe_miss":
			Audio.click("advance")
		"expo_closed":
			_on_closed()

func _on_fake(ev: Dictionary) -> void:
	_update_shader()
	var at := painting.global_position + Vector2(ev.x, ev.y) * painting.image.size
	Juice.feedback(Juice.MEDIUM, at, self, "whisper")
	if ev.first:
		var first_ever: bool = s().stats.fakes_found == 1
		painting.stamp("FAUX", UI.DANGER)
		thumbs[ev.lot].stamp("FAUX", UI.DANGER, 26)
		if first_ever:
			await _unmasked_cinematic()
	_refresh_note()

## Mini-cinématique « Le faux démasqué » : la salle s'éteint autour de la toile, 1,5 s
## (la première fois de la partie), passable d'un clic.
func _unmasked_cinematic() -> void:
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0)
	veil.set_anchors_preset(Control.PRESET_FULL_RECT)
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(veil)
	move_child(veil, painting.get_index())
	var word := UI.text("Un faux.", 64, UI.DANGER, "display")
	put(word, Vector2(PAINT_BOX.end.x + 50, 160))
	var skip := [false]
	veil.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: skip[0] = true)
	var tw := create_tween()
	tw.tween_property(veil, "color:a", 0.7, 0.25)
	tw.parallel().tween_property(painting, "scale", Vector2(1.04, 1.04), 0.25)
	Juice.enter(word, Vector2(-20, 0), 0.3)
	var t := 0.0
	while t < 1.3 and not skip[0]:
		await get_tree().process_frame
		t += get_process_delta_time()
	var out := create_tween()
	out.tween_property(veil, "color:a", 0.0, 0.2)
	out.parallel().tween_property(painting, "scale", Vector2.ONE, 0.2)
	out.parallel().tween_property(word, "modulate:a", 0.0, 0.2)
	await out.finished
	veil.queue_free()
	word.queue_free()

func _refresh_note() -> void:
	var lot: Dictionary = s().lots[lot_i]
	var lines := []
	for d in lot.defects:
		if d.found:
			lines.append(Expo.TEXT.get(d.kind, ""))
	if lines.is_empty():
		note.visible = false
		hint.visible = true
		return
	hint.visible = false
	note.visible = true
	lines.append("Mercredi : fuis-le, ou fais-le monter pour vider la bourse des rivaux.")
	note_text.text = "\n\n".join(lines)
	note_text.reset_size()
	note.size.y = note_text.size.y + 56
	note.queue_redraw()

func _exit_tree() -> void:
	if news and is_instance_valid(news):
		news.queue_free()

func _close() -> void:
	if _closing: return
	act({"type": "end_expo"})

func _on_closed() -> void:
	_closing = true
	var l := UI.text("La salle ferme.", 72, UI.CREAM, "display")
	put(l, Vector2(960 - 280, 460))
	Juice.enter(l, Vector2(0, 20), 0.3)
	Audio.going(0)
	await get_tree().create_timer(0.9).timeout
	main.advance()

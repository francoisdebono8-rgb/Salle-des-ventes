extends BaseScreen
## Mardi : l'inspection. La toile est sur le chevalet, en grand. Chaque outil coûte une
## action la première fois, puis on peut rebasculer dessus librement. Un faux ne se voit
## jamais à l'œil nu : seulement avec l'outil qui révèle son défaut (shaders/inspect.gdshader).

const TOOL_NAMES := {&"loupe": "Loupe", &"uv": "Lampe UV", &"radio": "Radio"}
const MODE := {&"normal": 0, &"loupe": 1, &"uv": 2, &"radio": 3}

var _focus_uid := -1
var _view_mode: StringName = &"normal"
var _view: TextureRect

func background() -> String:
	return "res://assets/art/bg_salle.jpg"

func build() -> void:
	var s := Game.state
	var lots := s.selected_lots()
	if _focus_uid < 0 and not lots.is_empty():
		_focus_uid = lots[0].uid
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 36)
	add_child(h)

	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 10)
	h.add_child(list)
	list.add_child(Palette.title("Sur le chevalet", 26, Palette.GOLD))
	for l in lots:
		var mark := ""
		if not l.found_defects.is_empty(): mark = "   ⚠"
		elif not l.inspected_tools.is_empty(): mark = "   ✓"
		var b := Palette.button(l.painting.title + mark, Palette.BURGUNDY.lightened(0.15) if l.uid == _focus_uid else Palette.PANEL, 17)
		b.custom_minimum_size = Vector2(340, 52)
		b.pressed.connect(func(): _focus_uid = l.uid; _view_mode = &"normal"; refresh())
		list.add_child(b)
	list.add_child(Palette.label("Temps restant : %d action(s)" % s.inspection_left, 20, Palette.CREAM))
	if lots.is_empty():
		list.add_child(Palette.label("Aucun lot coché. Rien à inspecter.", 20, Palette.MUTED))
		return
	var lot := s.find_lot(_focus_uid)

	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 14)
	h.add_child(center)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Palette.gilded_frame())
	center.add_child(frame)
	_view = TextureRect.new()
	_view.custom_minimum_size = Vector2(620, 500)
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_view.texture = lot.painting.image
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/inspect.gdshader")
	_view.material = mat
	frame.add_child(_view)
	_apply_view(lot)
	center.add_child(Palette.title(lot.painting.title, 26, Palette.CREAM))
	center.add_child(Palette.label("%s, %d  ·  Estimation %s" % [lot.painting.artist.display_name, lot.painting.year, Fx.francs(lot.estimate)], 18, Palette.GOLD))

	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	center.add_child(tools)
	var nb := Palette.button("À l'œil nu", Palette.PANEL if _view_mode != &"normal" else Palette.BURGUNDY, 18)
	nb.custom_minimum_size = Vector2(150, 54)
	nb.pressed.connect(func(): _view_mode = &"normal"; _apply_view(lot); refresh())
	tools.add_child(nb)
	for t in Defects.TOOLS:
		var owned := s.tools.has(t)
		var used := lot.used_tool(t)
		var label: String = TOOL_NAMES[t] + ("" if owned else "  🔒") + ("" if used or not owned else "  (1 action)")
		var b := Palette.button(label, Palette.BURGUNDY if _view_mode == t else Palette.BLUE, 18)
		b.custom_minimum_size = Vector2(150, 54)
		b.disabled = not owned or (not used and s.inspection_left <= 0)
		b.pressed.connect(func():
			_view_mode = t
			if used:
				refresh()
			else:
				request.emit({"type": "inspect", "uid": lot.uid, "tool": t}))
		tools.add_child(b)

	var notes := VBoxContainer.new()
	notes.add_theme_constant_override("separation", 10)
	h.add_child(notes)
	notes.add_child(Palette.title("Notes d'expert", 26, Palette.GOLD))
	if lot.inspected_tools.is_empty():
		notes.add_child(Palette.label("Pas encore examinée.", 18, Palette.MUTED))
	for t in lot.inspected_tools:
		var any := false
		for d in lot.found_defects:
			if Defects.tool_for(d) == t:
				any = true
				var l := Palette.label("• " + Defects.TEXT[d], 19, Color("ff6b5e"))
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x = 420
				notes.add_child(l)
		if not any:
			notes.add_child(Palette.label("• %s : rien d'anormal." % TOOL_NAMES[t], 19, Color("8fd49a")))

func _apply_view(lot: Lot) -> void:
	var mat: ShaderMaterial = _view.material
	mat.set_shader_parameter("mode", MODE[_view_mode])
	# Les défauts ne s'affichent que si l'outil a vraiment été utilisé sur ce lot.
	for d in [&"signature", &"craquelures", &"toile_neuve", &"retouche", &"dessin_dessous", &"pigment"]:
		var visible := lot.defects.has(d) and lot.used_tool(Defects.tool_for(d))
		mat.set_shader_parameter("d_" + String(d), visible)
	var r := RandomNumberGenerator.new()
	r.seed = lot.uid * 7919
	mat.set_shader_parameter("spot", Vector2(r.randf_range(0.25, 0.75), r.randf_range(0.25, 0.7)))
	var others := Game.db.paintings.values().filter(func(p): return p != lot.painting and p.image != null)
	if not others.is_empty():
		mat.set_shader_parameter("ghost", others[lot.uid % others.size()].image)

func play(events: Array[Dictionary]) -> void:
	refresh()
	for e in events:
		if e.type == "clue_found":
			Audio.stamp()
			Fx.hitstop(get_tree(), Game.bal.hitstop_ms_small)
			Fx.shake(self, 4)
		elif e.type == "tool_used":
			Audio.paddle()

func primary_text() -> String:
	return "Aller à la vente →"

func on_primary() -> void:
	request.emit({"type": "next_day"})

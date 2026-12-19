extends BaseScreen
## Mardi : l'inspection. Chaque outil coûte une action. Un outil voit ou ne voit pas :
## aucun hasard. Les notes restent affichées sur chaque lot.

var _focus_uid := -1
var _log: VBoxContainer

func build() -> void:
	var s := Game.state
	var lots := s.selected_lots()
	if _focus_uid < 0 and not lots.is_empty():
		_focus_uid = lots[0].uid
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 40)
	add_child(h)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 12)
	h.add_child(list)
	list.add_child(Palette.label("Lots à inspecter", 22, Palette.GOLD))
	for l in lots:
		var b := Palette.button("%s%s" % [l.painting.title, "  ⚠" if not l.found_defects.is_empty() else ""],
			Palette.PANEL.lightened(0.15 if l.uid == _focus_uid else 0.0), 18)
		b.custom_minimum_size = Vector2(360, 54)
		b.pressed.connect(func(): _focus_uid = l.uid; refresh())
		list.add_child(b)
	if lots.is_empty():
		list.add_child(Palette.label("Aucun lot coché. Rien à inspecter.", 20, Palette.MUTED))
		return
	var lot := s.find_lot(_focus_uid)
	var center := VBoxContainer.new()
	center.add_theme_constant_override("separation", 14)
	h.add_child(center)
	center.add_child(PaintingCard.new().setup(lot, true))
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 12)
	center.add_child(tools)
	for t in Defects.TOOLS:
		var owned := s.tools.has(t)
		var b := Palette.button({&"loupe": "Loupe", &"uv": "Lampe UV", &"radio": "Radio"}[t] + ("" if owned else " 🔒"), Palette.BLUE, 20)
		b.custom_minimum_size = Vector2(170, 56)
		b.disabled = not owned or lot.used_tool(t) or s.inspection_left <= 0
		b.pressed.connect(func(): request.emit({"type": "inspect", "uid": lot.uid, "tool": t}))
		tools.add_child(b)
	center.add_child(Palette.label("Temps restant : %d actions" % s.inspection_left, 20, Palette.GOLD))
	_log = VBoxContainer.new()
	h.add_child(_log)
	_log.add_child(Palette.label("Notes d'expert", 22, Palette.GOLD))
	for t in lot.inspected_tools:
		var any := false
		for d in lot.found_defects:
			if Defects.tool_for(d) == t:
				any = true
				var l := Palette.label("• " + Defects.TEXT[d], 18, Palette.FAKE)
				l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
				l.custom_minimum_size.x = 520
				_log.add_child(l)
		if not any:
			_log.add_child(Palette.label("• %s : rien d'anormal." % String(t).capitalize(), 18, Palette.REAL))

func play(events: Array[Dictionary]) -> void:
	refresh()
	for e in events:
		if e.type == "clue_found":
			Fx.hitstop(get_tree(), Game.bal.hitstop_ms_small)
			Fx.shake(self, 4)

func primary_text() -> String:
	return "Aller à la vente →"

func on_primary() -> void:
	request.emit({"type": "next_day"})

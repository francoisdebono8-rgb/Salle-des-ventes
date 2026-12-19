extends BaseScreen
## Lundi : le catalogue. On coche les lots qu'on ira voir (4 au plus).

func build() -> void:
	var s := Game.state
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 18)
	add_child(v)
	v.add_child(Palette.heading("Lundi, le catalogue de Drouot"))
	v.add_child(Palette.label("Coche jusqu'à %d lots : tu iras les examiner demain à l'atelier." % Game.bal.max_selected_lots, 22, Palette.CREAM))
	var grid := HFlowContainer.new()
	grid.add_theme_constant_override("h_separation", 22)
	grid.add_theme_constant_override("v_separation", 30)
	v.add_child(grid)
	for l in s.lots:
		var card := PaintingCard.new().setup(l, true)
		grid.add_child(card)
		card.selected = l.selected
		card.clicked.connect(func(c): request.emit({"type": "toggle_lot", "uid": c.lot.uid}))

func primary_text() -> String:
	return "Aller à l'atelier (%d)" % Game.state.selected_lots().size()

func secondary_text() -> String:
	return "Relancer le catalogue (%s)" % Fx.francs(Game.rules.reroll_cost(Game.state))

func on_primary() -> void:
	request.emit({"type": "next_day"})

func on_secondary() -> void:
	request.emit({"type": "reroll"})

func play(events: Array[Dictionary]) -> void:
	for e in events:
		if e.type == "lot_toggled":
			for c in _cards():
				if c.lot.uid == e.uid:
					c.selected = e.selected
					Fx.squash(c, 0.06)
			buttons_changed.emit()
			return
	refresh()

func _cards() -> Array:
	var out := []
	for n in find_children("*", "PaintingCard", true, false):
		out.append(n)
	return out

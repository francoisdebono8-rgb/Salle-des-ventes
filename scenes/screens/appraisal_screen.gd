extends BaseScreen
## Jeudi : l'expertise. Les achats de la semaine passent sous le tampon, un par un.

var _revealed := false

func build() -> void:
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 20)
	add_child(v)
	var fresh: Array[Lot] = []
	for l in Game.state.collection:
		fresh.append(l)
	v.add_child(Palette.heading("Jeudi, chez l'expert"))
	v.add_child(Palette.label("Il passe tes achats de la semaine sous la lampe, un par un.", 22, Palette.CREAM))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	v.add_child(row)
	if fresh.is_empty():
		v.add_child(Palette.label("Tu n'as rien acheté cette semaine.", 20, Palette.MUTED))
	for l in fresh:
		var card := PaintingCard.new().setup(l, false)
		row.add_child(card)
		card.set_info("Payé : " + Fx.francs(l.price_paid), Palette.MUTED)
	if not _revealed:
		_revealed = true
		_reveal.call_deferred(row)

func _reveal(row: HBoxContainer) -> void:
	await wait(0.6)
	for c in row.get_children():
		if not is_instance_valid(c): return
		var l: Lot = c.lot
		if l.is_fake:
			c.stamp("FAUX", Palette.FAKE)
			Audio.stamp()
			Fx.hitstop(get_tree(), Game.bal.hitstop_ms_big)
			Fx.shake(self, 8)
		else:
			c.stamp("VRAI", Palette.REAL)
			Audio.stamp()
			Fx.shake(self, 2)
		var delta := l.true_value - l.price_paid
		c.set_info("Vaut %s (%s)" % [Fx.francs(l.true_value), ("+" if delta >= 0 else "") + Fx.francs(delta)],
			Palette.REAL if delta >= 0 else Palette.FAKE)
		await wait(0.7)

func primary_text() -> String:
	return "Rentrer à la galerie"

func on_primary() -> void:
	request.emit({"type": "next_day"})

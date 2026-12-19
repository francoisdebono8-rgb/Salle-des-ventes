extends BaseScreen
## Dimanche : Vautrin passe. On paie la traite, ou c'est la faillite.

func build() -> void:
	var s := Game.state
	var due := Economy.due(s, Game.bal)
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 22)
	add_child(v)
	v.add_child(Palette.label("Dimanche soir. La pluie, le néon, et Vautrin dans l'encadrement de la porte.", 26))
	v.add_child(Palette.label("« La traite de la semaine %d, mon petit. %s. »" % [s.week, Fx.francs(due)], 30, Palette.GOLD))
	v.add_child(Palette.label("Tu as %s." % Fx.francs(s.money), 26, Palette.CREAM if s.money >= due else Palette.FAKE))
	var after := s.money - due
	if after >= 0:
		v.add_child(Palette.label("Il te restera %s, plus %s d'intérêts." % [Fx.francs(after), Fx.francs(Game.bal.interest_for(after))], 22, Palette.MUTED))
		v.add_child(Palette.label("La semaine prochaine, on demandera : %s." % String(s.demand_tag).replace("_", " "), 20, Palette.MUTED))

func primary_text() -> String:
	var s := Game.state
	return "Payer Vautrin" if s.money >= Economy.due(s, Game.bal) else "Avouer que tu ne peux pas payer"

func on_primary() -> void:
	request.emit({"type": "pay"})

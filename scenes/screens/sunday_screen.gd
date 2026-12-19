extends BaseScreen
## Dimanche : le bureau de Vautrin, à Pigalle. Il est dans l'encadrement de la porte
## (décor vivant). On paie la traite, ou c'est la faillite.

func background_dim() -> float:
	return 0.15

func build() -> void:
	var s := Game.state
	var due := Economy.due(s, Game.bal)
	var p := DecoPanel.make(40, 0.86)
	p.position = Vector2(0, 40)
	p.custom_minimum_size = Vector2(820, 0)
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 20)
	p.add_child(v)
	v.add_child(Palette.heading("Dimanche soir, à Pigalle"))
	var mood := Palette.label("La pluie, le néon d'en face. Vautrin attend dans l'encadrement de la porte, sa cigarette au coin des lèvres.", 21, Palette.MUTED)
	mood.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(mood)
	var quote := Palette.title("« La traite de la semaine %d, mon petit. %s. »" % [s.week, Fx.francs(due)], 36, Palette.GOLD)
	quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(quote)
	v.add_child(Palette.label("Tu as %s." % Fx.francs(s.money), 28, Palette.CREAM if s.money >= due else Palette.FAKE))
	var after := s.money - due
	if after >= 0:
		v.add_child(Palette.label("Il te restera %s, plus %s d'intérêts." % [Fx.francs(after), Fx.francs(Game.bal.interest_for(after))], 21, Palette.MUTED))
		v.add_child(Palette.label("La semaine prochaine, on demandera : %s." % String(s.demand_tag).replace("_", " "), 21, Palette.MUTED))
	else:
		v.add_child(Palette.label("▲ Il te manque %s. Vautrin reprendra la galerie." % Fx.francs(-after), 22, Palette.FAKE.lightened(0.2)))

func primary_text() -> String:
	var s := Game.state
	return "Payer Vautrin" if s.money >= Economy.due(s, Game.bal) else "Avouer que tu ne peux pas payer"

func on_primary() -> void:
	request.emit({"type": "pay"})

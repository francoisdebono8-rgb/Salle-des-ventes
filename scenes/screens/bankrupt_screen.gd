extends BaseScreen
## Faillite : bilan de la partie. Plus tard : l'atelier de l'oncle (méta-progression).

signal restart

func background_dim() -> float:
	return 0.35

func build() -> void:
	var s := Game.state
	var p := DecoPanel.make(44, 0.9)
	p.position = Vector2(0, 30)
	p.custom_minimum_size = Vector2(900, 0)
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	p.add_child(v)
	v.add_child(Palette.title("Faillite.", 80, Palette.FAKE))
	v.add_child(Palette.label("Vautrin a repris la galerie. Tu as tenu %d semaine(s)." % (s.week - 1), 26))
	v.add_child(Palette.label("Ventes totales : %s" % Fx.francs(s.total_sales), 22, Palette.GOLD))
	v.add_child(Palette.label("Meilleur vernissage : %s" % Fx.francs(s.best_sale), 22, Palette.GOLD))
	v.add_child(Palette.label("Faux achetés : %d   ·   repérés à temps : %d" % [s.fakes_bought, s.fakes_spotted], 22, Palette.MUTED))
	v.add_child(Palette.label("Points de carnet gagnés : %d (atelier de l'oncle : à venir)" % Economy.carnet_points(s), 22, Palette.CREAM))

func primary_text() -> String:
	return "Rejouer"

func on_primary() -> void:
	restart.emit()

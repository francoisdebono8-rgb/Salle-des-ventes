extends BaseScreen
## Faillite : bilan de la partie. Plus tard : l'atelier de l'oncle (méta-progression).

signal restart

func build() -> void:
	var s := Game.state
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 18)
	add_child(v)
	v.add_child(Palette.label("Faillite.", 72, Palette.FAKE))
	v.add_child(Palette.label("Vautrin a repris la galerie. Tu as tenu %d semaine(s)." % (s.week - 1), 26))
	v.add_child(Palette.label("Ventes totales : %s   ·   Meilleur vernissage : %s" % [Fx.francs(s.total_sales), Fx.francs(s.best_sale)], 22, Palette.GOLD))
	v.add_child(Palette.label("Faux achetés : %d   ·   Faux repérés à temps : %d" % [s.fakes_bought, s.fakes_spotted], 22, Palette.MUTED))
	v.add_child(Palette.label("Points de carnet gagnés : %d (atelier de l'oncle : à venir)" % Economy.carnet_points(s), 22, Palette.CREAM))

func primary_text() -> String:
	return "Rejouer"

func on_primary() -> void:
	restart.emit()

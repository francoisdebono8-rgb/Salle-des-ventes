extends PhaseView
## Dimanche, Vautrin passe (3 s, passable). La recette couvre la traite, ou il saisit la galerie.

var vautrin: VautrinFigure
var line: Label
var _done := false

func light() -> Array:
	return [Vector2(0.62, 0.55), Vector2(0.35, 0.7), 0.97]

func enter() -> void:
	put(UI.text("Dimanche", 22, UI.GOLD_LIGHT, "hand"), Vector2(1480, 34))
	vautrin = VautrinFigure.new()
	put(vautrin, Vector2(2000, 330))
	line = UI.wrap(UI.text("", 34, UI.CREAM, "hand"), 760)
	put(line, Vector2(460, 470))
	var tw := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(vautrin, "position:x", 1080.0, 0.9)
	Audio.going(1)
	await tw.finished
	line.text = "« Bonsoir. Ma traite, je vous prie : %s. »" % UI.francs(s().debt)
	Juice.enter(line, Vector2(0, 10), 0.3)
	await get_tree().create_timer(0.9).timeout
	act({"type": "vautrin"})

func on_event(ev: Dictionary) -> void:
	match ev.type:
		"debt_paid":
			main.hud.stamp_note("Payé", UI.GREEN)
			Juice.feedback(Juice.MEDIUM, Vector2(200, 100), self, "stamp")
			line.text = "« Parfait. À dimanche prochain. Ce sera %s. »" % UI.francs(Game.bal.debt_for_week(s().week + 1)) if s().phase == "cafe" else "« La dernière. Vous êtes quitte. »"
			_next("Au Café" if s().phase == "cafe" else "Lire L'Écho des Ventes")
		"seized":
			main.hud.stamp_note("Saisie", UI.DANGER)
			Juice.feedback(Juice.BIG, Vector2(200, 100), self, "hammer")
			line.text = "« Il manquait %s. La galerie est à moi. »" % UI.francs(ev.missing)
			line.add_theme_color_override("font_color", UI.DANGER)
			_next("Lire L'Écho des Ventes")

func _next(label: String) -> void:
	await get_tree().create_timer(0.6).timeout
	var b := UI.pill(label, "primary", 26)
	b.pressed.connect(func():
		main.hud.note.clear_stamp()
		main.advance())
	put(b, Vector2(60, 970))
	Juice.enter(b, Vector2(0, 20))
	b.grab_focus()

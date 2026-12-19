extends PhaseView
## Écran titre, précédé une seule fois de la mini-cinématique « L'héritage » (8 s, passable).

var _intro: Control
var _skip := false

func light() -> Array:
	return [Vector2(0.62, 0.45), Vector2(0.7, 0.9), 0.75]

func enter() -> void:
	if not Game.seen_intro:
		await _heritage()
	_title()

func _heritage() -> void:
	_intro = Control.new()
	_intro.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_intro)
	var black := ColorRect.new()
	black.color = Color("0c0306")
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_intro.add_child(black)
	_intro.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed: _skip = true)
	var lines := [
		["Paris, automne 1958.", 30, "hand", UI.GOLD_LIGHT],
		["Ton oncle t'a laissé sa galerie, rue de Seine.", 40, "body", UI.CREAM],
		["Et ses dettes envers Vautrin.", 56, "display", UI.CREAM],
		["Huit semaines pour les rembourser. À l'œil.", 30, "hand", UI.GOLD_LIGHT],
	]
	var y := 330.0
	for ln in lines:
		var l := UI.text(ln[0], ln[1], ln[3], ln[2])
		_intro.add_child(l)
		l.reset_size()
		l.position = Vector2(960 - l.size.x / 2, y)
		y += l.size.y + 34
		Juice.enter(l, Vector2(0, 16), 0.6)
		if await _wait(1.8): break
	if not _skip:
		await _wait(1.2)
	var hint := UI.text("Clique pour passer", 16, UI.MUTED, "body")
	hint.queue_free()
	var tw := _intro.create_tween()
	tw.tween_property(_intro, "modulate:a", 0.0, 0.5)
	await tw.finished
	_intro.queue_free()
	Game.seen_intro = true
	Game.save_settings()

## Attend t secondes ; renvoie true si le joueur a cliqué pour passer.
func _wait(t: float) -> bool:
	var left := t
	while left > 0 and not _skip:
		await get_tree().process_frame
		left -= get_process_delta_time()
	return _skip

func _title() -> void:
	var sub := UI.text("Paris, automne 1958", 26, UI.GOLD_LIGHT, "hand")
	put(sub, Vector2(130, 250))
	var t := UI.text("La Salle\ndes ventes", 150, UI.CREAM, "display")
	t.add_theme_constant_override("line_spacing", -40)
	put(t, Vector2(120, 290))
	var pitch := UI.wrap(UI.text("Repère les faux, arrache les chefs-d'œuvre aux enchères, accroche-les pour faire exploser la recette du vernissage. Et paie Vautrin dimanche.", 28, UI.CREAM), 820)
	put(pitch, Vector2(130, 640))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 24)
	put(row, Vector2(130, 820))
	var go := UI.pill("Nouvelle partie", "primary", 26)
	go.pressed.connect(func(): main.start_new_run())
	row.add_child(go)
	if Game.has_save():
		var cont := UI.pill("Continuer", "quiet", 24)
		cont.pressed.connect(func():
			if not main.continue_run():
				cont.disabled = true)
		row.add_child(cont)
	if Game.profile.runs > 0 or Game.profile.carnets > 0:
		var at := UI.pill("L'atelier de l'oncle · %d carnets" % Game.profile.carnets, "quiet", 22)
		at.pressed.connect(func(): main.open_atelier())
		row.add_child(at)
	go.grab_focus.call_deferred()
	for i in [sub, t, pitch, row]:
		Juice.enter(i, Vector2(-30, 0), 0.5, 0.08 * [sub, t, pitch, row].find(i))

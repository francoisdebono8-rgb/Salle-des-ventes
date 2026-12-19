class_name AtelierView
extends Control
## L'atelier de l'oncle : la progression d'une partie à l'autre.
## Chaque partie terminée rapporte des carnets ; on les échange ici contre des améliorations
## qui s'appliquent à toutes les parties suivantes.

signal closed

var _cards: Control
var _count: Label


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(0.05, 0.02, 0.02, 0.9)
	veil.size = Vector2(1920, 1080)
	add_child(veil)
	var t := UI.text("L'atelier de l'oncle", 64, UI.CREAM, "display")
	t.position = Vector2(120, 60)
	add_child(t)
	var sub := UI.wrap(UI.text("Ses carnets d'expert t'apprennent le métier. Chaque partie en rapporte : 2 par semaine tenue, 1 par faux démasqué, 1 par rival plumé, 10 pour une victoire. Ce que tu achètes ici sert à toutes les parties suivantes.", 22, UI.MUTED, "hand"), 1300)
	sub.position = Vector2(124, 150)
	add_child(sub)
	_count = UI.text("", 40, UI.GOLD_LIGHT, "display")
	_count.position = Vector2(1500, 74)
	add_child(_count)
	_cards = Control.new()
	_cards.set_anchors_preset(Control.PRESET_FULL_RECT)
	_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_cards)
	var back := UI.pill("Retour", "primary", 26)
	back.pressed.connect(_close)
	back.position = Vector2(60, 970)
	add_child(back)
	_build()
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)
	back.grab_focus.call_deferred()


func _build() -> void:
	for c in _cards.get_children(): c.queue_free()
	var prof: Profile = Game.profile
	_count.text = "%d carnet%s" % [prof.carnets, "s" if prof.carnets > 1 else ""]
	var items: Array = Game.db.unlocks.values()
	items.sort_custom(func(a, b): return a.order < b.order)
	for i in items.size():
		var u: UnlockData = items[i]
		var note := PaperNote.new()
		note.size = Vector2(520, 230)
		note.rotation_degrees = [-1.5, 1.0, -0.5][i % 3]
		note.pin = true
		note.position = Vector2(124 + (i % 3) * 570, 290 + (i / 3) * 300)
		_cards.add_child(note)
		var owned: bool = prof.unlocked.has(String(u.id))
		var nm := UI.wrap(UI.text(u.display_name, 32, UI.INK, "display", false), 470)
		nm.position = Vector2(26, 22)
		note.add_child(nm)
		var tx := UI.wrap(UI.text(u.text, 21, UI.INK, "body", false), 470)
		tx.position = Vector2(26, 76)
		note.add_child(tx)
		if owned:
			note.stamp("Acquis", UI.GREEN)
		else:
			var b := UI.pill("Prendre · %d carnets" % u.cost, "primary", 20)
			b.position = Vector2(26, 156)
			b.disabled = not prof.can_buy(u)
			b.pressed.connect(func():
				if Game.buy_unlock(String(u.id)):
					Juice.feedback(Juice.MEDIUM, note.global_position + note.size / 2, self, "stamp")
					_build())
			note.add_child(b)
		Juice.enter(note, Vector2(0, 30), 0.3, 0.05 * i)


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	await tw.finished
	closed.emit()
	queue_free()

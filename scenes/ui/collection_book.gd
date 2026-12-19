class_name CollectionBook
extends Control
## Ta collection, d'un coup d'œil : chaque toile possédée avec sa cote au vernissage,
## ce qu'un collectionneur en donnerait, son peintre et son école, et les combinaisons
## qu'elle peut former. S'ouvre depuis le HUD (ou la touche C), se ferme d'un clic.

signal closed


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(0.04, 0.01, 0.02, 0.88)
	veil.size = Vector2(1920, 1080)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	var s := Game.state
	var t := UI.text("Ta collection", 60, UI.CREAM, "display")
	t.position = Vector2(120, 60)
	add_child(t)
	var total_cote := 0
	var total_sell := 0
	for i in s.collection.size():
		var p := Game.db.painting(StringName(s.collection[i].pid))
		if not (s.collection[i].fake and s.collection[i].known):
			total_cote += Game.bal.cote_of(p.base_value)
		total_sell += Game.rules.sell_price(s, i)
	var sub := UI.text("%d toile(s) · cote totale au vernissage %s · revente possible %s · %d cadre(s) au mur" % [
		s.collection.size(), UI.francs(total_cote), UI.francs(total_sell), s.frames], 22, UI.GOLD_LIGHT, "hand")
	sub.position = Vector2(124, 150)
	add_child(sub)
	if s.collection.is_empty():
		var e := UI.wrap(UI.text("Rien encore. Mercredi, à Drouot, garde ta palette levée pour arracher une toile aux rivaux.", 28, UI.MUTED), 1200)
		e.position = Vector2(124, 260)
		add_child(e)
	var by_artist := {}
	var by_school := {}
	for c in s.collection:
		var p := Game.db.painting(StringName(c.pid))
		by_artist[String(p.artist.id)] = by_artist.get(String(p.artist.id), 0) + 1
		by_school[String(p.artist.movement)] = by_school.get(String(p.artist.movement), 0) + 1
	var cols := 5
	for i in s.collection.size():
		var c: Dictionary = s.collection[i]
		var p := Game.db.painting(StringName(c.pid))
		var x := 124.0 + (i % cols) * 340.0
		var y := 220.0 + (i / cols) * 400.0
		var f := UI.framed(p.image, FramedPainting.fit(p.image, Vector2(220, 190), 9), 9)
		f.position = Vector2(x, y)
		add_child(f)
		if c.fake and c.known:
			f.stamp("FAUX", UI.DANGER, 30, false)
		var name := UI.wrap(UI.text(p.title, 22, UI.CREAM, "display"), 300)
		name.position = Vector2(x, y + 200)
		add_child(name)
		var lines := ["%s · %s" % [p.artist.display_name, String(p.artist.movement).capitalize()]]
		if c.fake and c.known:
			lines.append("Faux connu : ne s'accroche pas")
		else:
			lines.append("Cote au vernissage : %s" % UI.francs(Game.bal.cote_of(p.base_value)))
		lines.append("Revente : %s" % UI.francs(Game.rules.sell_price(s, i)))
		var combos := []
		if by_artist[String(p.artist.id)] >= 2: combos.append("paire %s" % p.artist.display_name.get_slice(" ", 1))
		if by_school[String(p.artist.movement)] >= 3: combos.append("école")
		if p.tags().has(StringName(s.theme)): combos.append("thème du salon")
		if not combos.is_empty():
			lines.append("Combine : " + ", ".join(combos))
		var info := UI.wrap(UI.text("\n".join(lines), 18, UI.MUTED, "hand"), 300)
		info.position = Vector2(x, y + 260)
		add_child(info)
		Juice.enter(f, Vector2(0, 20), 0.3, 0.03 * i)
	var hint := UI.text("Clique n'importe où pour refermer", 20, UI.MUTED, "hand")
	hint.position = Vector2(124, 1010)
	add_child(hint)
	modulate.a = 0.0
	create_tween().tween_property(self, "modulate:a", 1.0, 0.2)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		_close()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode in [KEY_ESCAPE, KEY_C]:
		_close()
		get_viewport().set_input_as_handled()


func _close() -> void:
	set_process_unhandled_input(false)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.15)
	await tw.finished
	closed.emit()
	queue_free()

extends PhaseView
## Le grenier (boucle « L'atelier ») : une seule scène vivante, en 3D, avec par-dessus
## les objets qu'on manipule. Choisir un lot sur l'étal, le frotter sur le chevalet, puis
## glisser la toile vers le brocanteur, la caisse du samedi ou le mur. Vautrin passe quand
## l'aiguille de l'horloge touche le rouge.

const CANVAS_BOX := Vector2(460, 340)
const CANVAS_CENTER := Vector2(960, 455)

var g: Grenier3D
var scrub: ScrubCanvas
var cartel: Label
var hint: Label
var money_l: Label
var _money := 0
var note: PaperNote
var note_amount: Label
var note_text: Label
var note_count: Label
var tags: Array[Control] = []
var place_btns: Array[Button] = []
var tool_icons: Array[ToolIcon] = []
var zones := {}            # "dealer"/"crate"/"wall" -> Label
var sale_btn: Button
var _ghost: Control
var _dragging := false
var _paused := false
var _cine: MasterpieceCine
var _ended := false
var place_cap: Label
var guide: GuidePointer
const ZOOM_K := 1.5         # la toile grossit quand la caméra s'approche du chevalet
var _zoomed := false

func light() -> Array:
	return [Vector2(0.5, 0.5), Vector2(0.9, 0.9), 0.0]

func a() -> AtelierState:
	return Game.astate

func enter() -> void:
	var deco: Control = get_parent().get_node_or_null("Decor")
	if deco: deco.visible = false
	g = Grenier3D.new()
	get_parent().add_child(g)
	get_parent().move_child(g, 0)
	Events.atelier_event.connect(_on_event)
	await get_tree().process_frame
	g.set_etal(a().etal)
	g.set_wall(a().wall)
	g.set_crate(a().crate)
	_build_money()
	_build_note()
	_build_places()
	_build_tools()
	_build_tags()
	_build_zones()
	sale_btn = UI.pill("Ouvrir la vente", "primary", 26)
	sale_btn.pressed.connect(_open_sale)
	put(sale_btn, Vector2(1480, 960))
	hint = UI.text("", 34, UI.CREAM, "display")
	_ink(hint, 6)
	add_child(hint)
	cartel = UI.text("", 28, UI.CREAM, "hand")
	_ink(cartel, 6)
	add_child(cartel)
	guide = GuidePointer.new()
	add_child(guide)
	_load_easel()
	_refresh()
	_guide()

func _ink(l: Label, size_px := 8) -> void:
	l.add_theme_color_override("font_outline_color", Color(0.1, 0.06, 0.03, 0.92))
	l.add_theme_constant_override("outline_size", size_px)

# --- Objets permanents ------------------------------------------------------------------------

func _build_money() -> void:
	var coin := Coin.new()
	coin.position = Vector2(820, 1000)
	add_child(coin)
	money_l = UI.text(UI.francs(a().money), 64, UI.GOLD_LIGHT, "display")
	_ink(money_l, 10)
	money_l.position = Vector2(852, 960)
	add_child(money_l)
	_money = a().money

func _build_note() -> void:
	note = PaperNote.new()
	note.size = Vector2(420, 160)
	note.position = Vector2(56, 44)
	note.rotation_degrees = -2
	note.pin = true
	add_child(note)
	note_text = UI.text("Petit, je passe prendre", 21, UI.INK, "hand", false)
	note_text.position = Vector2(22, 18)
	note.add_child(note_text)
	note_amount = UI.text("", 52, UI.DANGER, "display", false)
	note_amount.position = Vector2(20, 44)
	note.add_child(note_amount)
	var sub := UI.text("quand l'aiguille touche le rouge. — V.", 21, UI.INK, "hand", false)
	sub.position = Vector2(22, 108)
	note.add_child(sub)
	note_count = UI.text("", 21, UI.INK, "hand", false)
	note_count.position = Vector2(350, 18)
	note.add_child(note_count)

func _build_places() -> void:
	var cap := UI.text("Ce matin, tu chines à :", 24, UI.CREAM, "hand")
	_ink(cap, 8)
	put(cap, Vector2(236, 800))
	place_cap = cap
	var x := 236.0
	for i in Game.abal.places.size():
		var b := UI.pill("", "quiet", 22)
		b.pressed.connect(_choose_place.bind(i))
		put(b, Vector2(x, 842))
		place_btns.append(b)
		x += 196

func _build_tools() -> void:
	var r := g.board_rect()
	var n := Game.abal.tools.size()
	for i in n:
		var t := ToolIcon.new()
		var d: Dictionary = Game.abal.tools[i]
		t.id = d.id
		t.price = d.price
		t.tooltip_text = "%s · %s\n%s" % [d.name, UI.francs(d.price), d.text]
		t.bought.connect(_buy_tool)
		add_child(t)
		t.position = Vector2(r.position.x + (i + 0.5) * r.size.x / n - 46, r.position.y + r.size.y / 2 - 52)
		tool_icons.append(t)

func _build_tags() -> void:
	for t in tags: t.queue_free()
	tags.clear()
	for i in a().etal.size():
		var lot: Dictionary = a().etal[i]
		var r := g.lot_rect(i)
		var tag := PaperNote.new()
		tag.size = Vector2(170, 92 if not a().has_tool("loupe") else 118)
		tag.position = Vector2(r.get_center().x - 85, r.end.y + 6)
		tag.rotation_degrees = [-3.0, 2.0, -1.5][i % 3]
		tag.pin = true
		tag.mouse_filter = Control.MOUSE_FILTER_STOP
		tag.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		tag.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _buy(i))
		add_child(tag)
		var prov := UI.text(lot.prov, 18, UI.INK, "hand", false)
		prov.position = Vector2(12, 12)
		tag.add_child(prov)
		var dirt := UI.text("crasse " + "●".repeat(int(lot.dirt)) + "○".repeat(3 - int(lot.dirt)), 18, Color(UI.INK, 0.7), "hand", false)
		dirt.position = Vector2(12, 36)
		tag.add_child(dirt)
		var won: bool = lot.get("won", false)
		if won: prov.text = "Gagné à Drouot"
		var price := UI.text("À toi !" if won else UI.francs(lot.price), 30, UI.GREEN if won else (UI.INK if a().money >= lot.price else UI.SEAL), "display", false)
		price.position = Vector2(12, 56)
		tag.add_child(price)
		if a().has_tool("loupe"):
			var est := UI.text("est. %s à %s" % [UI.francs(lot.est[0]), UI.francs(lot.est[1])], 17, UI.KLEIN, "hand", false)
			est.position = Vector2(12, 92)
			tag.add_child(est)
		tags.append(tag)
		# La toile 3D aussi se clique.
		var hit := Control.new()
		hit.position = r.position
		hit.size = r.size
		hit.mouse_filter = Control.MOUSE_FILTER_STOP
		hit.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		hit.tooltip_text = "Frotter ce lot (%s)" % UI.francs(lot.price)
		hit.gui_input.connect(func(e): if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT: _buy(i))
		add_child(hit)
		tags.append(hit)

func _build_zones() -> void:
	for k in ["dealer", "crate", "wall"]:
		var l := UI.text("", 26, UI.CREAM, "display")
		_ink(l, 10)
		l.visible = false
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		add_child(l)
		zones[k] = l

# --- Chevalet -----------------------------------------------------------------------------------

func _load_easel() -> void:
	if scrub:
		scrub.queue_free()
		scrub = null
	cartel.text = ""
	var e := a().easel
	if e.is_empty():
		hint.text = "Choisis une toile sur l'étal" if _tuto() > 0 else ""
		hint.reset_size()
		hint.position = CANVAS_CENTER - hint.size / 2
		g.easel_fit(Rect2(CANVAS_CENTER - Vector2(200, 150), Vector2(400, 300)))
		return
	hint.text = ""
	scrub = ScrubCanvas.new()
	var tex := CrouteArt.texture_for(e)
	add_child(scrub)
	move_child(scrub, 0)
	scrub.setup(e, tex, CANVAS_BOX, Game.atelier.brush_radius(a()), Vector2i(Game.abal.grid_w, Game.abal.grid_h), _strength())
	scrub.position = CANVAS_CENTER - scrub.size / 2
	scrub.scrubbed.connect(_on_scrub)
	scrub.grabbed.connect(_start_drag)
	g.easel_fit(Rect2(scrub.position, scrub.size))
	if e.revealed:
		scrub.reveal()
		_show_verdict(false)
	else:
		_zoom(true)

func _strength() -> float:
	var s: float = Game.abal.scrub_strength[clampi(int(a().easel.get("dirt", 1)) - 1, 0, 2)]
	return minf(0.95, s * (1.5 if a().has_tool("solvant") else 1.0))

func _on_scrub(cells: Array, _speed: float) -> void:
	hint.text = ""
	act_a({"type": "scrub", "cells": cells})

func act_a(action: Dictionary) -> Array[Dictionary]:
	return Game.adispatch(action)

# --- Actions ------------------------------------------------------------------------------------

func _buy(i: int) -> void:
	if _paused or _ended or _zoomed: return
	var ev := act_a({"type": "buy_lot", "i": i})
	if ev[0].type != "rejected" and _tuto() == 0: _set_tuto(1)
	if ev[0].type == "rejected":
		Audio.click("cancel")
		_say({"chevalet_occupe": "Finis d'abord la toile du chevalet.", "pas_assez_d_argent": "Pas assez d'argent pour ce lot."}.get(ev[0].reason, ""), g.lot_rect(i).get_center())
		if tags.size() > i * 2: Fx.shake(tags[i * 2], 6.0, 0.2)

func _choose_place(i: int) -> void:
	if _paused or _ended: return
	var ev := act_a({"type": "choose_place", "i": i})
	if ev.is_empty(): return
	if ev[0].type == "rejected":
		Audio.click("cancel")
		_say("Entrer à %s coûte %s." % [Game.abal.places[i].name, UI.francs(Game.abal.places[i].unlock)], place_btns[i].position + Vector2(80, -30))

func _buy_tool(id: String) -> void:
	if _ended: return
	var ev := act_a({"type": "buy_tool", "id": id})
	if ev[0].type == "rejected":
		Audio.click("cancel")
		for t in Game.abal.tools:
			if t.id == id: _say("%s : %s. %s" % [t.name, UI.francs(t.price), t.text], g.board_rect().get_center() + Vector2(0, 90))

func _open_sale() -> void:
	if _paused or _ended: return
	if not a().easel.is_empty() and a().easel.revealed:
		_say("Range d'abord la toile du chevalet.", CANVAS_CENTER)
		return
	main.open("encheres")

# --- Événements du cerveau ------------------------------------------------------------------------

func _on_event(ev: Dictionary) -> void:
	if not is_inside_tree(): return
	match ev.type:
		"lot_bought":
			Audio.coins(2)
			_float("-" + UI.francs(ev.lot.price), g.lot_rect(ev.i).get_center(), UI.DANGER)
			var n: Node3D = g.lot_nodes[ev.i]
			var tw := n.create_tween()
			tw.tween_property(n, "position", Vector3(0, 1.3, 1.9), 0.35).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
			tw.parallel().tween_property(n, "scale", Vector3(0.4, 0.4, 0.4), 0.35)
			await tw.finished
			Audio.stamp()
			g.set_etal(a().etal)
			_build_tags()
			_load_easel()
			if scrub: Juice.enter(scrub, Vector2(0, -40), 0.3)
			_guide()
		"damaged":
			if scrub: scrub.damage_at(ev.cell)
			Audio.click("cancel")
			cartel.text = "Peinture abîmée : -%d %%" % ev.dmg
			_place_cartel()
		"revealed":
			if _tuto() == 1: _set_tuto(2)
			guide.hide_now()
			if scrub: scrub.reveal()
			await get_tree().create_timer(0.3).timeout
			_show_verdict(true)
		"sold_to_dealer":
			g.dealer_nod()
			Audio.coins(5)
			_float("+" + UI.francs(ev.price), g.dealer_rect().get_center(), UI.GREEN.lightened(0.3))
			_after_place()
		"crated":
			g.set_crate(a().crate)
			Audio.stamp()
			_after_place()
		"hung":
			g.focus("wall", 0.6)
			get_tree().create_timer(1.8).timeout.connect(func(): if is_inside_tree() and not _zoomed: g.focus("room", 0.7))
			g.set_wall(a().wall)
			Audio.fanfare()
			_float("Prestige +%d %%" % roundi(Game.abal.wall_bonus * 100), g.wall_slot_screen(a().wall.size() - 1), UI.GOLD_LIGHT)
			_after_place()
		"set_complete":
			_say("Série %s complète ! Les enchères montent de %d %%." % [ev.name, roundi(Game.abal.set_bonus * 100)], g.wall_rect().get_center(), 4.0)
			Juice.feedback(Juice.BIG, g.wall_rect().get_center(), self, "fanfare")
		"tool_bought":
			Audio.fanfare()
			for t in tool_icons:
				if t.id == ev.id: Juice.bump(t, 1.5)
			if scrub and not a().easel.is_empty():
				scrub.radius_frac = Game.atelier.brush_radius(a())
				scrub._strength = _strength()
		"etal_refreshed", "place_changed":
			g.set_etal(a().etal)
			_build_tags()
			if ev.type == "place_changed":
				Audio.whisper()
				_say("%s : %s." % [Game.abal.places[ev.i].name, Game.abal.places[ev.i].sub], Vector2(500, 560), 2.5)
		"place_unlocked":
			Juice.feedback(Juice.MEDIUM, place_btns[ev.i].position, self, "fanfare")
		"clock_tick":
			Audio.tick(int(15 - ev.left))
			Fx.shake(note, 3.0, 0.15)
		"vautrin_paid":
			g.vautrin_visit()
			Audio.knock()
			note.stamp("Payé", UI.GREEN)
			_float("-" + UI.francs(ev.amount), note.position + Vector2(160, 160), UI.DANGER)
		"vautrin_seizes":
			g.vautrin_visit()
			Audio.knock()
			note.stamp("Saisie", UI.DANGER)
			Juice.feedback(Juice.BIG, g.wall_rect().get_center(), self, "sigh")
			var p: PaintingData = Game.db.painting(StringName(ev.pid))
			_say("Il te manquait de l'argent. Vautrin décroche « %s »." % (p.title if p else ev.pid), g.wall_rect().get_center(), 4.0)
			g.set_wall(a().wall)
		"next_debt":
			get_tree().create_timer(2.0).timeout.connect(func(): if is_inside_tree(): note.clear_stamp() if note.has_method("clear_stamp") else null)
		"vautrin_closes":
			g.vautrin_visit(5.0)
			Audio.knock()
			_end(false, "Vautrin ferme l'atelier", "Il te manquait %s, et ton mur était vide. Garde des toiles pour la vente, ou accroche un chef-d'œuvre : il te servira de gage." % UI.francs(ev.missing))
		"free":
			_end(true, "Libre !", "Dette réglée, %d chef%s-d'œuvre au mur. Ton oncle serait fier, petit." % [ev.wall, "s" if ev.wall > 1 else ""])
	_refresh()

func _show_verdict(fresh: bool) -> void:
	var e := a().easel
	var tier := int(e.tier)
	var words := ["CROÛTE", "BELLE TOILE", "CHEF-D'ŒUVRE"]
	var cols := [Color("6b5a45"), UI.KLEIN, UI.DANGER]
	if fresh:
		var st := UI.text(words[tier], 64, cols[tier], "display", false)
		st.add_theme_color_override("font_outline_color", UI.PAPER)
		st.add_theme_constant_override("outline_size", 14)
		add_child(st)
		st.reset_size()
		st.pivot_offset = st.size / 2
		st.position = CANVAS_CENTER - st.size / 2
		st.rotation_degrees = -9
		st.scale = Vector2(2.6, 2.6)
		st.modulate.a = 0.0
		var tw := st.create_tween()
		tw.tween_property(st, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(st, "modulate:a", 1.0, 0.1)
		Juice.feedback(Juice.MEDIUM if tier > 0 else Juice.SMALL, CANVAS_CENTER, self, "stamp")
		tw.tween_interval(0.9 if tier < 2 else 0.4)
		tw.tween_property(st, "modulate:a", 0.0, 0.3)
		tw.tween_callback(st.queue_free)
		if tier == 2:
			await tw.finished
			await _masterpiece()
	var v := Game.atelier.value_of(e)
	var name := "Une croûte" if tier == 0 else ("Signé %s" % e.minor if tier == 1 else _ptitle(e.pid))
	cartel.text = "%s · cote %s" % [name, UI.francs(v)]
	if tier == 2 and a().wall.has(e.pid):
		cartel.text += " · déjà sur ton mur"
	await _zoom(false)
	_place_cartel()
	_start_choice()
	_guide()

func _ptitle(pid: String) -> String:
	var p: PaintingData = Game.db.painting(StringName(pid))
	return "« %s »" % p.title if p else pid

func _masterpiece() -> void:
	var p: PaintingData = Game.db.painting(StringName(a().easel.pid))
	if p == null: return
	_paused = true
	_cine = MasterpieceCine.new()
	main.overlay.add_child(_cine)
	_cine.play(p.image, "CHEF-D'ŒUVRE !", "%s, « %s », %d" % [p.artist.display_name, p.title, p.year])
	await _cine.done
	_cine = null
	_paused = false

func _place_cartel() -> void:
	cartel.reset_size()
	var y := (scrub.position.y + scrub.size.y + 18) if scrub else CANVAS_CENTER.y + 190
	cartel.position = Vector2(960 - cartel.size.x / 2, y)

# --- Décider en glissant la toile ------------------------------------------------------------------

func _start_choice() -> void:
	if scrub == null: return
	scrub.set_draggable(true)
	var e := a().easel
	zones.dealer.text = "Vendre au brocanteur\n%s tout de suite" % UI.francs(Game.atelier.dealer_price(e))
	zones.crate.text = "Garder pour samedi\naux enchères : peut monter… ou pas" if a().crate.size() < Game.abal.crate_size else "Caisse pleine"
	zones.wall.text = "Accrocher au mur\n+%d %% aux enchères, pour toujours" % roundi(Game.abal.wall_bonus * 100) if Game.atelier.can_hang(a()) else ("Le mur : chefs-d'œuvre seulement" if int(e.tier) < 2 else "Déjà sur ton mur")
	_layout_zones()
	for k in zones:
		zones[k].visible = true
		zones[k].modulate = Color(1, 1, 1, 1) if _zone_ok(k) else Color(1, 1, 1, 0.45)
		Juice.enter(zones[k], Vector2(0, 12), 0.3)
	hint.text = "Glisse la toile vers ton choix"
	hint.add_theme_font_size_override("font_size", 30)
	hint.reset_size()
	hint.position = Vector2(960 - hint.size.x / 2, scrub.position.y - hint.size.y - 14)
	hint.modulate.a = 1.0

func _zone_ok(k: String) -> bool:
	match k:
		"dealer": return true
		"crate": return a().crate.size() < Game.abal.crate_size
		"wall": return Game.atelier.can_hang(a())
	return false

func _zone_rect(k: String) -> Rect2:
	match k:
		"dealer": return g.dealer_rect().grow(30)
		"crate": return g.crate_rect().grow(30)
		_: return g.wall_rect().grow(20)

func _layout_zones() -> void:
	for k in zones:
		var l: Label = zones[k]
		l.reset_size()
		var r := _zone_rect(k)
		var y := r.position.y - l.size.y - 6
		if k == "wall": y = r.end.y + 6
		if k == "dealer": y = r.position.y - l.size.y + 10
		l.position = Vector2(clampf(r.get_center().x - l.size.x / 2, 16, 1904 - l.size.x), y)

func _end_choice() -> void:
	for k in zones: zones[k].visible = false
	hint.text = ""

# --- Zoom sur le chevalet ---------------------------------------------------------------------------

## La caméra s'approche du chevalet et la toile grossit sous la main ; tout le reste s'efface.
func _zoom(on: bool) -> void:
	if on == _zoomed:
		return
	_zoomed = on
	var dur := 0.7
	var tw := g.focus("easel" if on else "room", dur)
	if scrub:
		var st := create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		st.tween_property(scrub, "scale", Vector2.ONE * (ZOOM_K if on else 1.0), dur)
	for t in tags:
		t.visible = not on
	_refresh()
	await tw.finished
	if not on and is_inside_tree():
		_build_tags()

func _start_drag(_pos: Vector2) -> void:
	if _dragging or scrub == null: return
	_dragging = true
	var sz := FramedPainting.fit(scrub.tex, Vector2(240, 200), 10)
	_ghost = UI.framed(scrub.tex, sz, 10)
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.pivot_offset = sz / 2
	main.overlay.add_child(_ghost)
	_ghost.position = get_global_mouse_position() - sz / 2
	scrub.modulate.a = 0.35
	Audio.click("advance")

func _input(e: InputEvent) -> void:
	if not _dragging: return
	if e is InputEventMouseMotion:
		var p: Vector2 = e.position
		_ghost.position = p - _ghost.size / 2
		_ghost.rotation_degrees = (p.x - 960) / 60.0
		for k in zones:
			var over := _zone_ok(k) and _zone_rect(k).has_point(p)
			zones[k].scale = Vector2(1.12, 1.12) if over else Vector2.ONE
			zones[k].add_theme_color_override("font_color", UI.GOLD_LIGHT if over else UI.CREAM)
	elif e is InputEventMouseButton and not e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var p: Vector2 = e.position
		var target := ""
		for k in zones:
			if _zone_ok(k) and _zone_rect(k).has_point(p): target = k
		_dragging = false
		if target == "":
			var tw := _ghost.create_tween()
			tw.tween_property(_ghost, "position", scrub.position + scrub.size / 2 - _ghost.size / 2, 0.2)
			tw.tween_callback(_ghost.queue_free)
			scrub.modulate.a = 1.0
			Audio.click("cancel")
			return
		_fly_ghost_to(target)
		act_a({"type": "place", "to": {"dealer": "dealer", "crate": "crate", "wall": "wall"}[target]})

func _fly_ghost_to(k: String) -> void:
	var to := _zone_rect(k).get_center()
	if k == "wall": to = g.wall_slot_screen(a().wall.size())
	var gh := _ghost
	_ghost = null
	var tw := gh.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(gh, "position", to - gh.size / 2, 0.28)
	tw.parallel().tween_property(gh, "scale", Vector2(0.3, 0.3), 0.28)
	tw.tween_callback(gh.queue_free)

func _after_place() -> void:
	_end_choice()
	if _tuto() == 2: _set_tuto(3)
	_load_easel()
	_guide()

# --- Rafraîchir ---------------------------------------------------------------------------------

func _refresh() -> void:
	if money_l == null: return
	if a().money != _money:
		var from := _money
		_money = a().money
		Fx.roll_label(money_l, from, _money, 0.45, func(v): return UI.francs(v))
		Juice.bump(money_l, 1.1)
	var d := Game.atelier.debt(a())
	note_amount.text = UI.francs(d.amount)
	note_count.text = "%d/%d" % [mini(a().debt_index + 1, Game.abal.debts.size()), Game.abal.debts.size()]
	note.ink = clampf(float(a().money) / maxf(1.0, d.amount), 0.0, 1.0)
	for i in place_btns.size():
		var P: Dictionary = Game.abal.places[i]
		var b := place_btns[i]
		# Progressif : on ne voit que les lieux ouverts, et le suivant quand il devient envisageable.
		var shown: bool = a().unlocked[i] or (a().unlocked[i - 1] and a().money >= P.unlock * 0.4)
		b.visible = shown and not _zoomed
		b.text = P.name if a().unlocked[i] else "%s · %s" % [P.name, UI.francs(P.unlock)]
		b.modulate = Color(1, 1, 1, 1) if (a().unlocked[i] or a().money >= P.unlock) else Color(1, 1, 1, 0.55)
		b.add_theme_color_override("font_color", UI.GOLD_LIGHT if i == a().place else UI.CREAM)
	var next_tool := 0
	for k in tool_icons.size():
		if a().has_tool(tool_icons[k].id): next_tool = k + 1
	for k in tool_icons.size():
		var t := tool_icons[k]
		# Les outils apparaissent un par un sur le panneau : celui qu'on a, et le prochain.
		t.visible = k <= next_tool and _tuto() >= 4 and not _zoomed
		t.owned = a().has_tool(t.id)
		t.affordable = a().money >= t.price
		t.queue_redraw()
	sale_btn.visible = (not a().crate.is_empty() or _tuto() >= 5) and not _zoomed
	sale_btn.text = ("Samedi à Drouot : vendre %d lot%s, puis acheter" % [a().crate.size(), "s" if a().crate.size() > 1 else ""]) if not a().crate.is_empty() else "Samedi à Drouot : acheter des toiles"
	sale_btn.reset_size()
	sale_btn.position.x = 1880 - sale_btn.size.x
	if place_cap: place_cap.visible = not _zoomed

func _process(dt: float) -> void:
	if g == null or note_amount == null or _ended: return
	var d := Game.atelier.debt(a())
	g.set_clock(1.0 - a().debt_time / float(d.seconds))
	note.rotation_degrees = 3.0 + (sin(Time.get_ticks_msec() * 0.02) * 2.5 if a().debt_time < 15.0 else 0.0)
	if not _paused and not _dragging and _tuto() >= 3:
		act_a({"type": "tick", "dt": dt})
	if scrub:
		var vs := scrub.size * scrub.scale
		g.easel_fit(Rect2(scrub.position + scrub.size / 2 - vs / 2, vs))
	if zones.dealer.visible:
		_layout_zones()

# --- Petits textes ------------------------------------------------------------------------------

func _float(t: String, pos: Vector2, col: Color) -> void:
	var l := UI.text(t, 40, col, "display")
	_ink(l, 10)
	add_child(l)
	l.reset_size()
	l.position = pos - l.size / 2
	var tw := l.create_tween().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(l, "position:y", l.position.y - 70, 1.1)
	tw.parallel().tween_property(l, "modulate:a", 0.0, 1.1).set_delay(0.4)
	tw.tween_callback(l.queue_free)

func _say(t: String, pos: Vector2, dur := 2.4) -> void:
	if t == "": return
	var l := UI.wrap(UI.text(t, 26, UI.CREAM, "hand"), 520)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ink(l, 9)
	add_child(l)
	l.reset_size()
	l.position = Vector2(clampf(pos.x - l.size.x / 2, 20, 1900 - l.size.x), clampf(pos.y - l.size.y / 2, 20, 1040 - l.size.y))
	Juice.enter(l, Vector2(0, 10), 0.25)
	var tw := l.create_tween()
	tw.tween_interval(dur)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)

# --- Fin de partie --------------------------------------------------------------------------------

func _end(won: bool, title: String, text: String) -> void:
	_ended = true
	await get_tree().create_timer(1.6).timeout
	var c := Control.new()
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.size = Vector2(1920, 1080)
	c.mouse_filter = Control.MOUSE_FILTER_STOP
	main.overlay.add_child(c)
	var bg := ColorRect.new()
	bg.color = UI.GREEN if won else UI.DANGER
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	c.add_child(bg)
	var t := UI.text(title, 120, UI.CREAM, "display")
	c.add_child(t)
	t.reset_size()
	t.position = Vector2(960 - t.size.x / 2, 330)
	var p := UI.wrap(UI.text(text, 30, UI.CREAM, "hand"), 900)
	p.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	c.add_child(p)
	p.reset_size()
	p.position = Vector2(960 - p.size.x / 2, 520)
	var again := UI.pill("Recommencer", "primary", 28)
	again.pressed.connect(func(): c.queue_free(); main.start_atelier())
	c.add_child(again)
	again.reset_size()
	again.position = Vector2(960 - again.size.x / 2, 720)
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.5)
	if won: Audio.fanfare()

# --- Guide des premières minutes ------------------------------------------------------------------
# Une étape à la fois, une flèche bleue sur ce qu'il faut toucher (jamais d'écran de règles).

func _tuto() -> int:
	return int(a().stats.get("tuto", 0))

func _set_tuto(n: int) -> void:
	a().stats["tuto"] = n
	_refresh()

func _guide() -> void:
	if guide == null or not is_inside_tree(): return
	await get_tree().process_frame
	if not is_inside_tree(): return
	match _tuto():
		0:
			var best := 0
			for i in a().etal.size():
				if int(a().etal[i].price) < int(a().etal[best].price): best = i
			guide.point(g.lot_rect(best), "Achète ta première toile :\nclique-la sur l'étal.", "down")
		1:
			if scrub and not a().easel.get("revealed", false):
				var vs := scrub.size * ZOOM_K
				guide.scrub_hint(Rect2(CANVAS_CENTER - vs / 2, vs), "Frotte ! Maintiens le clic\net passe sur toute la toile.")
		2:
			if scrub:
				guide.point(Rect2(scrub.position, scrub.size), "Attrape la toile et glisse-la\nvers ton choix.", "up")
		3:
			guide.point(Rect2(note.position, note.size), "Vautrin passe prendre son dû quand l'aiguille\ntouche le rouge. Aie l'argent, ou un tableau au mur.", "right")
			await get_tree().create_timer(5.0).timeout
			if is_inside_tree() and _tuto() == 3:
				_set_tuto(4)
				_guide()
		4:
			guide.hide_now()
			if not a().crate.is_empty() or int(a().stats.cleaned) >= 2:
				_set_tuto(5)
				await get_tree().process_frame
				guide.point(Rect2(sale_btn.position, sale_btn.size), "Samedi, à Drouot : c'est toi qui tiens\nle marteau. Et tu pourras acheter.", "up")
				get_tree().create_timer(6.0).timeout.connect(func(): if is_inside_tree(): guide.hide_now())
		_:
			guide.hide_now()

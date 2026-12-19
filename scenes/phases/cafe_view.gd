extends PhaseView
## Le Café, dimanche soir. Trois relations proposées, une à recruter (5 places à ta table).
## La carte dit en or ce qu'elle ferait avec ta collection actuelle.

var cards: Array[Control] = []
var seats: Array[Medallion] = []
var radio_card: Control

func light() -> Array:
	return [Vector2(0.55, 0.45), Vector2(0.6, 0.6), 0.9]

func enter() -> void:
	put(UI.text("Le Café, dimanche soir", 22, UI.GOLD_LIGHT, "hand"), Vector2(1480, 34))
	var t := UI.text("Qui veux-tu à ta table ?", 54, UI.CREAM, "display")
	put(t, Vector2(420, 90))
	_build_cards()
	_build_seats()
	var leave := UI.pill("Rentrer à la galerie", "primary", 26)
	leave.pressed.connect(func(): act({"type": "leave_cafe"}))
	put(leave, Vector2(60, 970))

func _build_cards() -> void:
	for c in cards: c.queue_free()
	cards.clear()
	var x := 420.0
	var offers: Array = s().cafe_offer.duplicate()
	for i in offers.size():
		var card := _card(Game.rules.relation(offers[i]), i)
		put(card, Vector2(x, 200))
		x += 370
		cards.append(card)
		Juice.enter(card, Vector2(0, 40), 0.4, 0.08 * i)
	if not s().tools.has("radio"):
		var rc := _radio_card()
		put(rc, Vector2(x, 200))
		cards.append(rc)
		Juice.enter(rc, Vector2(0, 40), 0.4, 0.3)

func _card(r: RelationData, i: int) -> Control:
	var note := PaperNote.new()
	note.size = Vector2(340, 470)
	note.rotation_degrees = [-2.0, 1.5, -1.0, 2.0][i % 4]
	note.pin = true
	var m := Medallion.new()
	m.rel = r
	m.show_name = false
	m.radius = 52
	note.add_child(m)
	m.position = Vector2(170 - 72, 26)
	var nm := UI.wrap(UI.text(r.display_name, 30, UI.INK, "display", false), 300)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.position = Vector2(20, 140)
	note.add_child(nm)
	var role := UI.wrap(UI.text(r.role, 18, Color("6a4a30"), "hand", false), 300)
	role.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	role.position = Vector2(20, 186)
	note.add_child(role)
	var tx := UI.wrap(UI.text(r.text, 21, UI.INK, "body", false), 280)
	tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tx.position = Vector2(30, 222)
	note.add_child(tx)
	var syn := _synergy(r)
	if syn != "":
		var sy := UI.wrap(UI.text(syn, 19, Color("8a6414"), "hand", false), 280)
		sy.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		sy.position = Vector2(30, 318)
		note.add_child(sy)
	var full := s().relations.size() >= Game.bal.relation_slots
	var b := UI.pill("Recruter · %s" % UI.francs(r.price), "primary", 21)
	b.disabled = full or s().money < r.price
	if full: b.text = "Ta table est pleine"
	elif s().money < r.price: b.text = "Trop cher · %s" % UI.francs(r.price)
	b.pressed.connect(func(): act({"type": "recruit", "id": String(r.id)}))
	note.add_child(b)
	b.position = Vector2(30, 390)
	b.custom_minimum_size.x = 280
	return note

func _radio_card() -> Control:
	var note := PaperNote.new()
	note.size = Vector2(300, 470)
	note.rotation_degrees = 2.5
	note.pin = true
	var tb := ToolButton.new()
	tb.tool = "radio"
	tb.active = true
	tb.disabled = true
	tb.caption = ""
	tb.position = Vector2(95, 30)
	note.add_child(tb)
	var nm := UI.wrap(UI.text("Appareil de radiographie", 28, UI.INK, "display", false), 260)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.position = Vector2(20, 150)
	note.add_child(nm)
	var tx := UI.wrap(UI.text("Voit sous la peinture. Le seul moyen de démasquer le Corbeau.", 20, UI.INK, "body", false), 250)
	tx.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tx.position = Vector2(25, 240)
	note.add_child(tx)
	var b := UI.pill("Acheter · %s" % UI.francs(Game.bal.radio_price), "primary", 21)
	b.disabled = s().money < Game.bal.radio_price
	b.pressed.connect(func(): act({"type": "buy_radio"}))
	note.add_child(b)
	b.position = Vector2(25, 390)
	b.custom_minimum_size.x = 250
	return note

## Ce que ferait la relation avec ta collection actuelle (écrit en or sur la carte).
func _synergy(r: RelationData) -> String:
	var col: Array = s().collection
	match String(r.kind):
		"engouement_par_peintre":
			var n := col.filter(func(c): return Game.db.painting(StringName(c.pid)).artist.id == r.param).size()
			return "Tu en as %d : +%d dès samedi." % [n, n] if n > 0 else ""
		"mur_complet_x2":
			return "Ta réserve : %d toile%s sur 5." % [col.size(), "s" if col.size() > 1 else ""]
		"maquiller_faux":
			var n := col.filter(func(c): return c.fake and c.known).size()
			return "%d faux dorment dans ta réserve." % n if n > 0 else ""
		"traite_moins":
			return "Prochaine traite : %s au lieu de %s." % [UI.francs(Game.bal.debt_for_week(s().week + 1) * 0.9), UI.francs(Game.bal.debt_for_week(s().week + 1))]
		"paires_plus":
			var by := {}
			for c in col:
				var a := String(Game.db.painting(StringName(c.pid)).artist.id)
				by[a] = by.get(a, 0) + 1
			var pairs := 0
			for a in by: pairs += int(by[a] / 2)
			return "Tu as %d paire%s." % [pairs, "s" if pairs > 1 else ""] if pairs > 0 else ""
	return ""

func _build_seats() -> void:
	for m in seats: m.queue_free()
	seats.clear()
	var cap := UI.text("Ta table", 20, UI.MUTED, "hand")
	if not has_node("SeatsCap"):
		cap.name = "SeatsCap"
		put(cap, Vector2(1290, 830))
	for i in Game.bal.relation_slots:
		var m := Medallion.new()
		m.radius = 38
		if i < s().relations.size():
			m.rel = Game.rules.relation(s().relations[i])
		put(m, Vector2(1290 + i * 122 - 20, 870))
		seats.append(m)

func on_event(ev: Dictionary) -> void:
	match ev.type:
		"recruited", "tool_bought":
			Juice.feedback(Juice.MEDIUM, Vector2(1500, 900), self, "stamp")
			Audio.fanfare()
			_build_cards()
			_build_seats()
		"week_started":
			main.advance()

extends BaseScreen
## Samedi : les Puces de Saint-Ouen. Trois étals, trois façons de devenir meilleur :
## mieux voir (la radio), mieux vendre (un cadre), plus de temps (l'étudiant).
## Chaque achat se paie en argent qui manquera peut-être dimanche : c'est le choix.

func build() -> void:
	var s := Game.state
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 26)
	add_child(v)
	v.add_child(Palette.heading("Samedi, aux Puces de Saint-Ouen"))
	var intro := Palette.label("Les brocanteurs déballent. Ce que tu achètes ici te servira toute la partie, mais Vautrin passe demain.", 22, Palette.CREAM)
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(intro)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 40)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(row)
	for item in Game.db.shop_items():
		row.add_child(_stall(s, item))

func _stall(s: RunState, item: ShopItem) -> Control:
	var p := DecoPanel.make(28, 0.86)
	p.custom_minimum_size = Vector2(440, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	p.add_child(v)
	var icon := Control.new()
	icon.custom_minimum_size = Vector2(0, 120)
	icon.draw.connect(func(): _draw_icon(icon, item))
	v.add_child(icon)
	var t := Palette.title(item.display_name, 30, Palette.CREAM)
	t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(t)
	var d := Palette.label(item.description, 19, Palette.MUTED)
	d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	d.custom_minimum_size = Vector2(380, 84)
	v.add_child(d)
	var why := Shop.block_reason(s, Game.bal, item)
	var due := Economy.due(s, Game.bal)
	var b := Palette.button("Acheter  %s" % Fx.francs(item.price), Palette.BLUE, 24)
	b.custom_minimum_size = Vector2(380, 64)
	v.add_child(b)
	var note := Palette.label("", 18, Palette.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(note)
	match why:
		"deja_achete":
			b.text = "Acheté"
			b.disabled = true
		"deja_possede":
			b.text = "Déjà à toi"
			b.disabled = true
		"galerie_pleine":
			b.text = "Galerie pleine"
			b.disabled = true
		"pas_assez_d_argent":
			b.disabled = true
			note.text = "Il te manque %s." % Fx.francs(item.price - s.money)
	if why == "" and s.money - item.price < due:
		note.text = "▲ Après cet achat, tu ne pourrais plus payer la traite (%s)." % Fx.francs(due)
		note.add_theme_color_override("font_color", Color("e0a040"))
	b.pressed.connect(func(): request.emit({"type": "buy", "item": String(item.id)}))
	return p

func _draw_icon(c: Control, item: ShopItem) -> void:
	var m := Vector2(c.size.x / 2, 62)
	var gold := Palette.GOLD
	match item.kind:
		ShopItem.Kind.TOOL:
			c.draw_rect(Rect2(m + Vector2(-60, -48), Vector2(120, 90)), Color("1a2a22"))
			c.draw_rect(Rect2(m + Vector2(-60, -48), Vector2(120, 90)), gold, false, 3.0)
			for k in 4:
				c.draw_arc(m, 14.0 + k * 9, -0.9, 0.9, 10, Color(0.6, 1.0, 0.8, 0.6 - k * 0.12), 2.0)
			c.draw_line(m + Vector2(-40, 50), m + Vector2(40, 50), gold, 4.0)
		ShopItem.Kind.FRAME:
			c.draw_rect(Rect2(m + Vector2(-55, -52), Vector2(110, 104)), gold, false, 12.0)
			c.draw_rect(Rect2(m + Vector2(-42, -40), Vector2(84, 80)), Palette.CREAM.darkened(0.3))
		ShopItem.Kind.INSPECTION:
			c.draw_circle(m + Vector2(0, -22), 24, Palette.CREAM.darkened(0.2))
			c.draw_colored_polygon(PackedVector2Array([m + Vector2(-44, 52), m + Vector2(-30, 6), m + Vector2(30, 6), m + Vector2(44, 52)]), Palette.BURGUNDY)
			c.draw_rect(Rect2(m + Vector2(-32, -52), Vector2(64, 10)), Palette.BG)
			c.draw_circle(m + Vector2(0, -50), 18, Palette.BG)

func play(events: Array[Dictionary]) -> void:
	for e in events:
		if e.type == "bought":
			Audio.stamp()
			Fx.confetti(self, get_global_mouse_position(), 14)
		elif e.type == "rejected":
			Fx.shake(self, 3)
	refresh()

func primary_text() -> String:
	return "Rentrer : Vautrin attend"

func on_primary() -> void:
	request.emit({"type": "next_day"})

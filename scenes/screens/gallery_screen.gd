extends BaseScreen
## Vendredi : la galerie et le vernissage. On accroche ses toiles dans les cadres,
## l'ordre compte. Au vernissage, les cadres se déclenchent de gauche à droite :
## chaque étape joue la note suivante de la gamme et fait rouler le compteur.
## Le total n'est jamais montré avant.

var _picked_uid := -1
var _frames_row: HBoxContainer
var _value_label: Label
var _multi_label: Label
var _total_label: Label
var _playing := false

func build() -> void:
	var s := Game.state
	var v := VBoxContainer.new()
	v.set_anchors_preset(Control.PRESET_FULL_RECT)
	v.add_theme_constant_override("separation", 16)
	add_child(v)
	v.add_child(Palette.heading("Vendredi, le vernissage", 30))
	v.add_child(Palette.label("Clique une toile de ta réserve, puis un cadre. Les cadres se déclenchent de gauche à droite.", 20, Palette.CREAM))
	_frames_row = HBoxContainer.new()
	_frames_row.add_theme_constant_override("separation", 24)
	v.add_child(_frames_row)
	for i in s.gallery.size():
		var uid := s.gallery[i]
		if uid >= 0:
			var card := PaintingCard.new().setup(s.find_lot(uid), false, true)
			card.set_info("Valeur : " + Fx.francs(card.lot.true_value))
			card.clicked.connect(func(_c): request.emit({"type": "unhang", "frame": i}))
			_frames_row.add_child(card)
		else:
			var empty := Button.new()
			empty.text = "Cadre vide"
			empty.custom_minimum_size = PaintingCard.SIZE
			var sb := Palette.gilded_frame()
			sb.bg_color = Color(Palette.BG, 0.75)
			sb.border_color = Palette.GOLD.darkened(0.25)
			empty.add_theme_stylebox_override("normal", sb)
			var sbh := sb.duplicate()
			sbh.border_color = Palette.GOLD.lightened(0.2)
			empty.add_theme_stylebox_override("hover", sbh)
			empty.add_theme_color_override("font_color", Palette.MUTED)
			empty.pressed.connect(func():
				if _picked_uid >= 0:
					request.emit({"type": "hang", "uid": _picked_uid, "frame": i})
					_picked_uid = -1)
			_frames_row.add_child(empty)
	var score := HBoxContainer.new()
	score.add_theme_constant_override("separation", 30)
	v.add_child(score)
	_value_label = Palette.label("", 44, Palette.BLUE.lightened(0.4))
	_multi_label = Palette.label("", 44, Palette.FAKE.lightened(0.2))
	_total_label = Palette.label("", 52, Palette.GOLD)
	score.add_child(_value_label)
	score.add_child(_multi_label)
	score.add_child(_total_label)
	v.add_child(Palette.label("Ta réserve", 20, Palette.GOLD))
	var reserve := HFlowContainer.new()
	reserve.add_theme_constant_override("h_separation", 18)
	v.add_child(reserve)
	for l in s.collection:
		if s.gallery.has(l.uid):
			continue
		var card := PaintingCard.new().setup(l, false, true)
		card.set_info(("FAUX : " if l.is_fake else "Valeur : ") + Fx.francs(l.true_value), Palette.FAKE if l.is_fake else Palette.BG)
		card.selected = l.uid == _picked_uid
		card.clicked.connect(func(c):
			_picked_uid = c.lot.uid
			refresh())
		reserve.add_child(card)

func primary_text() -> String:
	return "Ouvrir les portes"

func primary_enabled() -> bool:
	return not _playing

func on_primary() -> void:
	_playing = true
	buttons_changed.emit()
	request.emit({"type": "vernissage"})

func play(events: Array[Dictionary]) -> void:
	if not events.any(func(e): return e.type == "vernissage_total"):
		refresh()
		return
	var step := 0
	var value := 0.0
	var multi := 1.0
	_value_label.text = Fx.francs(0)
	_multi_label.text = "× 1"
	var cards := _frames_row.get_children()
	var tempo := 0.45
	var debt: int = Economy.due(Game.state, Game.bal)
	for e in events:
		if not e.has("value"):
			continue
		var target = null
		if e.has("frame") and e.frame < cards.size():
			target = cards[e.frame]
		match e.type:
			"painting_scored", "effect", "retrigger", "demand_met", "reputation_bonus":
				if target is PaintingCard:
					Fx.squash(target, 0.08)
				Audio.note(step)
				step += 1
				Fx.roll_label(_value_label, value, e.value, Game.bal.counter_roll_s / speed(), Fx.francs)
				if e.multi != multi:
					_multi_label.text = "× %s" % _fmt_multi(e.multi)
					Fx.squash(_multi_label, 0.2)
				value = e.value
				multi = e.multi
				await wait(tempo)
				tempo = maxf(0.18, tempo * 0.9)   # le tempo accélère
			"vernissage_total":
				await wait(0.3)
				Fx.hitstop(get_tree(), Game.bal.hitstop_ms_big)
				Fx.roll_label(_total_label, 0, e.total, 0.8 / speed(), func(x): return "= " + Fx.francs(x))
				await wait(0.9)
				if e.total >= debt:
					_total_label.add_theme_color_override("font_color", Color("ff8a3d"))
					Fx.shake(self, 8)
					Fx.confetti(self, _total_label.global_position + Vector2(120, 30), 24)
					Audio.fanfare()
				await wait(1.2)
	_playing = false

func _fmt_multi(m: float) -> String:
	return str(snappedf(m, 0.01))

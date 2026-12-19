extends BaseScreen
## Mercredi : les enchères. Un lot à la fois. Le compte à rebours (« une fois, deux
## fois… ») repart à chaque enchère. Quand il tombe à zéro, le marteau tombe.

const COUNTDOWN := 6.0

var _time_left := COUNTDOWN
var _price_label: Label
var _leader_label: Label
var _bar: ProgressBar
var _call_label: Label
var _busy := false
var _frame_node: Control

func build() -> void:
	var s := Game.state
	var lot := s.current_auction_lot()
	if lot == null:
		return
	var h := HBoxContainer.new()
	h.set_anchors_preset(Control.PRESET_FULL_RECT)
	h.add_theme_constant_override("separation", 48)
	add_child(h)
	# La toile, en grand, dans son cadre doré.
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", Palette.gilded_frame())
	frame.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(frame)
	var img := TextureRect.new()
	img.texture = lot.painting.image
	img.custom_minimum_size = Vector2(560, 480)
	img.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	img.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	frame.add_child(img)
	_frame_node = frame
	var info := PanelContainer.new()
	var sb := Palette.panel(Color(Palette.BG, 0.86))
	sb.set_content_margin_all(28)
	sb.border_color = Palette.GOLD
	sb.border_width_left = 4
	info.add_theme_stylebox_override("panel", sb)
	info.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	info.custom_minimum_size.x = 640
	h.add_child(info)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	info.add_child(v)
	v.add_child(Palette.title(lot.painting.title, 34, Palette.CREAM))
	v.add_child(Palette.label("%s, %d  ·  Estimation %s" % [lot.painting.artist.display_name, lot.painting.year, Fx.francs(lot.estimate)], 20, Palette.GOLD))
	v.add_child(Palette.label("Lot %d sur %d" % [s.auction_index + 1, s.auction_queue.size()], 22, Palette.MUTED))
	if not lot.found_defects.is_empty():
		v.add_child(Palette.label("Tes notes : %d défaut(s) trouvé(s)." % lot.found_defects.size(), 20, Palette.FAKE))
	elif not lot.inspected_tools.is_empty():
		v.add_child(Palette.label("Tes notes : rien d'anormal (%d outil(s))." % lot.inspected_tools.size(), 20, Palette.REAL))
	else:
		v.add_child(Palette.label("Tes notes : pas inspecté. Tu paries.", 20, Palette.GOLD))
	_price_label = Palette.title(Fx.francs(s.auction_price), 84, Palette.CREAM)
	v.add_child(_price_label)
	_leader_label = Palette.label(_leader_text(), 26, Palette.GOLD)
	v.add_child(_leader_label)
	var rivals := HBoxContainer.new()
	rivals.add_theme_constant_override("separation", 24)
	v.add_child(rivals)
	for r in s.auction_rivals:
		rivals.add_child(Palette.label("◆ " + Game.db.rivals[r].display_name, 18, Palette.MUTED))
	_bar = ProgressBar.new()
	_bar.max_value = COUNTDOWN
	_bar.show_percentage = false
	_bar.custom_minimum_size = Vector2(600, 14)
	v.add_child(_bar)
	_call_label = Palette.label("", 24, Palette.CREAM)
	v.add_child(_call_label)
	_time_left = COUNTDOWN
	_busy = false

func background_dim() -> float:
	return 0.35

func _process(delta: float) -> void:
	if not active or _bar == null or _busy or not is_instance_valid(_bar):
		return
	_time_left -= delta * speed()
	_bar.value = _time_left
	_call_label.text = "Une fois…" if _time_left < 4 else ""
	if _time_left < 2:
		_call_label.text = "Deux fois…"
	if _time_left <= 0:
		_busy = true
		request.emit({"type": "hammer"})

func _leader_text() -> String:
	var l := Game.state.auction_leader
	if l == &"":
		return "Mise à prix. Personne n'a encore levé la main."
	if l == &"player":
		return "Tu mènes."
	return "%s mène." % Game.db.rivals[l].display_name

func primary_text() -> String:
	var s := Game.state
	if s.auction_leader == &"player":
		return "Tu mènes…"
	var next := s.auction_price if s.auction_leader == &"" else Auction.step(s.auction_price, Game.bal)
	return "Enchérir %s" % Fx.francs(next)

func primary_enabled() -> bool:
	var s := Game.state
	if s.auction_leader == &"player" or _busy:
		return false
	var next := s.auction_price if s.auction_leader == &"" else Auction.step(s.auction_price, Game.bal)
	return next <= s.money

func secondary_text() -> String:
	return "Laisser filer"

func on_primary() -> void:
	request.emit({"type": "bid"})

func on_secondary() -> void:
	if Game.state.auction_leader == &"player":
		_time_left = 0.01   # on laisse le marteau tomber
	else:
		_busy = true
		request.emit({"type": "hammer"})

func play(events: Array[Dictionary]) -> void:
	for e in events:
		match e.type:
			"bid":
				_time_left = COUNTDOWN
				Fx.roll_label(_price_label, _parse(_price_label.text), e.price, Game.bal.counter_roll_s / speed(), Fx.francs)
				if e.who != &"player":
					await wait(0.5)
					Audio.paddle()
					Fx.shake(_price_label, 4)
				_leader_label.text = _leader_text()
				buttons_changed.emit()
			"hammer":
				_busy = true
				_call_label.text = "Adjugé !"
				Audio.hammer()
				Fx.hitstop(get_tree(), Game.bal.hitstop_ms_big)
				Fx.shake(self, 8)
				if e.winner == &"player":
					Fx.confetti(self, _price_label.global_position + Vector2(140, 40), 18)
					if _frame_node: Fx.flash(_frame_node)
				_leader_label.text = "Adjugé à toi pour %s." % Fx.francs(e.price) if e.winner == &"player" \
					else ("Invendu." if e.winner == &"" else "Adjugé à %s pour %s." % [Game.db.rivals[e.winner].display_name, Fx.francs(e.price)])
				await wait(1.2)
			"lot_opened":
				refresh()
				return
			"rejected":
				Fx.shake(self, 2)
	if Game.state.day != RunState.Day.AUCTION:
		return
	buttons_changed.emit()

func _parse(t: String) -> float:
	return float(t.replace(" ", "").replace("F", ""))

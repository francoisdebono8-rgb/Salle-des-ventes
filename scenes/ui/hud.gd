class_name Hud
extends Control
## L'information permanente, portée par des objets de la scène (section 4) :
## le billet de Vautrin épinglé (traite + trait d'encre qui se remplit avec l'argent),
## une pièce et l'argent en poche, 8 points pour les semaines, et la réputation en 3 cachets.

var note: PaperNote
var debt_label: Label
var money_label: Label
var week_dots: WeekDots
var rep: Label
var book_btn: Button
var _money := 0
var _debt := 0

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_preset(Control.PRESET_FULL_RECT)
	note = PaperNote.new()
	note.position = Vector2(44, 30)
	note.size = Vector2(340, 132)
	note.rotation_degrees = -3
	note.seal = "V"
	add_child(note)
	var cap := UI.text("Traite de Vautrin, dimanche", 18, UI.INK, "hand", false)
	cap.position = Vector2(24, 18)
	note.add_child(cap)
	debt_label = UI.text("0 F", 56, UI.INK, "display", false)
	debt_label.position = Vector2(22, 40)
	note.add_child(debt_label)
	var coin := Coin.new()
	coin.position = Vector2(56, 196)
	add_child(coin)
	money_label = UI.text("0 F", 44, UI.GOLD_LIGHT, "display")
	money_label.position = Vector2(84, 170)
	add_child(money_label)
	week_dots = WeekDots.new()
	week_dots.position = Vector2(52, 238)
	add_child(week_dots)
	rep = UI.text("", 18, UI.MUTED, "hand")
	rep.position = Vector2(48, 262)
	add_child(rep)
	# La collection, toujours à portée : un clic (ou C) ouvre le carnet des toiles.
	book_btn = UI.pill("", "quiet", 18)
	book_btn.custom_minimum_size = Vector2(0, 44)
	book_btn.position = Vector2(40, 296)
	book_btn.tooltip_text = "Ta collection (C)"
	book_btn.pressed.connect(func(): if get_parent().has_method("open_collection"): get_parent().open_collection())
	add_child(book_btn)

func refresh(s: RunState, animate := true) -> void:
	if s == null:
		return
	if s.debt != _debt:
		debt_label.text = UI.francs(s.debt)
		if animate: Juice.bump(debt_label)
		_debt = s.debt
	if s.money != _money:
		var from := _money
		_money = s.money
		if animate:
			Fx.roll_label(money_label, from, s.money, 0.45, func(v): return UI.francs(v))
			Juice.bump(money_label, 1.08)
		else:
			money_label.text = UI.francs(s.money)
	note.ink = clampf(float(s.money) / maxf(1.0, s.debt), 0.0, 1.0)
	week_dots.week = s.week
	week_dots.weeks = Game.bal.weeks
	week_dots.grand = Game.bal.grand_sale_weeks
	week_dots.queue_redraw()
	rep.text = "Réputation " + "●".repeat(maxi(0, s.reputation)) + "○".repeat(maxi(0, s.rep_max - s.reputation))
	var n := s.collection.size()
	book_btn.text = "Ta collection · %d toile%s" % [n, "s" if n > 1 else ""]
	book_btn.reset_size()

## Le tampon « Payé » (vert) ou « Saisie » (rouge) sur le billet.
func stamp_note(word: String, color: Color) -> void:
	note.stamp(word, color)

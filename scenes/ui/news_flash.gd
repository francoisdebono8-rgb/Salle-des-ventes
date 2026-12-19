class_name NewsFlash
extends Control
## La une de L'Écho des Ventes qui arrive en tournoyant, comme dans les films de 1958.
## Elle annonce l'événement de la semaine (ou la Grande Vente). Un clic la renvoie.

signal dismissed

var headline := ""
var body := ""
var week := 1
var _paper: PaperNote
var _done := false


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	size = Vector2(1920, 1080)
	mouse_filter = Control.MOUSE_FILTER_STOP
	var veil := ColorRect.new()
	veil.color = Color(0, 0, 0, 0.55)
	veil.size = Vector2(1920, 1080)
	veil.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(veil)
	_paper = PaperNote.new()
	_paper.size = Vector2(900, 560)
	_paper.position = Vector2(960 - 450, 540 - 300)
	add_child(_paper)
	_paper.pivot_offset = _paper.size / 2
	var mast := UI.text("L'Écho des Ventes", 64, UI.INK, "display", false)
	mast.position = Vector2(450 - 270, 26)
	_paper.add_child(mast)
	var date := UI.text("Lundi · semaine %d · édition du matin · 20 centimes" % week, 18, Color("6a4a30"), "hand", false)
	date.position = Vector2(60, 112)
	_paper.add_child(date)
	var rule := ColorRect.new()
	rule.color = UI.INK
	rule.position = Vector2(50, 142)
	rule.size = Vector2(800, 3)
	rule.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_paper.add_child(rule)
	var h := UI.wrap(UI.text(headline, 54, UI.INK, "display", false), 800)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.position = Vector2(50, 166)
	_paper.add_child(h)
	var b := UI.wrap(UI.text(body, 26, UI.INK, "body", false), 760)
	b.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.position = Vector2(70, 360)
	_paper.add_child(b)
	var hint := UI.text("Clique pour aller à l'exposition", 20, Color("6a4a30"), "hand", false)
	hint.position = Vector2(450 - 170, 500)
	_paper.add_child(hint)
	# Le journal tournoie depuis le fond de l'écran, puis claque sur la table.
	_paper.scale = Vector2(0.05, 0.05)
	_paper.rotation = -TAU * 2.0
	var reduce: bool = Juice.setting("reduce_motion", false)
	var t := 0.25 if reduce else 0.9
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(_paper, "scale", Vector2.ONE, t)
	tw.tween_property(_paper, "rotation", deg_to_rad(-3.0), t)
	await tw.finished
	if not is_inside_tree(): return
	Juice.feedback(Juice.SMALL, _paper.global_position + _paper.size / 2, self, "stamp")


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed:
		close()
	elif e is InputEventKey and e.pressed and e.keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE]:
		close()


func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventKey and e.pressed and e.keycode in [KEY_SPACE, KEY_ENTER]:
		close()
		get_viewport().set_input_as_handled()


func close() -> void:
	if _done: return
	_done = true
	Audio.whisper()
	var tw := create_tween().set_parallel(true).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN)
	tw.tween_property(_paper, "position:y", -700.0, 0.35)
	tw.tween_property(_paper, "rotation", deg_to_rad(12.0), 0.35)
	tw.tween_property(self, "modulate:a", 0.0, 0.35)
	await tw.finished
	dismissed.emit()
	queue_free()

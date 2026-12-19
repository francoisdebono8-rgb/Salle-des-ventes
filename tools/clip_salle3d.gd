extends SceneTree
## Petite scène filmée de la salle 3D : deux rivaux se disputent un Monet, adjugé.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . --resolution 1920x1080 \
##     --write-movie /tmp/salle3d.avi --fixed-fps 30 -s tools/clip_salle3d.gd

var s: SalleVente3D
var price := 9000

func _initialize() -> void:
	_run.call_deferred()

func _wait(t: float) -> void:
	await create_timer(t).timeout

func _bid(id: String) -> void:
	for k in s.rivals:
		s.rivals[k].raise_paddle(k == id)
	s.all_look(s.rival_x(id))
	price += 600
	s.set_price("%s F" % _fr(price))

func _fr(v: int) -> String:
	var t := str(v)
	return t.substr(0, t.length() - 3) + " " + t.substr(t.length() - 3)

func _run() -> void:
	root.size = Vector2i(1920, 1080)
	s = SalleVente3D.new()
	root.add_child(s)
	await process_frame
	s.set_lot(load("res://assets/paintings/monet_pie.jpg"))
	s.set_price("9 000 F")
	await _wait(1.2)
	for i in 3:
		await _bid("baronne")
		await _wait(0.9)
		await _bid("americain")
		await _wait(0.9)
	s.rivals["baronne"].drop_out()
	s.rivals["baronne"].nerve = 0.0
	await _wait(0.8)
	s.gesture(1)
	await _wait(1.0)
	s.gesture(2)
	await _wait(1.0)
	s.strike()
	await _wait(2.2)
	quit()

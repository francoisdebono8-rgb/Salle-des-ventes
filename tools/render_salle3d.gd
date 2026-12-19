extends SceneTree
## Rendu de contrôle de la salle des ventes 3D.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . -s tools/render_salle3d.gd -- /tmp/salle3d.png

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := "/tmp/salle3d.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	root.size = Vector2i(1920, 1080)
	var s := SalleVente3D.new()
	root.add_child(s)
	await process_frame
	s.set_lot(load("res://assets/paintings/monet_pie.jpg"), "Lot 3 · Monet, La Pie")
	s.set_price("12 400 F")
	s.rivals["baronne"].raise_paddle()
	s.all_look(s.rival_x("baronne"))
	for i in 90:
		await process_frame
	var img := root.get_texture().get_image()
	img.save_png(out)
	print("rendu : ", out)
	s.zoom_painting(true)
	for i in 120:
		await process_frame
	root.get_texture().get_image().save_png(out.replace(".png", "_zoom.png"))
	quit()

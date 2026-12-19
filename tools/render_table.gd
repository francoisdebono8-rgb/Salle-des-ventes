extends SceneTree
## Rendu de contrôle de la table de restauration (avec une toile à moitié nettoyée).
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . -s tools/render_table.gd -- /tmp/table.png

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := "/tmp/table.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	root.size = Vector2i(1920, 1080)
	var game: Node = root.get_node("Game")
	game.new_atelier(5)
	var ui := Control.new()
	ui.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(ui)
	var t: Node = load("res://scenes/places/grenier/resto_table3d.gd").new()
	ui.add_child(t)
	await process_frame
	var lot: Dictionary = game.astate.etal[0].duplicate(true)
	lot.tier = 2
	lot.pid = "monet_pie"
	lot.dirt = 3
	var sc: Control = load("res://scenes/places/grenier/scrub_canvas.gd").new()
	ui.add_child(sc)
	var tex: Texture2D = load("res://scenes/places/grenier/croute_art.gd").texture_for(lot)
	sc.setup(lot, tex, Vector2(900, 620), 0.06, Vector2i(20, 16), 0.5)
	sc.position = Vector2(860, 520) - sc.size / 2
	t.bed_fit(Rect2(sc.position, sc.size))
	await process_frame
	var r: Rect2 = sc.canvas_rect()
	for row in 6:
		for k in 30:
			sc._stroke(Vector2(r.position.x + r.size.x * (0.05 + 0.5 * k / 29.0), r.position.y + r.size.y * (0.1 + 0.08 * row)), 10.0)
		sc._last = Vector2(-1, -1)
	t.lift_tool("eponge", true)
	for i in 60:
		await process_frame
	root.get_texture().get_image().save_png(out)
	print("rendu : ", out)
	quit()

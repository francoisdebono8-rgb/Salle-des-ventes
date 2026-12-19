extends SceneTree
## Rendu de contrôle du grenier 3D.
## xvfb-run -a -s "-screen 0 1920x1080x24" godot --path . -s tools/render_grenier.gd -- /tmp/grenier.png

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var out := "/tmp/grenier.png"
	var args := OS.get_cmdline_user_args()
	if args.size() > 0: out = args[0]
	root.size = Vector2i(1920, 1080)
	var game: Node = root.get_node("Game")
	game.new_atelier(5)
	var g: Node = load("res://scenes/places/grenier/grenier3d.gd").new()
	root.add_child(g)
	await process_frame
	g.set_etal(game.astate.etal)
	g.set_wall(["vangogh_nuit", "monet_pie"])
	g.set_crate([{"tier": 1, "pid": "", "minor": "Boudin", "val": 500, "frame": "bois", "art_seed": 4, "landscape": true}])
	g.set_clock(0.4)
	g.easel_fit(Rect2(760, 250, 400, 320))
	for i in 60:
		await process_frame
	root.get_texture().get_image().save_png(out)
	print("rendu : ", out)
	quit()

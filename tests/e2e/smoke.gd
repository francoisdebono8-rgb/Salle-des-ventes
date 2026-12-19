extends SceneTree
## Parcours de bout en bout : lance la vraie scène et joue 2 semaines comme un joueur
## (lampe sur un faux, palette maintenue, accrochage, Vautrin, Café).
## godot --headless --path . -s tests/e2e/smoke.gd
## xvfb-run godot --path . -s tests/e2e/smoke.gd -- /tmp/shots   (avec captures)

var main: Control
var game: Node
var shots := ""
var n_shot := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	shots = args[0] if args.size() > 0 else ""
	game = root.get_node("Game")
	game.seen_intro = shots == ""   # en mode capture, on filme aussi l'héritage
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	if shots != "":
		await create_timer(3.5).timeout
		await _shot("heritage")
		await _until(func(): return main.view.get_child_count() > 3, 15.0)
		await create_timer(1.0).timeout
	await _shot("titre")
	main.start_new_run(1234)
	if shots == "":
		Engine.time_scale = 4.0
	var weeks := 0
	var steps := 0
	while steps < 60 and weeks < 2:
		steps += 1
		await _until(func(): return not main.busy, 10.0)
		var v = main.view
		print("  temps : ", main.view_name, " · semaine ", game.state.week, " · argent ", game.state.money)
		match main.view_name:
			"expo":
				await create_timer(0.6).timeout
				if v.news:
					await create_timer(1.2).timeout
					await _shot("une_echo")
					v.news.close()
					await create_timer(0.5).timeout
				if game.state.week == 2 and shots != "":
					main.open_collection()
					await create_timer(0.8).timeout
					await _shot("collection")
					main.popups.get_node("Book")._close()
					await create_timer(0.4).timeout
				var fake := -1
				for i in game.state.lots.size():
					if game.state.lots[i].fake and not game.state.lots[i].defects.is_empty():
						fake = i
						break
				if fake >= 0:
					v._show(fake)
					var d: Dictionary = game.state.lots[fake].defects[0]
					if game.rules.tool_allowed(game.state, d.tool):
						v._pick_tool(d.tool)
						v.mat.set_shader_parameter("lens", Vector2(d.x, d.y))
						v.mat.set_shader_parameter("lens_on", true)
						await create_timer(0.3).timeout
						await _shot("expo_lampe")
						game.dispatch({"type": "probe", "lot": fake, "tool": d.tool, "x": d.x, "y": d.y})
						await create_timer(2.0).timeout
				await _shot("expo_faux")
				v._close()
				await _until(func(): return main.view_name != "expo", 10.0)
			"vente":
				await create_timer(0.5).timeout
				var lots: int = game.state.lots.size()
				for k in lots:
					var idx: int = game.state.sale_index
					if game.state.phase != "vente": break
					if not game.state.current_lot().marked and game.state.money > game.state.sale.price * 2:
						v.paddle.lift_paddle()
					await create_timer(1.8).timeout
					if k == 0: await _shot("vente_palette")
					await _until(func(): return game.state.sale_index != idx or game.state.phase != "vente", 40.0)
					if v.paddle.up: v.paddle.release()
					if k == 0: await _shot("vente_adjuge")
				await _until(func(): return main.view_name != "vente", 20.0)
			"vernissage":
				await create_timer(0.8).timeout
				await _shot("vernissage_mur")
				v._open_doors()
				await _until(func(): return not v._playing, 30.0)
				await create_timer(0.6).timeout
				await _shot("vernissage_recette")
				main.advance()
			"dimanche":
				await create_timer(3.0).timeout
				await _shot("vautrin")
				main.advance()
			"cafe":
				await create_timer(0.8).timeout
				await _shot("cafe")
				for id in game.state.cafe_offer.duplicate():
					if game.state.money > game.rules.relation(id).price:
						game.dispatch({"type": "recruit", "id": id})
						break
				await create_timer(0.5).timeout
				weeks += 1
				game.dispatch({"type": "leave_cafe"})
				await _until(func(): return main.view_name == "expo", 10.0)
			"fin":
				await create_timer(1.0).timeout
				await _shot("fin")
				break
	Engine.time_scale = 1.0
	print("Parcours terminé : semaine %d, phase %s, argent %d." % [game.state.week, game.state.phase, game.state.money])
	quit(0)

func _until(cond: Callable, timeout_s: float) -> void:
	var t := 0.0
	while not cond.call() and t < timeout_s:
		await process_frame
		t += 1.0 / 60.0
	if t >= timeout_s:
		printerr("Délai dépassé (", main.view_name, ")")

func _shot(name: String) -> void:
	if shots == "":
		return
	await process_frame
	await process_frame
	DirAccess.make_dir_recursive_absolute(shots)
	n_shot += 1
	var img := root.get_viewport().get_texture().get_image()
	img.save_png("%s/%02d_%s.png" % [shots, n_shot, name])

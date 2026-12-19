extends SceneTree
## Parcours de bout en bout : lance la vraie scène, joue une semaine en appuyant sur
## les vrais boutons, et vérifie que chaque jour s'affiche sans erreur.
## godot --headless --path . -s tests/e2e/smoke.gd

var main: Control

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	var game = root.get_node("Game")
	game.speed = 4.0
	root.get_node("Events").game_event.connect(func(e): if e.type in ["bid", "hammer", "lot_opened", "rejected"]: print("  ", e))
	var args := OS.get_cmdline_user_args()
	var shots := args[0] if args.size() > 0 else ""
	if shots != "":
		await create_timer(0.5).timeout
		await _shot(shots, "0_titre")
	game.new_run(1234)
	if shots != "":
		game.state.money = 40000   # mode capture : assez d'argent pour remplir la galerie
	await main._close_title()
	var seen := {}
	var steps := 0
	while steps < 200:
		steps += 1
		var day: int = game.state.day
		if shots != "" and not seen.has(day):
			await create_timer(1.5).timeout
			await _shot(shots, "%d_%s" % [day + 1, RunState.DAY_NAMES[day]])
		seen[day] = true
		if day == RunState.Day.SUNDAY and seen.size() >= 6:
			break
		match day:
			RunState.Day.CATALOGUE:
				for l in game.state.lots.slice(0, 2):
					await main._on_request({"type": "toggle_lot", "uid": l.uid})
				await _press(main._blue)
			RunState.Day.INSPECTION:
				for l in game.state.selected_lots():
					await main._on_request({"type": "inspect", "uid": l.uid, "tool": "loupe"})
					await main._on_request({"type": "inspect", "uid": l.uid, "tool": "uv"})
				await _press(main._blue)
			RunState.Day.AUCTION:
				var st = game.state
				if st.auction_leader != &"player" and st.money >= Auction.step(st.auction_price, game.bal):
					await main._on_request({"type": "bid"})
				await create_timer(0.05).timeout
			RunState.Day.GALLERY:
				var i := 0
				for l in game.state.collection:
					if i < game.state.frames:
						await main._on_request({"type": "hang", "uid": l.uid, "frame": i})
						i += 1
				await _press(main._blue)
			_:
				await _press(main._blue)
		await create_timer(0.2).timeout
	var ok := seen.size() >= 6
	print("Jours affichés : ", seen.keys().map(func(d): return RunState.DAY_NAMES[d]))
	print("Argent : %d · Collection : %d · Semaine : %d" % [game.state.money, game.state.collection.size(), game.state.week])
	print("SMOKE " + ("OK" if ok else "ÉCHEC"))
	quit(0 if ok else 1)

func _shot(dir: String, name: String) -> void:
	await process_frame
	var img := root.get_viewport().get_texture().get_image()
	if img:
		img.save_png(dir.path_join(name + ".png"))

func _press(b: Button) -> void:
	if b.visible and not b.disabled:
		b.pressed.emit()
	while main._busy:
		await process_frame
	await create_timer(1.2).timeout

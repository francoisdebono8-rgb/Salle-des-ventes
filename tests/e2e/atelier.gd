extends SceneTree
## Parcours de bout en bout de l'atelier : acheter des lots, les frotter, choisir
## (brocanteur, caisse, mur), puis tenir le marteau à la vente du samedi.
## godot --headless --path . -s tests/e2e/atelier.gd
## xvfb-run godot --path . -s tests/e2e/atelier.gd -- /tmp/shots   (avec captures)

var main: Control
var game: Node
var shots := ""
var n_shot := 0
var fails := 0

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	shots = args[0] if args.size() > 0 else ""
	game = root.get_node("Game")
	game.seen_intro = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main.start_atelier(42)
	await _until(func(): return main.view_name == "atelier" and not main.busy, 10.0)
	await create_timer(1.2).timeout
	await _shot("grenier")
	var v = main.view
	for round_i in 3:
		v = main.view
		var i := 0
		v._buy(i)
		await create_timer(1.0).timeout
		_check(not game.astate.easel.is_empty(), "un lot est sur le chevalet")
		if round_i == 0: await _shot("chevalet")
		# On frotte comme un joueur : en zigzag sur la toile.
		var sc = v.scrub
		var r: Rect2 = sc.canvas_rect()
		var rows := 9
		for pass_i in 6:
			for row in rows:
				var y := r.position.y + r.size.y * (row + 0.5) / rows
				for k in 12:
					var x := r.position.x + r.size.x * (k / 11.0 if row % 2 == 0 else 1.0 - k / 11.0)
					sc._stroke(Vector2(x, y), 20.0)
					if game.astate.easel.get("revealed", false): break
				if game.astate.easel.get("revealed", false): break
				if round_i == 0 and pass_i == 0 and row == 4:
					await _shot("frotte")
			sc._last = Vector2(-1, -1)
			if game.astate.easel.get("revealed", false): break
		_check(game.astate.easel.get("revealed", false), "la toile est révélée")
		await create_timer(1.0).timeout
		if v._cine:
			await _shot("chef_d_oeuvre")
			v._cine.close()
			await create_timer(1.0).timeout
		await _shot("verdict_%d" % round_i)
		var to := "crate"
		if game.atelier.can_hang(game.astate): to = "wall"
		game.adispatch({"type": "place", "to": to})
		await create_timer(1.0).timeout
	await _shot("apres_choix")
	if game.astate.crate.is_empty():
		game.astate.crate.append({"tier": 1, "pid": "", "minor": "Jongkind", "val": 400, "frame": "dore", "art_seed": 7, "landscape": true, "dmg": 0})
	v._open_sale()
	await _until(func(): return main.view_name == "encheres" and not main.busy, 10.0)
	await create_timer(3.5).timeout
	await _shot("vente_ouverte")
	var e = main.view
	var lots := 0
	var bids := 0
	var n_going := 0
	var t := 0.0
	while main.view_name == "encheres" and t < 90.0:
		await create_timer(0.25).timeout
		t += 0.25
		if e._running:
			var trembling := false
			for b in game.astate.sale.get("bidders", []):
				if b.trembling and not b.out: trembling = true
			if trembling:
				await _shot("hesite_%d" % lots)
				e._hammer()
				lots += 1
				await create_timer(0.5).timeout
				await _shot("adjuge_%d" % lots)
		if e._buying:
			var sale: Dictionary = game.astate.sale
			if sale.bi == 0 and sale.leader == "pote" and sale.count == 1 and bids < 4:
				bids += 1
				game.astate.money = maxi(game.astate.money, 5000)
				e._bid()
				await create_timer(0.3).timeout
				await _shot("achat_palette_%d" % bids)
			if sale.count == 2 and n_going < 2:
				n_going += 1
				await _shot("deux_fois_%d" % n_going)
		if game.astate.sale.is_empty() and e.hammer_btn and not e.hammer_btn.visible:
			break
	await create_timer(1.0).timeout
	await _shot("fin_vente")
	_check(game.astate.sale.is_empty(), "la vente est finie")
	_check(bids > 0, "on a levé sa palette pour acheter")
	print("Argent final : ", game.astate.money, " · lots adjugés : ", lots)
	main.open("atelier")
	await _until(func(): return main.view_name == "atelier" and not main.busy, 10.0)
	await create_timer(1.5).timeout
	await _shot("retour_grenier")
	print("ÉCHECS : ", fails)
	quit(1 if fails > 0 else 0)

func _check(ok: bool, what: String) -> void:
	print(("  ok  " if ok else "  ÉCHEC  "), what)
	if not ok: fails += 1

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
	img.save_jpg("%s/%02d_%s.jpg" % [shots, n_shot, name], 0.85)

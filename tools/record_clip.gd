extends SceneTree
## Tourne un clip de démonstration, image par image (Movie Maker de Godot).
## xvfb-run godot --path . --write-movie /tmp/clip1.avi --fixed-fps 30 -s tools/record_clip.gd -- 1
## 1 : vrai ou faux (la lampe UV) · 2 : la cigarette (l'enchère) · 3 : le vernissage (le combo)

var main: Control
var game: Node

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var which := int(OS.get_cmdline_user_args()[0]) if OS.get_cmdline_user_args().size() > 0 else 1
	game = root.get_node("Game")
	game.seen_intro = true
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _wait(0.2)
	match which:
		1: await _clip_fake()
		2: await _clip_sale()
		3: await _clip_vernissage()
	quit(0)

func _wait(t: float) -> void:
	await create_timer(t).timeout

func _seed_with(pred: Callable) -> int:
	for sd in 5000:
		var s: RunState = game.rules.new_run(sd)
		if pred.call(s): return sd
	return 1

## Clip 1 : on promène la lampe sur un chef-d'œuvre… la tache noire apparaît. FAUX.
func _clip_fake() -> void:
	var sd := _seed_with(func(s):
		var l: Dictionary = s.lots[0]
		return l.fake and l.defects.size() == 1 and l.defects[0].kind == "retouche" and l.estimate >= 6500)
	game.new_run(sd)
	main.open("expo", false)
	await _wait(0.3)
	var v = main.view
	v._pick_tool("uv")
	var d: Dictionary = game.state.lots[0].defects[0]
	v.mat.set_shader_parameter("lens_on", true)
	# Promenade : un grand S sur la toile, qui finit sur la tache.
	var path := [Vector2(0.2, 0.25), Vector2(0.75, 0.3), Vector2(0.3, 0.55), Vector2(0.8, 0.75), Vector2(d.x + 0.12, d.y + 0.1), Vector2(d.x, d.y)]
	var pos: Vector2 = path[0]
	for target in path:
		var t := 0.0
		var from := pos
		while t < 1.0:
			t += 1.0 / 30.0 / 0.9
			pos = from.lerp(target, ease(minf(t, 1.0), -2.0))
			v.mat.set_shader_parameter("lens", pos)
			game.state.expo_time = 25.0
			await process_frame
	await _wait(0.8)
	game.dispatch({"type": "probe", "lot": 0, "tool": "uv", "x": d.x, "y": d.y})
	await _wait(3.5)

## Clip 2 : la palette levée, les cigarettes se consument, les rivaux lâchent. Adjugé.
func _clip_sale() -> void:
	var sd := _seed_with(func(s):
		var l: Dictionary = s.lots[0]
		return not l.fake and l.estimate >= 7500)
	game.new_run(sd)
	game.state.money = 30000
	game.dispatch({"type": "end_expo"})
	var sale: Dictionary = game.state.sale
	var lims := [sale.opening + sale.step * 9, sale.opening + sale.step * 17, sale.opening + sale.step * 13]
	for i in sale.rivals.size():
		sale.rivals[i].limit = lims[i]
		sale.rivals[i]["in"] = true
		sale.rivals[i].noise = 0.0
	main.open("vente", false)
	await _wait(1.2)
	main.view.paddle.lift_paddle()
	while game.state.sale_index == 0:
		await process_frame
	await _wait(3.2)

## Clip 3 : cinq toiles au mur, les combinaisons s'empilent, la recette explose.
func _clip_vernissage() -> void:
	game.new_run(7)
	var s: RunState = game.state
	s.collection = [
		{"pid": "vangogh_nuit", "fake": false, "known": false},
		{"pid": "vangogh_autoportrait", "fake": false, "known": false},
		{"pid": "monet_impression", "fake": false, "known": false},
		{"pid": "monet_ombrelle", "fake": false, "known": false},
		{"pid": "vangogh_terrasse", "fake": false, "known": false},
	]
	s.relations = ["critique", "comtesse"]
	s.theme = "bleu"
	s.phase = "vernissage"
	s.week = 8
	s.money = 2400
	s.debt = game.bal.debt_for_week(8)
	main.hud.refresh(s, false)
	main.open("vernissage", false)
	await _wait(1.6)
	main.view._open_doors()
	while main.view._playing:
		await process_frame
	await _wait(2.5)

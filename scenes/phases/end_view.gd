extends PhaseView
## Fin de partie : la une de L'Écho des Ventes (image partageable).

func light() -> Array:
	return [Vector2(0.5, 0.5), Vector2(0.6, 0.8), 0.9]

func enter() -> void:
	var st := s()
	var paper := PaperNote.new()
	paper.size = Vector2(1000, 760)
	paper.rotation_degrees = -2
	put(paper, Vector2(460, 120))
	var mast := UI.text("L'Écho des Ventes", 74, UI.INK, "display", false)
	mast.position = Vector2(500 - 310, 30)
	paper.add_child(mast)
	var date := UI.text("Paris, dimanche %d · semaine %d sur %d · prix : 20 centimes" % [5 + st.week * 7 % 24, st.week, Game.bal.weeks], 18, Color("6a4a30"), "hand", false)
	date.position = Vector2(60, 130)
	paper.add_child(date)
	var head := ""
	var sub := ""
	match st.outcome:
		"gagne":
			head = "LA GALERIE EST SAUVÉE"
			sub = "Le neveu de la rue de Seine rembourse Vautrin jusqu'au dernier franc."
		"saisie":
			head = "SAISIE RUE DE SEINE"
			sub = "Il manquait %s. Vautrin a fait changer les serrures dès l'aube." % UI.francs(st.missing)
		_:
			head = "SCANDALE AU VERNISSAGE"
			sub = "Des faux accrochés aux cimaises : le Tout-Paris tourne le dos à la galerie."
	var h := UI.wrap(UI.text(head, 66, UI.INK, "display", false), 880)
	h.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	h.position = Vector2(60, 170)
	paper.add_child(h)
	var s2 := UI.wrap(UI.text(sub, 26, UI.INK, "body", false), 860)
	s2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	s2.position = Vector2(70, 270)
	paper.add_child(s2)
	var stats := "Semaines tenues : %d\nFaux démasqués : %d\nToiles achetées : %d\nMeilleure recette : %s\nRivaux plumés : %d" % [
		st.week - (0 if st.outcome == "gagne" else 1), st.stats.fakes_found, st.stats.bought,
		UI.francs(st.stats.best_receipt), st.stats.bluffs]
	var sl := UI.text(stats, 24, UI.INK, "hand", false)
	sl.position = Vector2(90, 380)
	paper.add_child(sl)
	if not st.collection.is_empty():
		var p := Game.db.painting(StringName(st.collection[0].pid))
		var f := UI.framed(p.image, FramedPainting.fit(p.image, Vector2(300, 300), 10), 10)
		f.position = Vector2(600, 380)
		paper.add_child(f)
	Juice.enter(paper, Vector2(0, 60), 0.6)
	Game.delete_save()
	var again := UI.pill("Nouvelle partie", "primary", 26)
	again.pressed.connect(func(): main.start_new_run())
	put(again, Vector2(60, 970))
	var title := UI.pill("Écran titre", "quiet", 21)
	title.pressed.connect(func(): main.open("title"))
	put(title, Vector2(370, 976))
	# Ce qui reste de la partie : les carnets de l'oncle.
	var gain := UI.text("+%d carnets pour l'atelier de l'oncle" % Game.last_gain, 34, UI.GOLD_LIGHT, "display")
	put(gain, Vector2(1180, 900))
	Juice.enter(gain, Vector2(0, 30), 0.5, 0.8)
	var at := UI.pill("L'atelier de l'oncle (%d carnets)" % Game.profile.carnets, "quiet", 21)
	at.pressed.connect(func(): main.open_atelier())
	put(at, Vector2(1180, 976))
	if st.outcome == "gagne":
		Audio.fanfare()

extends SceneTree
## Génère le contenu de TEST (peintres, toiles, faussaires, rivaux) en fichiers .tres.
## Contenu provisoire, à remplacer par le vrai contenu et les images IA.
## Lancer : godot --headless --path . -s tools/make_test_content.gd

const ARTISTS := [
	["vasseur", "Mireille Vasseur", "fauvisme", "1905-1920", 4000, ["rouge", "vert"], ["paysage", "nu"]],
	["delorme", "Augustin Delorme", "impressionnisme", "1875-1900", 6000, ["bleu", "ocre"], ["marine", "paysage"]],
	["kessler", "Otto Kessler", "expressionnisme", "1910-1930", 3500, ["noir", "rouge"], ["portrait", "scene"]],
	["marchetti", "Lia Marchetti", "cubisme", "1910-1925", 5000, ["ocre", "noir"], ["nature_morte", "portrait"]],
	["roussel", "Henri Roussel", "naif", "1890-1910", 2500, ["vert", "bleu"], ["scene", "paysage"]],
	["aubert", "Camille Aubert", "symbolisme", "1885-1905", 3000, ["bleu", "noir"], ["portrait", "nu"]],
]

const TITLES := {
	"marine": ["Port au crépuscule", "Barques à Étretat", "La jetée sous l'orage", "Voiles rouges"],
	"paysage": ["Oliviers à midi", "Le chemin creux", "Collines en été", "Bord de Seine"],
	"portrait": ["La femme au chapeau vert", "Le joueur d'échecs", "Portrait de Lucie", "L'homme au foulard"],
	"nature_morte": ["Citrons et carafe", "La table du café", "Guitare et journal", "Pommes sur nappe"],
	"nu": ["Baigneuse", "Odalisque bleue", "Nu au miroir"],
	"scene": ["Bal du dimanche", "Le cirque", "Marché aux fleurs", "La noce"],
}

func _init() -> void:
	for d in ["artists", "paintings", "forgeries", "rivals"]:
		DirAccess.make_dir_recursive_absolute("res://data/" + d)
	var artists := {}
	for a in ARTISTS:
		var ad := ArtistData.new()
		ad.id = a[0]; ad.display_name = a[1]; ad.movement = a[2]; ad.era = a[3]
		ad.base_rating = a[4]
		ad.palette.assign(a[5].map(func(x): return StringName(x)))
		ad.subjects.assign(a[6].map(func(x): return StringName(x)))
		ad.style_prompt = "%s painting, %s, oil on canvas, museum lighting" % [a[2], a[3]]
		_save(ad, "res://data/artists/%s.tres" % a[0])
		artists[a[0]] = load("res://data/artists/%s.tres" % a[0])
	var n := 0
	for a in ARTISTS:
		var ad: ArtistData = artists[a[0]]
		for subject in a[6]:
			for color in a[5]:
				n += 1
				var p := PaintingData.new()
				p.id = StringName("%s_%02d" % [a[0], n])
				var titles: Array = TITLES[subject]
				p.title = titles[n % titles.size()]
				p.artist = ad
				p.year = 1880 + (n * 7) % 50
				p.subject = subject
				p.color = color
				p.size = [&"petit", &"moyen", &"grand"][n % 3]
				p.base_value = int(ad.base_rating * [0.6, 0.9, 1.3][n % 3])
				p.tier = 1
				p.effects.assign(_effects_for(n, a[2]))
				_save(p, "res://data/paintings/%s.tres" % p.id)
	var forgers := [
		["apprenti", "L'apprenti de Montmartre", 1, 2, 3, 1],
		["copiste", "Le copiste du Louvre", 3, 1, 2, 1],
		["corbeau", "Le Corbeau", 5, 1, 1, 1],
	]
	for f in forgers:
		var fp := ForgeryProfile.new()
		fp.id = f[0]; fp.display_name = f[1]; fp.quality = f[2]
		fp.min_defects = f[3]; fp.max_defects = f[4]; fp.min_tier = f[5]
		if f[0] == "corbeau":
			fp.defect_pool.assign([&"dessin_dessous", &"pigment"])
		_save(fp, "res://data/forgeries/%s.tres" % f[0])
	var rivals := [
		["baronne", "La Baronne d'Aubrac", RivalData.Style.OBSTINE, 20000, 0.6, ["portrait", "symbolisme"], 0.3],
		["americain", "Mr. Whitcomb", RivalData.Style.BLUFFEUR, 30000, 0.55, ["fauvisme", "impressionnisme"], 0.2],
		["marchand", "Maître Lagarde", RivalData.Style.PRUDENT, 15000, 0.5, ["nature_morte"], 0.7],
		["jeune", "Le jeune Ferrand", RivalData.Style.BLUFFEUR, 8000, 0.65, ["cubisme", "expressionnisme"], 0.2],
	]
	for r in rivals:
		var rd := RivalData.new()
		rd.id = r[0]; rd.display_name = r[1]; rd.style = r[2]; rd.budget = r[3]
		rd.max_ratio = r[4]
		rd.favourite_tags.assign(r[5].map(func(x): return StringName(x)))
		rd.eye = r[6]
		_save(rd, "res://data/rivals/%s.tres" % r[0])
	_save(Balance.new(), "res://data/balance.tres")
	print("Contenu de test généré : %d toiles." % n)
	quit()

func _effects_for(n: int, movement: String) -> Array[GalleryEffect]:
	var out: Array[GalleryEffect] = []
	var e := GalleryEffect.new()
	match n % 6:
		0:
			e.label = "Même mouvement à côté : +1 Multi"
			e.op = GalleryEffect.Op.ADD_MULTI; e.amount = 1.0
			e.when = GalleryEffect.When.NEIGHBOUR_SHARES_TAG; e.tag = &"movement"
		1:
			e.label = "Même sujet à côté : ×1,5"
			e.op = GalleryEffect.Op.MUL_MULTI; e.amount = 1.5
			e.when = GalleryEffect.When.NEIGHBOUR_SHARES_TAG; e.tag = &"subject"
		2:
			e.label = "En vitrine (à gauche) : +1 500 F"
			e.op = GalleryEffect.Op.ADD_VALUE; e.amount = 1500
			e.when = GalleryEffect.When.IS_LEFTMOST
		3:
			e.label = "Relance la toile de gauche"
			e.op = GalleryEffect.Op.RETRIGGER_LEFT
			e.when = GalleryEffect.When.ALWAYS
		4:
			e.label = "2 toiles %s ou plus : +2 Multi" % movement
			e.op = GalleryEffect.Op.ADD_MULTI; e.amount = 2.0
			e.when = GalleryEffect.When.COUNT_TAG_AT_LEAST; e.tag = StringName(movement); e.count = 2
		5:
			e.label = "Même couleur à côté : +800 F"
			e.op = GalleryEffect.Op.ADD_VALUE; e.amount = 800
			e.when = GalleryEffect.When.NEIGHBOUR_SHARES_TAG; e.tag = &"color"
	out.append(e)
	return out

func _save(r: Resource, path: String) -> void:
	var err := ResourceSaver.save(r, path)
	if err != OK:
		push_error("Échec de sauvegarde %s (%d)" % [path, err])

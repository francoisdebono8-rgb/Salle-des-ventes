extends SceneTree
## Génère le contenu de TEST (peintres, toiles, faussaires, rivaux) en fichiers .tres.
## Contenu provisoire, à remplacer par le vrai contenu et les images IA.
## Lancer : godot --headless --path . -s tools/make_test_content.gd

## Peintres réels, morts avant 1956 : leurs œuvres sont dans le domaine public.
## [id, nom, mouvement, époque, cote de base]
const ARTISTS := [
	["monet", "Claude Monet", "impressionnisme", "1865-1926", 6500],
	["vangogh", "Vincent van Gogh", "postimpressionnisme", "1881-1890", 7500],
	["cezanne", "Paul Cézanne", "postimpressionnisme", "1860-1906", 5500],
	["gauguin", "Paul Gauguin", "synthetisme", "1873-1903", 5000],
	["seurat", "Georges Seurat", "pointillisme", "1880-1891", 4500],
	["rousseau", "Henri Rousseau", "naif", "1885-1910", 3500],
]

func _init() -> void:
	for d in ["artists", "paintings", "forgeries", "rivals"]:
		DirAccess.make_dir_recursive_absolute("res://data/" + d)
	var artists := {}
	for a in ARTISTS:
		var ad := ArtistData.new()
		ad.id = a[0]; ad.display_name = a[1]; ad.movement = a[2]; ad.era = a[3]
		ad.base_rating = a[4]
		_save(ad, "res://data/artists/%s.tres" % a[0])
		artists[a[0]] = load("res://data/artists/%s.tres" % a[0])
	# Les toiles viennent de data/source/paintings.json (images dans assets/paintings/).
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/source/paintings.json"))
	var n := 0
	for e in list:
		n += 1
		var ad: ArtistData = artists[e.artist]
		var p := PaintingData.new()
		p.id = StringName(e.id)
		p.title = e.title
		p.artist = ad
		p.year = int(e.year)
		p.subject = StringName(e.subject)
		p.color = StringName(e.color)
		p.size = [&"petit", &"moyen", &"grand"][n % 3]
		p.base_value = int(ad.base_rating * [0.7, 1.0, 1.35][n % 3])
		p.tier = 1
		var img_path := "res://assets/paintings/%s.jpg" % e.id
		if ResourceLoader.exists(img_path):
			p.image = load(img_path)
		p.effects.assign(_effects_for(n, String(ad.movement)))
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

class_name CrouteArt
extends RefCounted
## Peint, au pinceau du code, les toiles sans nom : la croûte d'un amateur (paysage plat,
## couleurs ternes, quelques touches maladroites) ou la belle toile d'un petit maître
## (ciel nuancé, plans successifs, une maison, des touches nerveuses, une signature).
## Même graine = même toile. Les chefs-d'œuvre, eux, sont de vrais tableaux du domaine public.

static var _cache: Dictionary = {}

static func texture_for(lot: Dictionary) -> Texture2D:
	if int(lot.get("tier", 0)) == 2:
		var p: PaintingData = Game.db.painting(StringName(lot.pid))
		if p: return p.image
	var key := "%d_%d_%s" % [int(lot.get("tier", 0)), int(lot.get("art_seed", 1)), str(lot.get("landscape", true))]
	if _cache.has(key):
		return _cache[key]
	var t := ImageTexture.create_from_image(paint(int(lot.get("art_seed", 1)), int(lot.get("tier", 0)) == 1, bool(lot.get("landscape", true)), String(lot.get("minor", ""))))
	_cache[key] = t
	return t

static func paint(seed_value: int, good: bool, landscape: bool, signature: String) -> Image:
	var w := 480 if landscape else 380
	var h := 360 if landscape else 480
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var sat := 0.5 if good else 0.22
	var sky_top := Color.from_hsv((205.0 + rng.randf_range(-15, 15)) / 360.0, sat * 0.9, rng.randf_range(0.6, 0.78))
	var sky_low := Color.from_hsv((38.0 + rng.randf_range(-10, 10)) / 360.0, sat, rng.randf_range(0.78, 0.9))
	for y in h:
		img.fill_rect(Rect2i(0, y, w, 1), sky_top.lerp(sky_low, clampf(float(y) / (h * 0.6), 0.0, 1.0)))
	# Plans de terrain, du fond vers le devant.
	var layers := 4 if good else 2
	for l in layers:
		var base := h * (0.5 + l * 0.12)
		var col := Color.from_hsv((95.0 + rng.randf_range(-30, 40)) / 360.0, sat * 0.85, 0.5 - l * 0.08)
		var pts := []
		for k in 9:
			pts.append(base - rng.randf_range(0, h * 0.12))
		for x in w:
			var t := float(x) / w * 8.0
			var i := int(t)
			var top: float = lerpf(pts[i], pts[mini(i + 1, 8)], t - i)
			var mid := int(top + (h - top) * 0.5)
			img.fill_rect(Rect2i(x, int(top), 1, mid - int(top)), col)
			img.fill_rect(Rect2i(x, mid, 1, h - mid), col.darkened(0.15))
	# Touches de pinceau.
	var strokes := 900 if good else 240
	for s in strokes:
		var y := rng.randi_range(0, h - 1)
		var x := rng.randi_range(0, w - 1)
		var hue := rng.randf_range(190, 230) if y < h * 0.5 else rng.randf_range(60, 130)
		var c := Color.from_hsv(hue / 360.0, sat * 1.1, rng.randf_range(0.35, 0.85), 0.35 if good else 0.2)
		var sw := rng.randi_range(3, 10 if good else 16)
		var sh := rng.randi_range(2, 4)
		for dy in sh:
			for dx in sw:
				var px := x + dx
				var py := y + dy
				if px < w and py < h:
					img.set_pixel(px, py, img.get_pixel(px, py).blend(c))
	# Un arbre.
	var tx := int(rng.randf_range(w * 0.15, w * 0.85))
	var ty := int(h * rng.randf_range(0.5, 0.62))
	_rect(img, tx - 3, ty, 6, int(h * 0.15), Color("3b2a1a"))
	_disc(img, tx, ty, int(rng.randf_range(18, 34)), Color.from_hsv(rng.randf_range(80, 130) / 360.0, sat * 0.9, rng.randf_range(0.22, 0.34)))
	if good:
		# Une maison au toit rouge, et la signature du petit maître.
		var hx := int(rng.randf_range(w * 0.2, w * 0.7))
		var hy := int(h * 0.58)
		_rect(img, hx, hy, 40, 26, Color("ece0c4"))
		for k in 16:
			_rect(img, hx - 4 + k, hy - k, 48 - 2 * k, 1, Color("b4482c"))
		_signature(img, w, h, rng)
	return img

static func _rect(img: Image, x: int, y: int, w: int, h: int, c: Color) -> void:
	img.fill_rect(Rect2i(x, y, w, h).intersection(Rect2i(0, 0, img.get_width(), img.get_height())), c)

static func _disc(img: Image, cx: int, cy: int, r: int, c: Color) -> void:
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if x * x + y * y <= r * r:
				var px := cx + x
				var py := cy + y
				if px >= 0 and py >= 0 and px < img.get_width() and py < img.get_height():
					img.set_pixel(px, py, c)

## Un paraphe à l'encre en bas à droite (on ne lit pas le nom : il se découvre au cartel).
static func _signature(img: Image, w: int, h: int, rng: RandomNumberGenerator) -> void:
	var x := float(w - 90)
	var y := float(h - 22)
	var c := Color(0.12, 0.08, 0.04, 0.9)
	for k in 70:
		var px := int(x + k)
		var py := int(y + sin(k * 0.45 + rng.randf()) * 5.0)
		_rect(img, px, py, 2, 2, c)

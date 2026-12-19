class_name PaintingData
extends Resource
## Une toile authentique. Les faux sont fabriqués à partir d'elle.

@export var id: StringName
@export var title: String
@export var artist: ArtistData
@export var year: int = 1910
@export var subject: StringName           ## "marine", "portrait", "paysage", "nature_morte", "nu", "scene"
@export var color: StringName             ## couleur dominante : "bleu", "rouge", "ocre", "vert", "noir"
@export var size: StringName = &"moyen"   ## "petit", "moyen", "grand"
@export var base_value: int = 3000
@export var tier: int = 1                 ## 1 = Paris, 2 = Londres, 3 = New York
@export var image: Texture2D
@export var image_uv: Texture2D
@export var image_xray: Texture2D
@export var effects: Array[GalleryEffect] = []

func tags() -> Array[StringName]:
	var t: Array[StringName] = [subject, color, size]
	if artist:
		t.append(artist.movement)
		t.append(artist.id)
	return t

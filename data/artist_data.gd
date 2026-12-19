class_name ArtistData
extends Resource
## Un peintre fictif. Tout son style est décrit ici, jamais dans le code.

@export var id: StringName
@export var display_name: String
@export var movement: StringName          ## "fauvisme", "impressionnisme"…
@export var era: String                   ## "1905-1920"
@export var base_rating: int = 2000       ## cote de base, en francs
@export var palette: Array[StringName] = []
@export var subjects: Array[StringName] = []
@export_multiline var style_prompt: String ## requête de génération d'image (style verrouillé)

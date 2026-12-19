class_name RivalData
extends Resource
## Un enchérisseur rival, piloté par l'IA des enchères.

enum Style { PRUDENT, BLUFFEUR, OBSTINE }

@export var id: StringName
@export var display_name: String
@export var style: Style = Style.PRUDENT
@export var budget: int = 15000
## Part de l'estimation qu'il accepte de payer (0.8 = 80 %).
@export var max_ratio: float = 0.85
@export var favourite_tags: Array[StringName] = []
## Bonus sur max_ratio quand un tag favori est présent.
@export var taste_bonus: float = 0.35
## Chance (0-1) de flairer un faux de qualité 1. Diminue avec la qualité du faux.
@export var eye: float = 0.5
@export var line_win: String = "Merci, très chère."
@export var line_lose: String = "Gardez-la donc."

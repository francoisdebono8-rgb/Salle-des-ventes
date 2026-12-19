class_name UnlockData
extends Resource
## Une amélioration de l'atelier de l'oncle, achetée avec les carnets gagnés d'une partie
## à l'autre (progression permanente). Elle s'applique au début de chaque nouvelle partie.

@export var id: StringName
@export var display_name: String
@export_multiline var text: String
@export var cost: int = 5
## start_money (+amount F), start_tool (param), expo_plus (+amount s), frame_plus (+amount cadres),
## rep_plus (+amount), cafe_plus (+amount cartes au Café).
@export var kind: StringName
@export var param: StringName
@export var amount: float = 1.0
@export var order: int = 0

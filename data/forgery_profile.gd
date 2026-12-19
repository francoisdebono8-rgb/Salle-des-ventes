class_name ForgeryProfile
extends Resource
## Un faussaire. Il décide combien de défauts portent ses faux et où ils se cachent.

@export var id: StringName
@export var display_name: String
@export_range(1, 5) var quality: int = 2
@export var min_defects: int = 1
@export var max_defects: int = 3
## Défauts possibles. Chaque défaut ne se voit qu'avec un outil précis (voir Defects).
@export var defect_pool: Array[StringName] = [&"signature", &"craquelures", &"toile_neuve", &"retouche", &"dessin_dessous", &"pigment"]
@export var min_tier: int = 1

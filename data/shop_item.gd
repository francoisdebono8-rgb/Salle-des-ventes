class_name ShopItem
extends Resource
## Un objet des Puces de Saint-Ouen (samedi). Tout est décrit ici, jamais dans le code.

enum Kind { TOOL, FRAME, INSPECTION }

@export var id: StringName
@export var display_name: String
@export_multiline var description: String
@export var price: int = 1000
@export var kind: Kind = Kind.TOOL
## Pour TOOL : l'outil gagné ("radio"…).
@export var tool: StringName
## Pour INSPECTION : actions d'inspection gagnées chaque mardi.
@export var amount: int = 1
## Ordre d'affichage sur l'étal.
@export var order: int = 0

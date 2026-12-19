class_name EventData
extends Resource
## L'événement de la semaine, annoncé à la une de L'Écho des Ventes le lundi.
## Chaque événement tord UNE règle pour la semaine : aucune semaine ne ressemble à la précédente.
## Le code ne connaît que les « kind » ; titres et textes vivent dans data/events/.

@export var id: StringName
@export var headline: String              ## la manchette, en capitales
@export_multiline var text: String        ## ce que ça change, en une phrase
## estimations (×amount), bourses (×amount), chrono (+amount s), lot_plus (+amount lots),
## cote (×amount au vernissage), faux_plus (+amount part de faux), theme_x2, collectionneur (rachat ×amount).
@export var kind: StringName
@export var amount: float = 1.0
@export var min_week: int = 2

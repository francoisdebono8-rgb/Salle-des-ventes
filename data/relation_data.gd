class_name RelationData
extends Resource
## Une relation recrutée au Café (l'équivalent des jokers). Chaque relation tord UNE règle.
## Le code ne connaît que les « kind » ; les personnages, textes et prix vivent dans data/relations/.

@export var id: StringName
@export var display_name: String
@export var role: String                  ## « critique d'art », « comtesse »…
@export_multiline var text: String        ## ce qu'elle fait, en une phrase
@export var price: int = 1200
## Règle tordue : engouement_par_peintre, mur_complet_x2, maquiller_faux, lampe_large,
## paires_plus, theme_plus, chrono_plus, traite_moins.
@export var kind: StringName
@export var param: StringName             ## ex. le peintre visé
@export var amount: float = 1.0
@export var color: Color = Color("5e1622") ## teinte du médaillon

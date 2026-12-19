class_name GalleryEffect
extends Resource
## Une brique de combo. Quatre types suffisent : ajout de valeur, multiplicateur,
## relance, et une condition qui garde les trois autres.

enum Op { ADD_VALUE, MUL_MULTI, ADD_MULTI, RETRIGGER_LEFT }
enum When { ALWAYS, NEIGHBOUR_SHARES_TAG, COUNT_TAG_AT_LEAST, IS_LEFTMOST, IS_RIGHTMOST }

@export var label: String
@export var op: Op = Op.ADD_VALUE
@export var amount: float = 0.0
@export var when: When = When.ALWAYS
## NEIGHBOUR_SHARES_TAG : famille comparée ("movement", "subject", "color", "artist").
## COUNT_TAG_AT_LEAST : tag compté dans la galerie ("marine", "fauvisme"…).
@export var tag: StringName
@export var count: int = 2

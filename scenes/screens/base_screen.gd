class_name BaseScreen
extends Control
## Le centre d'un jour. Le gabarit (bandeau du haut, 2 boutons bas, plan de Paris) est
## commun et géré par main.gd ; chaque jour ne fournit que son centre et ses 2 boutons.

signal request(action: Dictionary)
signal buttons_changed

## Vrai une fois la transition d'entrée terminée (les comptes à rebours attendent).
var active := false

func build() -> void:
	pass

## Décor de fond (chemin d'image) et opacité du voile sombre posé dessus.
## Le décor vivant de main.gd (la salle des ventes animée). Fourni par main.gd.
var decor: Node2D

func background() -> String:
	return "decor"

func background_dim() -> float:
	return 0.45

## Texte du bouton bleu (avancer). Vide = bouton caché.
func primary_text() -> String:
	return ""

## Texte du bouton rouge (refuser / relancer). Vide = bouton caché.
func secondary_text() -> String:
	return ""

func primary_enabled() -> bool:
	return true

func on_primary() -> void:
	pass

func on_secondary() -> void:
	pass

## Rejoue les événements renvoyés par le cerveau. Par défaut : reconstruit l'écran.
func play(_events: Array[Dictionary]) -> void:
	refresh()

func refresh() -> void:
	for c in get_children():
		c.queue_free()
	build()
	buttons_changed.emit()

func speed() -> float:
	return Game.speed

func wait(seconds: float) -> void:
	await get_tree().create_timer(seconds / speed()).timeout

extends Node
## Bus d'événements. Le cerveau renvoie des événements ; Game les publie ici.
## Sons, succès Steam, statistiques : chacun écoute sans toucher à la logique.

signal game_event(ev: Dictionary)
signal state_loaded
signal atelier_event(ev: Dictionary)

extends Node
## Service global : tient le contenu, l'équilibrage, les règles et la partie en cours.
## L'affichage passe TOUJOURS par dispatch() pour modifier la partie.

const SAVE_PATH := "user://partie.json"

var db: ContentDB
var bal: Balance
var rules: Rules
var state: RunState
## Vitesse des animations : 1, 2 ou 4 (réglage de la colonne de gauche).
var speed: float = 1.0

func _ready() -> void:
	db = ContentDB.load_from("res://data")
	bal = load("res://data/balance.tres") if ResourceLoader.exists("res://data/balance.tres") else Balance.new()
	rules = Rules.new(db, bal)

func new_run(run_seed: int = -1) -> void:
	if run_seed < 0:
		run_seed = randi()
	state = rules.new_run(run_seed)
	save()
	Events.state_loaded.emit()

func dispatch(action: Dictionary) -> Array[Dictionary]:
	var ev := rules.apply(state, action)
	for e in ev:
		Events.game_event.emit(e)
	if not ev.is_empty() and ev[0].type != "rejected":
		save()
	return ev

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save() -> void:
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state.to_dict()))

func load_save() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	state = RunState.from_dict(data, db)
	Events.state_loaded.emit()
	return true

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

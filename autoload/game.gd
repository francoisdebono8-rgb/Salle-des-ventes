extends Node
## Service global : tient le contenu, l'équilibrage, les règles et la partie en cours.
## L'affichage passe TOUJOURS par dispatch() pour modifier la partie.

const SAVE_PATH := "user://partie.json"
const SETTINGS_PATH := "user://reglages.cfg"
const PROFILE_PATH := "user://atelier.json"

var db: ContentDB
var bal: Balance
var rules: Rules
var state: RunState
## Vitesse du vernissage : 1, 2 ou 4.
var speed: float = 1.0
## Réglages d'accessibilité (cahier des charges, section 5).
var shake: float = 1.0
var reduce_flash := false
var reduce_motion := false
var seen_intro := false
## L'atelier de l'oncle : carnets et améliorations, gardés d'une partie à l'autre.
var profile := Profile.new()
## Carnets gagnés par la dernière partie terminée (pour l'écran de fin).
var last_gain := 0
var _recorded := false

func _ready() -> void:
	db = ContentDB.load_from("res://data")
	bal = load("res://data/balance.tres") if ResourceLoader.exists("res://data/balance.tres") else Balance.new()
	rules = Rules.new(db, bal)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		shake = cfg.get_value("fx", "shake", 1.0)
		reduce_flash = cfg.get_value("fx", "reduce_flash", false)
		reduce_motion = cfg.get_value("fx", "reduce_motion", false)
		seen_intro = cfg.get_value("story", "seen_intro", false)
	if FileAccess.file_exists(PROFILE_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(PROFILE_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			profile = Profile.from_dict(d)

func save_profile() -> void:
	var f := FileAccess.open(PROFILE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(profile.to_dict()))

## Achète une amélioration de l'atelier (effet à la prochaine partie).
func buy_unlock(id: String) -> bool:
	var ok := profile.buy(db.unlocks.get(StringName(id)))
	if ok:
		save_profile()
	return ok

func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("fx", "shake", shake)
	cfg.set_value("fx", "reduce_flash", reduce_flash)
	cfg.set_value("fx", "reduce_motion", reduce_motion)
	cfg.set_value("story", "seen_intro", seen_intro)
	cfg.save(SETTINGS_PATH)

func new_run(run_seed: int = -1) -> void:
	if run_seed < 0:
		run_seed = randi()
	state = rules.new_run(run_seed, profile.unlocked)
	_recorded = false
	last_gain = 0
	save()
	Events.state_loaded.emit()

func dispatch(action: Dictionary) -> Array[Dictionary]:
	var ev := rules.apply(state, action)
	# Fin de partie : les carnets vont à l'atelier de l'oncle, une seule fois.
	if state.phase == "fin" and not _recorded:
		_recorded = true
		last_gain = profile.record_run(state, bal)
		save_profile()
	for e in ev:
		Events.game_event.emit(e)
	# Les tics d'enchère et du chrono sont trop fréquents pour sauvegarder à chaque fois.
	if not ev.is_empty() and ev[0].type != "rejected" and not action.type in ["sale_tick", "expo_tick", "probe"]:
		save()
	return ev

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func save() -> void:
	if state == null:
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(state.to_dict()))

func load_save() -> bool:
	if not has_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(data) != TYPE_DICTIONARY or int(data.get("v", 1)) < 2:
		return false
	state = RunState.from_dict(data)
	if state.phase == "fin":
		return false
	Events.state_loaded.emit()
	return true

func delete_save() -> void:
	if has_save():
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE_PATH))

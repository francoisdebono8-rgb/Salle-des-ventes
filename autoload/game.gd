extends Node
## Service global : tient le contenu, l'équilibrage, les règles et la partie en cours.
## L'affichage passe TOUJOURS par dispatch() pour modifier la partie.

const SAVE_PATH := "user://partie.json"
const ATELIER_PATH := "user://atelier.json"
const SETTINGS_PATH := "user://reglages.cfg"

var db: ContentDB
var bal: Balance
var rules: Rules
var state: RunState
## La boucle « L'atelier » (grenier, nettoyage, vente au marteau, Vautrin).
var abal: AtelierBalance
var atelier: Atelier
var astate: AtelierState
## Vitesse du vernissage : 1, 2 ou 4.
var speed: float = 1.0
## Réglages d'accessibilité (cahier des charges, section 5).
var shake: float = 1.0
var reduce_flash := false
var reduce_motion := false
var seen_intro := false

func _ready() -> void:
	db = ContentDB.load_from("res://data")
	bal = load("res://data/balance.tres") if ResourceLoader.exists("res://data/balance.tres") else Balance.new()
	rules = Rules.new(db, bal)
	abal = load("res://data/atelier_balance.tres") if ResourceLoader.exists("res://data/atelier_balance.tres") else AtelierBalance.new()
	atelier = Atelier.new(db, abal)
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		shake = cfg.get_value("fx", "shake", 1.0)
		reduce_flash = cfg.get_value("fx", "reduce_flash", false)
		reduce_motion = cfg.get_value("fx", "reduce_motion", false)
		seen_intro = cfg.get_value("story", "seen_intro", false)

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
	state = rules.new_run(run_seed)
	save()
	Events.state_loaded.emit()

func dispatch(action: Dictionary) -> Array[Dictionary]:
	var ev := rules.apply(state, action)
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

# --- L'atelier ------------------------------------------------------------------------------

func new_atelier(run_seed: int = -1) -> void:
	if run_seed < 0:
		run_seed = randi()
	astate = atelier.new_run(run_seed)
	save_atelier()

func adispatch(action: Dictionary) -> Array[Dictionary]:
	var ev := atelier.apply(astate, action)
	for e in ev:
		Events.atelier_event.emit(e)
	if not ev.is_empty() and ev[0].type != "rejected" and not action.type in ["tick", "scrub", "sale_tick"]:
		save_atelier()
	return ev

func has_atelier_save() -> bool:
	return FileAccess.file_exists(ATELIER_PATH)

func save_atelier() -> void:
	if astate == null:
		return
	var f := FileAccess.open(ATELIER_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(astate.to_dict()))

func load_atelier() -> bool:
	if not has_atelier_save():
		return false
	var data = JSON.parse_string(FileAccess.get_file_as_string(ATELIER_PATH))
	if typeof(data) != TYPE_DICTIONARY:
		return false
	astate = AtelierState.from_dict(data)
	if astate.outcome != "":
		return false
	# Une vente interrompue reprend au grenier : les lots reviennent dans la caisse.
	if not astate.sale.is_empty():
		var from := int(astate.sale.i) + (0 if astate.sale.state == "run" else 1)
		for i in range(maxi(0, from), astate.sale.queue.size()):
			astate.crate.append(astate.sale.queue[i])
		astate.sale = {}
	return true

class_name ContentDB
extends RefCounted
## Charge tout le contenu (fichiers .tres de data/). Le code ne contient aucune toile.

var artists: Dictionary = {}     # id -> ArtistData
var paintings: Dictionary = {}   # id -> PaintingData
var forgers: Dictionary = {}     # id -> ForgeryProfile
var rivals: Dictionary = {}      # id -> RivalData
var relations: Dictionary = {}   # id -> RelationData
var events: Dictionary = {}      # id -> EventData (l'événement de la semaine)
var unlocks: Dictionary = {}     # id -> UnlockData (l'atelier de l'oncle)

static func load_from(root: String = "res://data") -> ContentDB:
	var db := ContentDB.new()
	for r in _load_dir(root + "/artists"): db.artists[r.id] = r
	for r in _load_dir(root + "/paintings"): db.paintings[r.id] = r
	for r in _load_dir(root + "/forgeries"): db.forgers[r.id] = r
	for r in _load_dir(root + "/rivals"): db.rivals[r.id] = r
	for r in _load_dir(root + "/relations"): db.relations[r.id] = r
	for r in _load_dir(root + "/events"): db.events[r.id] = r
	for r in _load_dir(root + "/unlocks"): db.unlocks[r.id] = r
	return db

static func _load_dir(path: String) -> Array:
	var out := []
	if not DirAccess.dir_exists_absolute(path):
		return out
	var files := ResourceLoader.list_directory(path)
	var names := Array(files)
	names.sort()   # ordre stable = parties reproductibles
	for f in names:
		var name := String(f).trim_suffix(".remap")
		if name.ends_with(".tres") or name.ends_with(".res"):
			var res := load(path + "/" + name)
			if res:
				out.append(res)
	return out

func painting(id: StringName) -> PaintingData:
	return paintings.get(id)

func paintings_for_tier(max_tier: int) -> Array:
	var ids := paintings.keys()
	ids.sort()
	var out := []
	for id in ids:
		if paintings[id].tier <= max_tier:
			out.append(paintings[id])
	return out

func sorted_values(dict: Dictionary) -> Array:
	var ids := dict.keys()
	ids.sort()
	return ids.map(func(k): return dict[k])

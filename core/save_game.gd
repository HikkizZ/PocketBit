class_name SaveGame
extends RefCounted
## Permanent progress, stored as versioned JSON with a backup of the last good file.

const VERSION := 1
const PATH := "user://save.json"

var cores := 0
var tree: Dictionary = {}  # node id -> level bought
var stages_won: Array[String] = []
var best_endless := 0.0  # seconds survived
var daily_date := ""
var daily_best := 0
## True for a file written by a newer version: it is never overwritten.
var read_only := false

var _path := PATH


## Reads `path`, falling back to what an interrupted save left, then to a new game.
static func load_from(path := PATH) -> SaveGame:
	var save := SaveGame.new()
	save._path = path
	var stored: Variant = _read(path)
	# With no main file, a complete temporary one is newer than the backup.
	if stored == null and not FileAccess.file_exists(path):
		stored = _read(path + ".tmp")
	if stored == null:
		stored = _read(path + ".bak")
	if stored != null:
		save._apply(stored)
	return save


## Writes to a temporary file first, so an interrupted save never loses the old one.
func write() -> bool:
	if read_only:
		return false
	var temporary := _path + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"version": VERSION, "cores": cores, "tree": tree,
			"stages_won": stages_won, "best_endless": best_endless,
			"daily_date": daily_date, "daily_best": daily_best}, "\t"))
	var failed := file.get_error() != OK
	file.close()
	if failed:
		return false
	# Only a readable file may replace the backup.
	if _read(_path) != null and DirAccess.rename_absolute(_path, _path + ".bak") != OK:
		return false
	return DirAccess.rename_absolute(temporary, _path) == OK


## The parsed save, or null when the file is missing or damaged.
static func _read(path: String) -> Variant:
	if not FileAccess.file_exists(path):
		return null
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(path)) != OK:
		return null
	var data: Variant = json.data
	if data is Dictionary and data.get("version") is float:
		return data
	return null


## Missing or wrong-typed fields keep their defaults, which covers older files.
func _apply(data: Dictionary) -> void:
	read_only = data.version > VERSION
	cores = maxi(int(_number(data, "cores")), 0)
	best_endless = _number(data, "best_endless")
	daily_best = int(_number(data, "daily_best"))
	if data.get("daily_date") is String:
		daily_date = data.daily_date
	if data.get("tree") is Dictionary:
		for id: String in data.tree:
			if data.tree[id] is float:
				tree[id] = int(data.tree[id])
	if data.get("stages_won") is Array:
		for id: Variant in data.stages_won:
			if id is String:
				stages_won.append(id)


static func _number(data: Dictionary, key: String) -> float:
	var value: Variant = data.get(key)
	return value if value is float else 0.0

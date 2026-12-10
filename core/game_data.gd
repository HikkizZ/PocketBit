class_name GameData
extends RefCounted
## Game definitions loaded from data/*.json. Check is_valid() before use.

const TOWER_LEVELS := 3
## field name -> minimum allowed value
const ENEMY_FIELDS := {"hp": 1.0, "speed": 1.0, "armor": 0.0, "reward": 0.0,
		"threat": 1.0, "lives": 1.0, "min_wave": 1.0, "radius": 1.0}
const LEVEL_FIELDS := {"cost": 1.0, "damage": 1.0, "range": 1.0, "cooldown": 0.05,
		"projectile_speed": 1.0, "splash": 0.0}
const WAVE_FIELDS := {"wave_count": 1.0, "boss_every": 1.0, "budget_base": 1.0,
		"budget_growth": 0.01, "spawn_interval": 0.05, "hp_linear": 0.0, "hp_growth": 0.01,
		"clear_bonus_base": 0.0, "clear_bonus_per_wave": 0.0}
const MAP_FIELDS := {"start_credits": 0.0, "lives": 1.0}

var enemies: Dictionary = {}
var towers: Dictionary = {}
var waves: Dictionary = {}
var map: Dictionary = {}
var errors: PackedStringArray = []


static func load_files(map_id: String, dir := "res://data") -> GameData:
	var data := GameData.new()
	data.enemies = data._read_json(dir.path_join("enemies.json"))
	data.towers = data._read_json(dir.path_join("towers.json"))
	data.waves = data._read_json(dir.path_join("waves.json"))
	data.map = data._read_json(dir.path_join("maps/%s.json" % map_id))
	if data.errors.is_empty():
		data._validate()
	return data


static func from_dicts(enemy_defs: Dictionary, tower_defs: Dictionary,
		wave_def: Dictionary, map_def: Dictionary) -> GameData:
	var data := GameData.new()
	data.enemies = enemy_defs
	data.towers = tower_defs
	data.waves = wave_def
	data.map = map_def
	data._validate()
	return data


func is_valid() -> bool:
	return errors.is_empty()


func _read_json(file_path: String) -> Dictionary:
	if not FileAccess.file_exists(file_path):
		errors.append("%s: file not found" % file_path)
		return {}
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(file_path)) != OK:
		errors.append("%s line %d: %s" % [file_path, json.get_error_line(), json.get_error_message()])
		return {}
	if not json.data is Dictionary:
		errors.append("%s: top level must be an object" % file_path)
		return {}
	return json.data


func _validate() -> void:
	_validate_enemies()
	_validate_towers()
	_check_numbers(waves, WAVE_FIELDS, "waves")
	_check_numbers(map, MAP_FIELDS, "map")
	_check_points("path", 2)
	_check_points("slots", 1)


func _validate_enemies() -> void:
	var has_opener := false
	for id: String in enemies:
		var def: Variant = enemies[id]
		if not def is Dictionary:
			errors.append("enemy %s: must be an object" % id)
			continue
		if _check_numbers(def, ENEMY_FIELDS, "enemy " + id):
			has_opener = has_opener or (def.min_wave <= 1 and not def.get("boss", false))
	if not has_opener:
		errors.append("enemies: need a non-boss enemy with min_wave 1")


func _validate_towers() -> void:
	if towers.is_empty():
		errors.append("towers: empty")
	for id: String in towers:
		var def: Variant = towers[id]
		if not def is Dictionary or not def.get("levels") is Array:
			errors.append("tower %s: missing levels" % id)
			continue
		if def.levels.size() != TOWER_LEVELS:
			errors.append("tower %s: needs %d levels" % [id, TOWER_LEVELS])
		for level: Variant in def.levels:
			if level is Dictionary:
				_check_numbers(level, LEVEL_FIELDS, "tower " + id)
			else:
				errors.append("tower %s: level must be an object" % id)


func _check_numbers(def: Dictionary, fields: Dictionary, where: String) -> bool:
	var ok := true
	for field: String in fields:
		var value: Variant = def.get(field)
		if not (value is float or value is int) or value < fields[field]:
			errors.append("%s: %s must be a number >= %s" % [where, field, fields[field]])
			ok = false
	return ok


func _check_points(field: String, minimum: int) -> void:
	var points: Variant = map.get(field)
	if not points is Array or points.size() < minimum:
		errors.append("map: %s needs at least %d points" % [field, minimum])
		return
	for point: Variant in points:
		if not (point is Array and point.size() == 2
				and (point[0] is float or point[0] is int)
				and (point[1] is float or point[1] is int)):
			errors.append("map: %s has a point that is not [x, y]" % field)
			return

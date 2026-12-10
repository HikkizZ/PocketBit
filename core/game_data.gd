class_name GameData
extends RefCounted
## Game definitions loaded from data/*.json. Check is_valid() before use.

const TOWER_LEVELS := 3
const DAMAGE_TYPES := ["kinetic", "explosive", "cryo", "electric", "laser"]
const ATTACK_TYPES := ["crash", "corrode", "ranged"]
## field name -> minimum allowed value
const ENEMY_FIELDS := {"hp": 1.0, "speed": 1.0, "radius": 1.0, "threat": 1.0, "xp": 0.0,
		"min_time": 0.0}
const LEVEL_FIELDS := {"damage": 0.1, "range": 1.0, "cooldown": 0.05}
const STAGE_FIELDS := {"duration": 1.0, "zone_hp": 1.0, "slots": 0.0, "level_cap": 1.0,
		"xp_base": 1.0, "xp_growth": 1.0, "threat_per_second": 0.01,
		"threat_growth_per_minute": 1.0, "hp_growth_per_minute": 0.01}
## Optional fields: name -> maximum allowed value (minimum is 0).
const ENEMY_EXTRAS := {"regen": 1.0, "slow_resist": 1.0}
const LEVEL_EXTRAS := {"splash": 1000.0, "slow": 0.8, "slow_time": 60.0, "chains": 20.0,
		"chain_range": 1000.0, "ranged_multiplier": 100.0, "projectiles": 20.0}
## Card stats and who they can target.
const TURRET_STATS := ["damage", "fire_rate", "range", "projectiles", "splash", "duration",
		"slow", "chains"]
const ZONE_STATS := ["zone_max_hp", "zone_repair"]

var enemies: Dictionary = {}
var towers: Dictionary = {}
var cards: Dictionary = {}
var base: Dictionary = {}
var stage: Dictionary = {}
var errors: PackedStringArray = []


static func load_files(stage_id: String, dir := "res://data") -> GameData:
	var data := GameData.new()
	data.enemies = data._read_json(dir.path_join("enemies.json"))
	data.towers = data._read_json(dir.path_join("towers.json"))
	data.cards = data._read_json(dir.path_join("cards.json"))
	data.base = data._read_json(dir.path_join("base.json"))
	data.stage = data._read_json(dir.path_join("stages/%s.json" % stage_id))
	if data.errors.is_empty():
		data._validate()
	return data


static func from_dicts(enemy_defs: Dictionary, tower_defs: Dictionary, card_def: Dictionary,
		base_def: Dictionary, stage_def: Dictionary) -> GameData:
	var data := GameData.new()
	data.enemies = enemy_defs
	data.towers = tower_defs
	data.cards = card_def
	data.base = base_def
	data.stage = stage_def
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
	_validate_base()
	_validate_stage()
	_validate_cards()


func _validate_enemies() -> void:
	for id: String in enemies:
		var def: Variant = enemies[id]
		var where := "enemy " + id
		if not def is Dictionary:
			errors.append(where + ": must be an object")
			continue
		_check_numbers(def, ENEMY_FIELDS, where)
		_check_extras(def, ENEMY_EXTRAS, where)
		_check_flags_and_color(def, ["boss"], where)
		_check_damage_taken(def, where)
		_check_attack(def.get("attack"), where)


func _check_attack(attack: Variant, where: String) -> void:
	if not (attack is Dictionary and attack.get("type") in ATTACK_TYPES):
		errors.append("%s: attack needs a type among %s" % [where, ATTACK_TYPES])
		return
	var fields := {"damage": 0.0}
	if attack.type != "crash":
		fields["interval"] = 0.1
	if attack.type == "ranged":
		fields["stop_y"] = 0.0
	_check_numbers(attack, fields, where + " attack")


func _check_damage_taken(def: Dictionary, where: String) -> void:
	if not def.has("damage_taken"):
		return
	if not def.damage_taken is Dictionary:
		errors.append(where + ": damage_taken must be an object")
		return
	for type: String in def.damage_taken:
		if not type in DAMAGE_TYPES:
			errors.append("%s: unknown damage type %s" % [where, type])
		_check_numbers(def.damage_taken, {type: 0.0}, where + " damage_taken")


func _validate_towers() -> void:
	if towers.is_empty():
		errors.append("towers: empty")
	for id: String in towers:
		_validate_weapon(towers[id], "tower " + id, TOWER_LEVELS)


func _validate_weapon(def: Variant, where: String, level_count: int) -> void:
	if not def is Dictionary or not def.get("levels") is Array:
		errors.append(where + ": missing levels")
		return
	if not def.get("damage_type") in DAMAGE_TYPES:
		errors.append(where + ": unknown damage_type")
	_check_flags_and_color(def, ["beam"], where)
	if def.levels.size() != level_count:
		errors.append("%s: needs %d levels" % [where, level_count])
	# A beam deals damage over its duration instead of firing projectiles.
	var fields := LEVEL_FIELDS.duplicate()
	var beam: Variant = def.get("beam", false)
	fields["duration" if beam is bool and beam else "projectile_speed"] = 0.1
	for level: Variant in def.levels:
		if level is Dictionary:
			_check_numbers(level, fields, where)
			_check_extras(level, LEVEL_EXTRAS, where)
		else:
			errors.append(where + ": level must be an object")


func _validate_base() -> void:
	_check_numbers(base, {"zone_y": 1.0}, "base")
	if not _is_point(base.get("character_position")):
		errors.append("base: character_position must be [x, y]")
	var slots: Variant = base.get("slots")
	if not (slots is Array and slots.all(_is_point)):
		errors.append("base: slots must be a list of [x, y]")
	_validate_weapon(base.get("character"), "character", 1)


func _validate_stage() -> void:
	if not _check_numbers(stage, STAGE_FIELDS, "stage"):
		return
	if base.get("slots") is Array and stage.slots > base.slots.size():
		errors.append("stage: more slots than the base has")
	_check_stage_enemies()
	_check_flags_and_color(stage, ["endless"], "stage")
	if stage.has("repeat_boss"):
		var repeat: Variant = stage.repeat_boss
		if repeat is Dictionary and enemies.has(repeat.get("type")):
			_check_numbers(repeat, {"every": 1.0}, "stage repeat_boss")
		else:
			errors.append("stage: repeat_boss with unknown type")
	if not stage.get("bosses", []) is Array:
		errors.append("stage: bosses must be a list")
		return
	for event: Variant in stage.get("bosses", []):
		if not (event is Dictionary and enemies.has(event.get("type"))):
			errors.append("stage: boss event with unknown type")
			continue
		_check_numbers(event, {"level": 1.0}, "stage boss")
		_check_damage_taken(event, "stage boss")


func _check_stage_enemies() -> void:
	var ids: Variant = stage.get("enemies", enemies.keys())
	if not (ids is Array and ids.all(func(id: Variant) -> bool: return enemies.has(id))):
		errors.append("stage: enemies must be a list of known enemies")
		return
	if errors.is_empty() and not ids.any(func(id: String) -> bool:
			return enemies[id].min_time <= 0 and not enemies[id].get("boss", false)):
		errors.append("stage: needs a non-boss enemy with min_time 0")


func _validate_cards() -> void:
	if not _check_numbers(cards,
			{"choices": 1.0, "new_turret_weight": 0.001, "turret_level_weight": 0.001}, "cards"):
		return
	var weights: Variant = cards.get("rarity_weights")
	var defs: Variant = cards.get("cards")
	if not (weights is Dictionary and defs is Dictionary):
		errors.append("cards: needs rarity_weights and cards")
		return
	for rarity: String in weights:
		_check_numbers(weights, {rarity: 0.001}, "rarity_weights")
	for id: String in defs:
		_validate_card(defs[id], "card " + id, weights)


func _validate_card(def: Variant, where: String, weights: Dictionary) -> void:
	if not (def is Dictionary and def.get("effects") is Array and not def.effects.is_empty()):
		errors.append(where + ": needs effects")
		return
	if not weights.has(def.get("rarity")):
		errors.append(where + ": unknown rarity")
	if def.has("max_stacks"):
		_check_numbers(def, {"max_stacks": 1.0}, where)
	var target: Variant = def.get("target", "")
	if not (target in ["", "character", "zone"] or towers.has(target)):
		errors.append(where + ": unknown target")
		return
	var allowed := ZONE_STATS if target == "zone" else TURRET_STATS
	for effect: Variant in def.effects:
		if not (effect is Dictionary and effect.get("stat") in allowed):
			errors.append(where + ": unknown stat for this target")
		elif not (effect.get("value") is float or effect.get("value") is int):
			errors.append(where + ": value must be a number")


func _check_extras(def: Dictionary, fields: Dictionary, where: String) -> void:
	for field: String in fields:
		if not def.has(field):
			continue
		var value: Variant = def[field]
		if not (value is float or value is int) or value < 0 or value > fields[field]:
			errors.append("%s: %s must be between 0 and %s" % [where, field, fields[field]])


## Optional fields: a string such as "false" would otherwise count as true.
func _check_flags_and_color(def: Dictionary, flags: Array, where: String) -> void:
	for flag: String in flags:
		if def.has(flag) and not def[flag] is bool:
			errors.append("%s: %s must be true or false" % [where, flag])
	if def.has("color") and not (def.color is String and Color.html_is_valid(def.color)):
		errors.append("%s: color must be an HTML color such as #ff8800" % where)


func _check_numbers(def: Dictionary, fields: Dictionary, where: String) -> bool:
	var ok := true
	for field: String in fields:
		var value: Variant = def.get(field)
		if not (value is float or value is int) or value < fields[field]:
			errors.append("%s: %s must be a number >= %s" % [where, field, fields[field]])
			ok = false
	return ok


func _is_point(point: Variant) -> bool:
	return (point is Array and point.size() == 2
			and (point[0] is float or point[0] is int)
			and (point[1] is float or point[1] is int))

class_name Spawner
extends RefCounted
## Spends a threat budget that grows over time, choosing enemies by their cost.

const MARGIN := 60.0
const WIDTH := 720.0
const SPAWN_Y := -50.0

var _enemies: Dictionary
var _stage: Dictionary
var _rng := RandomNumberGenerator.new()
var _budget := 0.0
var _next := ""


func _init(enemy_defs: Dictionary, stage_def: Dictionary, run_seed: int) -> void:
	_enemies = enemy_defs
	_stage = stage_def
	_rng.seed = hash([run_seed, "spawn"])


## Threat gained per second at `time` seconds.
func threat_rate(time: float) -> float:
	return _stage.threat_per_second * pow(_stage.threat_growth_per_minute, time / 60.0)


func hp_multiplier(time: float) -> float:
	return pow(_stage.hp_growth_per_minute, time / 60.0)


## Enemy type ids to spawn during this step. The next one is chosen in advance and
## waits until the budget can pay for it, so expensive ones are not skipped.
func advance(time: float, delta: float) -> Array[String]:
	_budget += threat_rate(time) * delta
	var result: Array[String] = []
	while true:
		if _next == "":
			_next = _choose(time)
		var cost: float = _enemies[_next].threat
		if _budget < cost:
			break
		_budget -= cost
		result.append(_next)
		_next = ""
	return result


func spawn_position() -> Vector2:
	return Vector2(_rng.randf_range(MARGIN, WIDTH - MARGIN), SPAWN_Y)


func _choose(time: float) -> String:
	var unlocked: Array[String] = []
	# A stage may limit which enemies it uses.
	for id: String in _stage.get("enemies", _enemies.keys()):
		var def: Dictionary = _enemies[id]
		if not def.get("boss", false) and def.min_time <= time:
			unlocked.append(id)
	return unlocked[_rng.randi() % unlocked.size()]

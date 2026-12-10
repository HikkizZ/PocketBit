class_name WaveGenerator
extends RefCounted
## Builds each wave by spending a threat budget on enemies.

var _enemies: Dictionary
var _waves: Dictionary


func _init(enemy_defs: Dictionary, wave_def: Dictionary) -> void:
	_enemies = enemy_defs
	_waves = wave_def


func budget(wave: int) -> float:
	return _waves.budget_base * pow(_waves.budget_growth, wave - 1)


func hp_multiplier(wave: int) -> float:
	return (1.0 + _waves.hp_linear * (wave - 1)) * pow(_waves.hp_growth, wave - 1)


func is_boss_wave(wave: int) -> bool:
	return wave % int(_waves.boss_every) == 0


## Enemy type ids in spawn order. The same seed and wave always give the same list.
## A boss wave always has its boss (even over budget) and it spawns last.
func generate(run_seed: int, wave: int) -> Array[String]:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([run_seed, wave])
	var left := budget(wave)

	var bosses: Array[String] = []
	var regulars: Array[String] = []
	for id: String in _enemies:
		var def: Dictionary = _enemies[id]
		if def.get("boss", false):
			bosses.append(id)
		elif def.min_wave <= wave:
			regulars.append(id)

	var boss := ""
	if is_boss_wave(wave) and not bosses.is_empty():
		boss = bosses[rng.randi() % bosses.size()]
		left -= _enemies[boss].threat

	var result: Array[String] = []
	while true:
		var affordable := regulars.filter(
				func(id: String) -> bool: return _enemies[id].threat <= left)
		if affordable.is_empty():
			break
		var pick: String = affordable[rng.randi() % affordable.size()]
		left -= _enemies[pick].threat
		result.append(pick)

	if boss != "":
		result.append(boss)
	return result

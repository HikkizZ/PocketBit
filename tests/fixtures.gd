class_name Fixtures
extends RefCounted
## Small synthetic game data, independent from the tunable files in data/.


static func enemy(overrides := {}) -> Dictionary:
	var def := {"hp": 20, "speed": 100, "armor": 0, "reward": 5, "threat": 10,
			"lives": 1, "min_wave": 1, "radius": 10}
	def.merge(overrides, true)
	return def


static func level(overrides := {}) -> Dictionary:
	var def := {"cost": 50, "damage": 10, "range": 200, "cooldown": 0.5,
			"projectile_speed": 600, "splash": 0}
	def.merge(overrides, true)
	return def


static func tower(level_overrides := {}, hits_air := true) -> Dictionary:
	var stats := level(level_overrides)
	return {"hits_air": hits_air, "levels": [stats, stats.duplicate(), stats.duplicate()]}


static func waves(overrides := {}) -> Dictionary:
	var def := {"wave_count": 3, "boss_every": 10, "budget_base": 30, "budget_growth": 1.2,
			"spawn_interval": 0.5, "hp_linear": 0.0, "hp_growth": 1.0,
			"clear_bonus_base": 10, "clear_bonus_per_wave": 2}
	def.merge(overrides, true)
	return def


static func map(overrides := {}) -> Dictionary:
	var def := {"start_credits": 100, "lives": 5, "path": [[0, 0], [600, 0]],
			"slots": [[300, 50], [400, 50]]}
	def.merge(overrides, true)
	return def


static func data(enemy_defs := {}, tower_defs := {}, wave_def := {}, map_def := {}) -> GameData:
	return GameData.from_dicts(
			enemy_defs if not enemy_defs.is_empty() else {"grunt": enemy()},
			tower_defs if not tower_defs.is_empty() else {"gun": tower()},
			wave_def if not wave_def.is_empty() else waves(),
			map_def if not map_def.is_empty() else map())

class_name Fixtures
extends RefCounted
## Small synthetic game data, independent from the tunable files in data/.


static func enemy(overrides := {}) -> Dictionary:
	var def := {"hp": 100, "speed": 100, "radius": 10, "threat": 10, "xp": 5, "min_time": 0,
			"attack": {"type": "crash", "damage": 10}}
	def.merge(overrides, true)
	return def


static func level(overrides := {}) -> Dictionary:
	var def := {"damage": 10, "range": 2000, "cooldown": 0.5, "projectile_speed": 100000}
	def.merge(overrides, true)
	return def


static func tower(level_overrides := {}, overrides := {}) -> Dictionary:
	var stats := level(level_overrides)
	var def := {"damage_type": "kinetic",
			"levels": [stats, stats.duplicate(), stats.duplicate()]}
	def.merge(overrides, true)
	return def


static func card(stat: String, value: float, overrides := {}) -> Dictionary:
	var def := {"rarity": "common", "effects": [{"stat": stat, "value": value}]}
	def.merge(overrides, true)
	return def


static func cards(defs := {}) -> Dictionary:
	return {"choices": 3, "rarity_weights": {"common": 10, "rare": 5},
			"new_turret_weight": 10, "turret_level_weight": 10, "cards": defs}


## The character has no reach, so tests only see what their turrets do.
static func base(character_level := {}) -> Dictionary:
	var stats := level({"range": 1})
	stats.merge(character_level, true)
	return {"zone_y": 1000, "character_position": [360, 1100],
			"slots": [[360, 1100], [500, 1100], [200, 1100]],
			"character": {"damage_type": "kinetic", "levels": [stats]}}


## The threat rate is so low that nothing spawns unless a test asks for it.
static func stage(overrides := {}) -> Dictionary:
	var def := {"duration": 1000, "zone_hp": 100, "slots": 2, "level_cap": 5, "xp_base": 10,
			"xp_growth": 1.0, "threat_per_second": 0.01, "threat_growth_per_minute": 1.0,
			"hp_growth_per_minute": 1.0}
	def.merge(overrides, true)
	return def


## `parts` may replace "enemies", "towers", "cards", "base" or "stage".
static func data(parts := {}) -> GameData:
	return GameData.from_dicts(
			parts.get("enemies", {"grunt": enemy()}),
			parts.get("towers", {"gun": tower()}),
			parts.get("cards", cards()),
			parts.get("base", base()),
			parts.get("stage", stage()))


static func sim(parts := {}) -> GameSim:
	return GameSim.new(data(parts), 1)


static func run_for(game: GameSim, seconds: float) -> void:
	for i in roundi(seconds / GameSim.TICK):
		game.step()

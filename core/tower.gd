class_name Tower
extends RefCounted
## A turret on a platform. The character is one too, with a single level.

enum Mode { FIRST, CLOSEST, STRONGEST }

const MAX_SLOW := 0.8
## A card penalty can never take a stat below this share of its base value.
const MIN_FACTOR := 0.1

var type_id := ""
var def: Dictionary
var position := Vector2.ZERO
var level := 1
var mode := Mode.FIRST
var cooldown_left := 0.0
## Beam turrets: time the beam stays on, and what it is burning.
var beam_left := 0.0
var beam_targets: Array[Enemy] = []
## Their uids, to notice when a pooled enemy has been reused.
var beam_uids: PackedInt64Array = []
## Damage of the beam not yet shown as a number.
var beam_unshown: Dictionary = {}  # uid -> hit event
var beam_clock := 0.0
var _stats: Dictionary


func _init(tower_type_id: String, tower_def: Dictionary, at: Vector2) -> void:
	type_id = tower_type_id
	def = tower_def
	position = at
	refresh(Modifiers.new())


## Stats of the current level, including the run's cards.
func stats() -> Dictionary:
	return _stats


func is_beam() -> bool:
	return def.get("beam", false)


## Call after changing the level or the modifiers.
func refresh(modifiers: Modifiers) -> void:
	var result: Dictionary = def.levels[level - 1].duplicate()
	result.damage *= _factor(modifiers, "damage")
	result.range *= _factor(modifiers, "range")
	result.cooldown /= _factor(modifiers, "fire_rate")
	result.projectiles = maxi(1, int(result.get("projectiles", 1) + modifiers.bonus("projectiles", type_id)))
	result.splash = result.get("splash", 0.0) * _factor(modifiers, "splash")
	if result.has("duration"):
		result.duration *= _factor(modifiers, "duration")
	if result.has("slow"):
		result.slow = minf(result.slow * _factor(modifiers, "slow"), MAX_SLOW)
	if result.has("chains"):
		result.chains += modifiers.bonus("chains", type_id)
	_stats = result


func can_upgrade() -> bool:
	return level < def.levels.size()


## The `count` best targets among `candidates` (already in range) for the current mode.
func pick_targets(candidates: Array[Enemy], count: int) -> Array[Enemy]:
	var ranked := candidates.filter(func(e: Enemy) -> bool: return e.alive)
	# Ties go to the older enemy so the result never depends on grid order.
	ranked.sort_custom(func(a: Enemy, b: Enemy) -> bool:
		var score_a := _score(a)
		var score_b := _score(b)
		return score_a > score_b or (score_a == score_b and a.uid < b.uid))
	return ranked.slice(0, count)


func pick_target(candidates: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var best_score := -INF
	for enemy in candidates:
		if not enemy.alive:
			continue
		var score := _score(enemy)
		if score > best_score or (score == best_score and enemy.uid < best.uid):
			best = enemy
			best_score = score
	return best


func _factor(modifiers: Modifiers, stat: String) -> float:
	return maxf(1.0 + modifiers.bonus(stat, type_id), MIN_FACTOR)


func _score(enemy: Enemy) -> float:
	match mode:
		Mode.CLOSEST:
			return -position.distance_squared_to(enemy.position)
		Mode.STRONGEST:
			return enemy.hp
		_:
			# First: the lowest one, which is nearest to the zone.
			return enemy.position.y

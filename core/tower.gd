class_name Tower
extends RefCounted

enum Mode { FIRST, CLOSEST, STRONGEST }

var type_id := ""
var def: Dictionary
var position := Vector2.ZERO
var level := 1
var mode := Mode.FIRST
var cooldown_left := 0.0


func _init(tower_type_id: String, tower_def: Dictionary, at: Vector2) -> void:
	type_id = tower_type_id
	def = tower_def
	position = at


func stats() -> Dictionary:
	return def.levels[level - 1]


func can_upgrade() -> bool:
	return level < def.levels.size()


func upgrade_cost() -> int:
	return int(def.levels[level].cost) if can_upgrade() else 0


func can_hit(enemy: Enemy) -> bool:
	return enemy.alive and (def.get("hits_air", false) or not enemy.flying)


## Best target among `candidates` (already in range) for the current mode, or null.
func pick_target(candidates: Array[Enemy]) -> Enemy:
	var best: Enemy = null
	var best_score := -INF
	for enemy in candidates:
		if not can_hit(enemy):
			continue
		var score := _score(enemy)
		# Ties go to the older enemy so the result never depends on grid order.
		if score > best_score or (score == best_score and enemy.uid < best.uid):
			best = enemy
			best_score = score
	return best


func _score(enemy: Enemy) -> float:
	match mode:
		Mode.CLOSEST:
			return -position.distance_squared_to(enemy.position)
		Mode.STRONGEST:
			return enemy.hp
		_:
			return -enemy.remaining_distance()

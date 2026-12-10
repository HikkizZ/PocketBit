class_name Projectile
extends RefCounted
## Homing shot. Instances are pooled: launch() fully resets them.

var type_id := ""
var position := Vector2.ZERO
var aim_point := Vector2.ZERO
var target: Enemy
var target_uid := 0
var speed := 0.0
var damage := 0.0
var splash := 0.0
var hits_air := false


func launch(tower: Tower, enemy: Enemy) -> void:
	var stats := tower.stats()
	type_id = tower.type_id
	position = tower.position
	aim_point = enemy.position
	target = enemy
	target_uid = enemy.uid
	speed = stats.projectile_speed
	damage = stats.damage
	splash = stats.splash
	hits_air = tower.def.get("hits_air", false)


func target_alive() -> bool:
	return target.alive and target.uid == target_uid


## Returns true on arrival. A shot whose target died keeps flying to its last position.
func advance(delta: float) -> bool:
	if target_alive():
		aim_point = target.position
	position = position.move_toward(aim_point, speed * delta)
	return position == aim_point

class_name Projectile
extends RefCounted
## A shot: homing on an enemy, or straight when the player aims. Pooled.

var type_id := ""
var damage_type := ""
var position := Vector2.ZERO
var previous := Vector2.ZERO
var aim_point := Vector2.ZERO
## Only used by straight shots.
var velocity := Vector2.ZERO
var straight := false
var target: Enemy
var target_uid := 0
var speed := 0.0
var damage := 0.0
var splash := 0.0
var slow := 0.0
var slow_time := 0.0
var chains := 0
var chain_range := 0.0
var ranged_multiplier := 1.0


func launch(tower: Tower, enemy: Enemy) -> void:
	_load(tower)
	straight = false
	target = enemy
	target_uid = enemy.uid
	aim_point = enemy.position


## A straight shot hits whatever it meets first along `direction`.
func launch_straight(tower: Tower, direction: Vector2) -> void:
	_load(tower)
	straight = true
	target = null
	velocity = direction.normalized() * speed


func target_alive() -> bool:
	return target != null and target.alive and target.uid == target_uid


## Homing shots return true on arrival; one whose target died flies to its last position.
func advance(delta: float) -> bool:
	previous = position
	if straight:
		position += velocity * delta
		return false
	if target_alive():
		aim_point = target.position
	position = position.move_toward(aim_point, speed * delta)
	return position == aim_point


func _load(tower: Tower) -> void:
	var stats := tower.stats()
	type_id = tower.type_id
	damage_type = tower.def.damage_type
	position = tower.position
	previous = position
	speed = stats.projectile_speed
	damage = stats.damage
	splash = stats.splash
	slow = stats.get("slow", 0.0)
	slow_time = stats.get("slow_time", 0.0)
	chains = int(stats.get("chains", 0))
	chain_range = stats.get("chain_range", 0.0)
	ranged_multiplier = stats.get("ranged_multiplier", 1.0)

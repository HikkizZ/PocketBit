class_name Enemy
extends RefCounted
## One enemy. Instances are pooled: spawn() fully resets them.

## Unique per spawn, so a stale reference to a reused instance can be detected.
var uid := 0
var type_id := ""
var path: RoutePath
var position := Vector2.ZERO
var distance := 0.0
var hp := 0.0
var max_hp := 0.0
var armor := 0.0
var speed := 0.0
var radius := 0.0
var reward := 0
var lives_cost := 0
var flying := false
var alive := false


func spawn(new_uid: int, new_type_id: String, def: Dictionary, hp_multiplier: float,
		route: RoutePath) -> void:
	uid = new_uid
	type_id = new_type_id
	path = route
	distance = 0.0
	position = route.position_at(0.0)
	max_hp = def.hp * hp_multiplier
	hp = max_hp
	armor = def.armor
	speed = def.speed
	radius = def.radius
	reward = int(def.reward)
	lives_cost = int(def.lives)
	flying = def.get("flying", false)
	alive = true


## Returns true when the enemy reaches the end of the path.
func advance(delta: float) -> bool:
	distance += speed * delta
	position = path.position_at(distance)
	return distance >= path.length


## Armor subtracts from each hit, but a hit always does at least 1.
func take_damage(amount: float) -> void:
	hp -= maxf(amount - armor, 1.0)
	if hp <= 0.0:
		alive = false


func remaining_distance() -> float:
	return path.length - distance

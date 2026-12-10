class_name Enemy
extends RefCounted
## One enemy falling towards the zone. Instances are pooled: spawn() fully resets them.

## Unique per spawn, so a stale reference to a reused instance can be detected.
var uid := 0
var type_id := ""
var position := Vector2.ZERO
var hp := 0.0
var max_hp := 0.0
var speed := 0.0
var radius := 0.0
var xp := 0
var is_boss := false
var alive := false
## Fraction of max hp healed per second.
var regen := 0.0
## Fraction of any slow that is ignored.
var slow_resist := 0.0
var slow := 0.0
var slow_left := 0.0
## "crash" hits the zone once, "corrode" clings to it, "ranged" shoots from above.
var attack_type := "crash"
var attack_damage := 0.0
var attack_interval := 0.0
var damage_taken: Dictionary = {}  # damage type -> multiplier

var _stop_y := 0.0
var _attack_left := 0.0


func spawn(new_uid: int, new_type_id: String, def: Dictionary, hp_multiplier: float,
		at: Vector2, zone_y: float) -> void:
	uid = new_uid
	type_id = new_type_id
	position = at
	max_hp = def.hp * hp_multiplier
	hp = max_hp
	speed = def.speed
	radius = def.radius
	xp = int(def.xp)
	is_boss = def.get("boss", false)
	regen = def.get("regen", 0.0)
	slow_resist = def.get("slow_resist", 0.0)
	slow = 0.0
	slow_left = 0.0
	damage_taken = def.get("damage_taken", {})
	attack_type = def.attack.type
	attack_damage = def.attack.damage
	attack_interval = def.attack.get("interval", 0.0)
	_stop_y = def.attack.stop_y if attack_type == "ranged" else zone_y - radius
	_attack_left = attack_interval
	alive = true


## Heals, moves and attacks. Returns the damage done to the zone during this step.
func advance(delta: float) -> float:
	if regen > 0.0:
		hp = minf(hp + max_hp * regen * delta, max_hp)
	var pace := speed
	if slow_left > 0.0:
		pace *= 1.0 - slow
		slow_left -= delta
	if position.y < _stop_y:
		position.y = minf(position.y + pace * delta, _stop_y)
		if position.y < _stop_y:
			return 0.0
	if attack_type == "crash":
		alive = false
		return attack_damage
	_attack_left -= delta
	if _attack_left > 0.0001:
		return 0.0
	_attack_left += attack_interval
	return attack_damage


## Multiplier for a hit of this type: above 1 is a weakness, below 1 a resistance.
func affinity(damage_type: String) -> float:
	return damage_taken.get(damage_type, 1.0)


## Returns the hit points actually removed.
func take_damage(amount: float) -> float:
	var dealt := minf(amount, hp)
	hp -= dealt
	if hp <= 0.0:
		alive = false
	return dealt


## A weaker slow never replaces a stronger one that is still running.
func apply_slow(amount: float, duration: float) -> void:
	var effective := amount * (1.0 - slow_resist)
	if effective >= slow or slow_left <= 0.0:
		slow = effective
		slow_left = duration

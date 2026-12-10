extends TestCase


func _enemy(overrides := {}, at := Vector2(100, 0), hp_multiplier := 1.0) -> Enemy:
	var enemy := Enemy.new()
	enemy.spawn(1, "grunt", Fixtures.enemy(overrides), hp_multiplier, at, 1000.0)
	return enemy


func test_falls_and_crashes_once() -> void:
	var enemy := _enemy({}, Vector2(100, 890))
	check_near(enemy.advance(0.5), 0.0, "still falling")
	check_near(enemy.position.y, 940.0, "fell 50")
	check_near(enemy.advance(1.0), 10.0, "crash damage")
	check_near(enemy.position.y, 990.0, "stops at the zone edge")
	check(not enemy.alive, "destroyed by the crash")


func test_corroder_clings_and_hurts_every_interval() -> void:
	var enemy := _enemy({"attack": {"type": "corrode", "damage": 7, "interval": 1.0}},
			Vector2(100, 990))
	var total := 0.0
	for i in 90:
		total += enemy.advance(1.0 / 30.0)
	check_near(total, 21.0, "three bites in three seconds")
	check(enemy.alive, "stays until killed")


func test_ranged_enemy_stops_high_and_shoots() -> void:
	var enemy := _enemy({"attack": {"type": "ranged", "damage": 5, "interval": 2.0,
			"stop_y": 300}}, Vector2(100, 250))
	var total := 0.0
	for i in 120:
		total += enemy.advance(1.0 / 30.0)
	check_near(enemy.position.y, 300.0, "holds position")
	check_near(total, 5.0, "one shot after the interval")


func test_affinity() -> void:
	var enemy := _enemy({"damage_taken": {"laser": 1.5, "kinetic": 0.6}})
	check_near(enemy.affinity("laser"), 1.5, "weak")
	check_near(enemy.affinity("kinetic"), 0.6, "resists")
	check_near(enemy.affinity("cryo"), 1.0, "neutral")


func test_slow_reduces_speed_then_wears_off() -> void:
	var enemy := _enemy()
	enemy.apply_slow(0.5, 1.0)
	enemy.apply_slow(0.2, 5.0)
	check_near(enemy.slow, 0.5, "weaker slow ignored")
	enemy.advance(1.0)
	check_near(enemy.position.y, 50.0, "half speed")
	enemy.advance(1.0)
	check_near(enemy.position.y, 150.0, "recovered")


func test_slow_resistance() -> void:
	var enemy := _enemy({"slow_resist": 0.5})
	enemy.apply_slow(0.6, 1.0)
	check_near(enemy.slow, 0.3, "halved")


func test_regeneration_caps_at_max_hp() -> void:
	var enemy := _enemy({"regen": 0.1})
	enemy.take_damage(25.0)
	enemy.advance(1.0)
	check_near(enemy.hp, 85.0, "10% back")
	enemy.advance(5.0)
	check_near(enemy.hp, 100.0, "capped")


func test_hp_scaling_death_and_reuse() -> void:
	var enemy := _enemy({}, Vector2(100, 0), 2.0)
	check_near(enemy.take_damage(500.0), 200.0, "no overkill")
	check(not enemy.alive, "dead")
	enemy.spawn(2, "grunt", Fixtures.enemy(), 1.0, Vector2(5, 5), 1000.0)
	check(enemy.alive, "alive again")
	check_near(enemy.hp, 100.0, "full hp")

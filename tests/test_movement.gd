extends TestCase


func _enemy(overrides := {}, hp_multiplier := 1.0) -> Enemy:
	var enemy := Enemy.new()
	enemy.spawn(1, "grunt", Fixtures.enemy(overrides), hp_multiplier,
			RoutePath.new([[0, 0], [100, 0], [100, 50]]))
	return enemy


func test_path_length_and_positions() -> void:
	var path := RoutePath.new([[0, 0], [100, 0], [100, 50]])
	check_near(path.length, 150.0, "length")
	check_eq(path.position_at(-5.0), Vector2(0, 0), "before start")
	check_eq(path.position_at(40.0), Vector2(40, 0), "first segment")
	check_eq(path.position_at(120.0), Vector2(100, 20), "second segment")
	check_eq(path.position_at(999.0), Vector2(100, 50), "past end")


func test_enemy_advances_and_reaches_end() -> void:
	var enemy := _enemy({"speed": 100})
	check(not enemy.advance(1.0), "not yet at the end")
	check_eq(enemy.position, Vector2(100, 0), "position")
	check_near(enemy.remaining_distance(), 50.0, "remaining")
	check(enemy.advance(0.5), "reached the end")


func test_armor_reduces_damage_with_floor_of_one() -> void:
	var enemy := _enemy({"hp": 20, "armor": 6})
	enemy.take_damage(10.0)
	check_near(enemy.hp, 16.0, "10 - 6 armor")
	enemy.take_damage(2.0)
	check_near(enemy.hp, 15.0, "minimum damage")


func test_hp_multiplier_and_death() -> void:
	var enemy := _enemy({"hp": 20}, 2.0)
	check_near(enemy.max_hp, 40.0, "scaled hp")
	enemy.take_damage(40.0)
	check(not enemy.alive, "dead")


func test_spawn_resets_a_reused_enemy() -> void:
	var enemy := _enemy()
	enemy.advance(1.0)
	enemy.take_damage(999.0)
	enemy.spawn(2, "grunt", Fixtures.enemy(), 1.0, enemy.path)
	check(enemy.alive, "alive again")
	check_near(enemy.distance, 0.0, "back at start")
	check_near(enemy.hp, 20.0, "full hp")

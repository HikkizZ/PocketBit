extends TestCase

var _path := RoutePath.new([[0, 0], [1000, 0]])


func _enemy(uid: int, distance: float, overrides := {}) -> Enemy:
	var enemy := Enemy.new()
	enemy.spawn(uid, "grunt", Fixtures.enemy(overrides), 1.0, _path)
	enemy.distance = distance
	enemy.position = _path.position_at(distance)
	return enemy


func _candidates() -> Array[Enemy]:
	# 1 leads the race, 2 is next to the tower, 3 has the most hp.
	return [_enemy(1, 500.0), _enemy(2, 100.0), _enemy(3, 300.0, {"hp": 90})]


func test_target_modes() -> void:
	var tower := Tower.new("gun", Fixtures.tower(), Vector2(100, 20))
	check_eq(tower.pick_target(_candidates()).uid, 1, "first")
	tower.mode = Tower.Mode.CLOSEST
	check_eq(tower.pick_target(_candidates()).uid, 2, "closest")
	tower.mode = Tower.Mode.STRONGEST
	check_eq(tower.pick_target(_candidates()).uid, 3, "strongest")


func test_ground_only_tower_ignores_flyers() -> void:
	var tower := Tower.new("mortar", Fixtures.tower({}, false), Vector2.ZERO)
	var candidates: Array[Enemy] = [_enemy(1, 500.0, {"flying": true}), _enemy(2, 100.0)]
	check_eq(tower.pick_target(candidates).uid, 2, "skips the flyer")


func test_no_target() -> void:
	var tower := Tower.new("gun", Fixtures.tower(), Vector2.ZERO)
	var nobody: Array[Enemy] = []
	check(tower.pick_target(nobody) == null, "null")


func test_upgrade_limits() -> void:
	var tower := Tower.new("gun", Fixtures.tower(), Vector2.ZERO)
	check_eq(tower.upgrade_cost(), 50, "cost of level 2")
	tower.level = 3
	check(not tower.can_upgrade(), "max level")
	check_eq(tower.upgrade_cost(), 0, "no cost at max")


func test_projectile_homes_on_target() -> void:
	var tower := Tower.new("gun", Fixtures.tower({"projectile_speed": 100}), Vector2.ZERO)
	var enemy := _enemy(1, 50.0)
	var shot := Projectile.new()
	shot.launch(tower, enemy)
	check(not shot.advance(0.25), "in flight")
	enemy.position = Vector2(25, 40)
	check(shot.advance(1.0), "arrives")
	check_eq(shot.position, Vector2(25, 40), "followed the target")


func test_projectile_ignores_a_reused_enemy() -> void:
	var tower := Tower.new("gun", Fixtures.tower({"projectile_speed": 100}), Vector2.ZERO)
	var enemy := _enemy(1, 50.0)
	var shot := Projectile.new()
	shot.launch(tower, enemy)
	enemy.spawn(2, "grunt", Fixtures.enemy(), 1.0, _path)
	check(not shot.target_alive(), "stale reference")
	shot.advance(10.0)
	check_eq(shot.position, Vector2(50, 0), "flies to the last known position")

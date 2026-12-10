extends TestCase


func test_grid_matches_brute_force() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1234
	var grid := SpatialGrid.new(120.0)
	var enemies: Array[Enemy] = []
	for i in 300:
		var enemy := Enemy.new()
		enemy.uid = i
		enemy.position = Vector2(rng.randf_range(-100, 820), rng.randf_range(-100, 1380))
		enemies.append(enemy)
		grid.insert(enemy)
	var found: Array[Enemy] = []
	for q in 50:
		var center := Vector2(rng.randf_range(0, 720), rng.randf_range(0, 1280))
		var radius := rng.randf_range(10, 300)
		grid.query(center, radius, found)
		var expected := enemies.filter(
				func(e: Enemy) -> bool: return center.distance_to(e.position) <= radius)
		var found_ids := found.map(func(e: Enemy) -> int: return e.uid)
		var expected_ids := expected.map(func(e: Enemy) -> int: return e.uid)
		found_ids.sort()
		expected_ids.sort()
		check_eq(found_ids, expected_ids, "query %d" % q)


func test_grid_clear() -> void:
	var grid := SpatialGrid.new()
	grid.insert(Enemy.new())
	grid.clear()
	var found: Array[Enemy] = []
	grid.query(Vector2.ZERO, 500.0, found)
	check_eq(found.size(), 0, "empty after clear")


func test_pool_reuses_released_objects() -> void:
	var pool := ObjectPool.new(Enemy.new)
	var first: Enemy = pool.acquire()
	pool.release(first)
	check(pool.acquire() == first, "same instance")
	check(pool.acquire() != first, "new instance when empty")
	check_eq(pool.created, 2, "created count")

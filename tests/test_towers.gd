extends TestCase


func _enemy(uid: int, at: Vector2, hp := 100) -> Enemy:
	var enemy := Enemy.new()
	enemy.spawn(uid, "grunt", Fixtures.enemy({"hp": hp}), 1.0, at, 1000.0)
	return enemy


func _candidates() -> Array[Enemy]:
	# 1 is lowest, 2 is next to the turret, 3 has the most hp.
	return [_enemy(1, Vector2(600, 800)), _enemy(2, Vector2(100, 600)),
			_enemy(3, Vector2(300, 100), 500)]


func test_target_modes() -> void:
	var tower := Tower.new("gun", Fixtures.tower(), Vector2(100, 500))
	check_eq(tower.pick_target(_candidates()).uid, 1, "first: nearest to the zone")
	tower.mode = Tower.Mode.CLOSEST
	check_eq(tower.pick_target(_candidates()).uid, 2, "closest")
	tower.mode = Tower.Mode.STRONGEST
	check_eq(tower.pick_target(_candidates()).uid, 3, "strongest")


func test_several_targets_in_order() -> void:
	var tower := Tower.new("gun", Fixtures.tower(), Vector2.ZERO)
	var uids := tower.pick_targets(_candidates(), 2).map(func(e: Enemy) -> int: return e.uid)
	check_eq(uids, [1, 2], "two lowest")
	check_eq(tower.pick_targets(_candidates(), 9).size(), 3, "no more than there are")


func test_no_target() -> void:
	var tower := Tower.new("gun", Fixtures.tower(), Vector2.ZERO)
	var nobody: Array[Enemy] = []
	check(tower.pick_target(nobody) == null, "null")


func test_modifiers_change_stats_without_touching_data() -> void:
	var def := Fixtures.tower({"splash": 50, "chains": 1, "slow": 0.5})
	var tower := Tower.new("gun", def, Vector2.ZERO)
	var modifiers := Modifiers.new()
	modifiers.add("damage", "", 0.5)
	modifiers.add("fire_rate", "gun", 1.0)
	modifiers.add("projectiles", "gun", 2)
	modifiers.add("splash", "gun", -0.2)
	modifiers.add("slow", "gun", 5.0)
	modifiers.add("chains", "gun", 2)
	modifiers.add("damage", "mortar", 9.0)
	tower.refresh(modifiers)
	var stats := tower.stats()
	check_near(stats.damage, 15.0, "damage for all turrets")
	check_near(stats.cooldown, 0.25, "fire rate halves the cooldown")
	check_eq(stats.projectiles, 3, "extra shots")
	check_near(stats.splash, 40.0, "smaller blast")
	check_near(stats.slow, Tower.MAX_SLOW, "slow is capped")
	check_near(stats.chains, 3.0, "chains")
	check_near(def.levels[0].damage, 10.0, "shared data untouched")


func test_penalties_have_a_floor() -> void:
	var tower := Tower.new("gun", Fixtures.tower(), Vector2.ZERO)
	var modifiers := Modifiers.new()
	modifiers.add("damage", "gun", -3.0)
	tower.refresh(modifiers)
	check_near(tower.stats().damage, 1.0, "10% of base")


func test_turret_bonuses_do_not_reach_the_character() -> void:
	var modifiers := Modifiers.new()
	modifiers.add("damage", "", 1.0)
	modifiers.add("damage", "character", 0.5)
	check_near(modifiers.bonus("damage", "character"), 0.5, "only its own")
	check_near(modifiers.bonus("damage", "gun"), 1.0, "turret gets the general one")


func test_projectile_homes_and_ignores_a_reused_enemy() -> void:
	var tower := Tower.new("gun", Fixtures.tower({"projectile_speed": 100}), Vector2.ZERO)
	var enemy := _enemy(1, Vector2(50, 0))
	var shot := Projectile.new()
	shot.launch(tower, enemy)
	check(not shot.advance(0.25), "in flight")
	enemy.position = Vector2(25, 40)
	check(shot.advance(1.0), "arrives")
	check_eq(shot.position, Vector2(25, 40), "followed the target")
	shot.launch(tower, enemy)
	enemy.spawn(2, "grunt", Fixtures.enemy(), 1.0, Vector2(900, 900), 1000.0)
	check(not shot.target_alive(), "stale reference")
	shot.advance(10.0)
	check_eq(shot.position, Vector2(25, 40), "flies to the last known position")

extends TestCase


func _enemies() -> Dictionary:
	return {"grunt": Fixtures.enemy({"threat": 10}),
			"late": Fixtures.enemy({"threat": 30, "min_time": 60}),
			"boss": Fixtures.enemy({"threat": 100, "boss": true})}


func _spawner(overrides := {}, run_seed := 1) -> Spawner:
	var stage := Fixtures.stage({"threat_per_second": 10.0})
	stage.merge(overrides, true)
	return Spawner.new(_enemies(), stage, run_seed)


func _collect(spawner: Spawner, from: float, seconds: int) -> Array[String]:
	var result: Array[String] = []
	for second in seconds:
		result.append_array(spawner.advance(from + second, 1.0))
	return result


func test_spends_the_budget_over_time() -> void:
	var spent := 0.0
	var spawned := _collect(_spawner(), 100.0, 60)
	for id in spawned:
		spent += _enemies()[id].threat
	check(spent <= 600.0 and spent > 560.0, "10 per second for a minute, spent %s" % spent)


func test_respects_unlock_time_and_never_spawns_bosses() -> void:
	check(not "late" in _collect(_spawner(), 0.0, 59), "not before a minute")
	var after := _collect(_spawner(), 60.0, 60)
	check("late" in after, "unlocked")
	check(not "boss" in after, "bosses come from level events")


func test_intensity_and_hp_grow() -> void:
	var spawner := _spawner({"threat_growth_per_minute": 2.0, "hp_growth_per_minute": 1.5})
	check_near(spawner.threat_rate(120.0), 40.0, "doubles each minute")
	check_near(spawner.hp_multiplier(120.0), 2.25, "hp curve")


func test_same_seed_same_enemies() -> void:
	check_eq(_collect(_spawner({}, 5), 60.0, 60), _collect(_spawner({}, 5), 60.0, 60), "same")
	check(_collect(_spawner({}, 5), 60.0, 60) != _collect(_spawner({}, 6), 60.0, 60), "differs")

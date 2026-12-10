extends TestCase


func _enemies() -> Dictionary:
	return {
		"grunt": Fixtures.enemy({"threat": 10}),
		"tank": Fixtures.enemy({"threat": 25, "min_wave": 3}),
		"boss": Fixtures.enemy({"threat": 100, "boss": true}),
	}


func _generator(overrides := {}) -> WaveGenerator:
	return WaveGenerator.new(_enemies(), Fixtures.waves(overrides))


func _cost(wave_list: Array[String]) -> float:
	var total := 0.0
	for id in wave_list:
		total += _enemies()[id].threat
	return total


func test_spends_budget_without_exceeding_it() -> void:
	var generator := _generator({"budget_base": 60, "budget_growth": 1.25})
	for run_seed in 20:
		for wave in range(1, 10):
			var spent := _cost(generator.generate(run_seed, wave))
			check(spent <= generator.budget(wave), "within budget, wave %d" % wave)
			check(generator.budget(wave) - spent < 10.0, "nothing affordable left, wave %d" % wave)


func test_respects_min_wave() -> void:
	var generator := _generator({"budget_base": 200})
	check(not "tank" in generator.generate(1, 2), "no tank before wave 3")


func test_boss_every_tenth_wave_and_last() -> void:
	var generator := _generator()
	for wave in range(1, 31):
		var wave_list := generator.generate(7, wave)
		check_eq(wave_list.count("boss"), 1 if wave % 10 == 0 else 0, "bosses in wave %d" % wave)
		if wave % 10 == 0:
			check_eq(wave_list.back(), "boss", "boss spawns last")


func test_same_seed_same_wave() -> void:
	var generator := _generator({"budget_base": 300})
	check_eq(generator.generate(42, 5), generator.generate(42, 5), "deterministic")
	check(generator.generate(42, 5) != generator.generate(43, 5), "seed matters")


func test_hp_curve_is_configurable() -> void:
	check_near(_generator().hp_multiplier(9), 1.0, "flat")
	var curved := _generator({"hp_linear": 0.1, "hp_growth": 1.5})
	check_near(curved.hp_multiplier(1), 1.0, "wave 1 unscaled")
	check_near(curved.hp_multiplier(3), 1.2 * 2.25, "linear times exponential")

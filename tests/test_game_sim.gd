extends TestCase
## Whole runs.


func test_surviving_the_clock_wins() -> void:
	var sim := Fixtures.sim({"stage": Fixtures.stage({"duration": 2})})
	Fixtures.run_for(sim, 2.1)
	check_eq(sim.phase, GameSim.Phase.WON, "won")


func test_a_living_boss_delays_the_victory() -> void:
	var stage := Fixtures.stage({"duration": 2, "bosses": [{"level": 2, "type": "boss",
			"damage_taken": {"laser": 2.0}}]})
	var sim := Fixtures.sim({"stage": stage, "enemies": {"grunt": Fixtures.enemy(),
			"boss": Fixtures.enemy({"boss": true, "speed": 1})}})
	sim.add_xp(10)
	sim.step()
	if sim.phase == GameSim.Phase.CHOOSING:
		sim.choose_card(0)
	check_eq(sim.enemies.size(), 1, "boss arrived with level 2")
	check_near(sim.enemies[0].affinity("laser"), 2.0, "weakness set by the stage")
	Fixtures.run_for(sim, 3.0)
	check_eq(sim.phase, GameSim.Phase.PLAYING, "time is up but the boss lives")
	check_eq(sim.enemies.size(), 1, "boss only once, and no new enemies after the clock")
	sim.enemies[0].alive = false
	sim.step()
	sim.step()
	check_eq(sim.phase, GameSim.Phase.WON, "won once it is gone")


## Takes the first card every time, in the shipped game.
func _trace(run_seed: int, seconds: float) -> Array:
	var sim := GameSim.new(GameData.load_files("stage_01"), run_seed)
	var trace: Array = []
	while sim.time < seconds and not sim.is_over():
		if sim.phase == GameSim.Phase.CHOOSING:
			trace.append(sim.offer.duplicate())
			sim.choose_card(0)
		sim.step()
		trace.append([sim.level, sim.zone_hp, sim.enemies.map(
				func(e: Enemy) -> Array: return [e.uid, e.type_id, e.position, e.hp])])
	return trace


func test_same_seed_and_choices_give_same_run() -> void:
	var first := _trace(99, 60.0)
	check(first == _trace(99, 60.0), "identical tick by tick")
	check(first != _trace(100, 60.0), "another seed plays differently")


func test_shipped_stage_starts_playable() -> void:
	var sim := GameSim.new(GameData.load_files("stage_01"), 3)
	while sim.time < 90.0 and not sim.is_over():
		if sim.phase == GameSim.Phase.CHOOSING:
			sim.choose_card(0)
		sim.step()
	check(sim.zone_hp > 0.0, "alive after 90 s")
	check(sim.level >= 3, "leveled up, reached %d" % sim.level)
	check(sim.towers.any(func(t: Tower) -> bool: return t != null), "has a turret")


func test_shipped_stage_is_lost_without_choosing_turrets() -> void:
	var sim := GameSim.new(GameData.load_files("stage_01"), 3)
	sim.record_events = false
	while not sim.is_over():
		if sim.phase == GameSim.Phase.CHOOSING:
			sim.offer.clear()
			sim.phase = GameSim.Phase.PLAYING
		sim.step()
	check_eq(sim.phase, GameSim.Phase.LOST, "the character alone is not enough")


func test_endless_stage_never_ends_in_a_win_and_repeats_its_boss() -> void:
	var sim := Fixtures.sim({
			"enemies": {"grunt": Fixtures.enemy(), "big": Fixtures.enemy({"boss": true, "speed": 1})},
			"stage": Fixtures.stage({"duration": 2, "endless": true,
					"repeat_boss": {"every": 3, "type": "big"}})})
	Fixtures.run_for(sim, 7.0)
	check_eq(sim.phase, GameSim.Phase.PLAYING, "still running past the clock")
	check_eq(sim.enemies.filter(func(e: Enemy) -> bool: return e.is_boss).size(), 2, "two bosses")


func test_stage_limits_the_enemies_that_appear() -> void:
	var sim := Fixtures.sim({
			"enemies": {"grunt": Fixtures.enemy(), "other": Fixtures.enemy()},
			"stage": Fixtures.stage({"enemies": ["other"], "threat_per_second": 40})})
	Fixtures.run_for(sim, 3.0)
	check(not sim.enemies.is_empty(), "something spawned")
	check(sim.enemies.all(func(e: Enemy) -> bool: return e.type_id == "other"), "only that one")

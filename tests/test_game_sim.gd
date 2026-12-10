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


func test_a_volley_and_a_death_are_reported_to_the_view() -> void:
	var sim := Fixtures.sim({"enemies": {"grunt": Fixtures.enemy({"hp": 10, "speed": 0})}})
	sim.apply_card("new:gun")
	sim.spawn_enemy("grunt", Vector2(360, 600))
	sim.step()
	check_eq(sim.shots.size(), 1, "one volley from the turret")
	check_eq(sim.shots[0].type_id, "gun", "who fired")
	check(sim.shots[0].direction.is_equal_approx(Vector2.UP), "towards the target")
	check_eq(sim.deaths.size(), 1, "one death")
	check(sim.deaths[0].position.is_equal_approx(Vector2(360, 600)), "where it died")
	sim.step()
	check(sim.deaths.is_empty(), "events last one step")


func test_a_beam_reports_when_it_turns_on() -> void:
	var sim := Fixtures.sim({"towers": {"ray": Fixtures.tower({"duration": 1.0}, {"beam": true})},
			"enemies": {"grunt": Fixtures.enemy({"speed": 0})}})
	sim.apply_card("new:ray")
	sim.spawn_enemy("grunt", Vector2(360, 600))
	sim.step()
	check_eq(sim.shots.size(), 1, "reported once")
	sim.step()
	check(sim.shots.is_empty(), "not again while it burns")

extends TestCase


func _sim(tower_overrides := {}, enemy_overrides := {}, map_overrides := {}) -> GameSim:
	var data := Fixtures.data({"grunt": Fixtures.enemy(enemy_overrides)},
			{"gun": Fixtures.tower(tower_overrides)}, {}, Fixtures.map(map_overrides))
	return GameSim.new(data, 1)


func _play_wave(sim: GameSim) -> void:
	sim.start_wave()
	for i in 3000:
		if sim.phase != GameSim.Phase.WAVE:
			return
		sim.step()


func test_build_and_upgrade_spend_credits() -> void:
	var sim := _sim()
	check(sim.build(0, "gun"), "build")
	check_eq(sim.economy.credits, 50, "after build")
	check(not sim.build(0, "gun"), "slot taken")
	check(not sim.build(9, "gun"), "no such slot")
	check(not sim.build(1, "laser"), "no such tower")
	check(sim.upgrade(0), "upgrade")
	check_eq(sim.economy.credits, 0, "after upgrade")
	check(not sim.upgrade(0), "cannot afford")
	check_eq(sim.towers[0].level, 2, "level")


func test_target_mode_command() -> void:
	var sim := _sim()
	check(not sim.set_target_mode(0, Tower.Mode.CLOSEST), "empty slot")
	sim.build(0, "gun")
	check(sim.set_target_mode(0, Tower.Mode.CLOSEST), "set")
	check_eq(sim.towers[0].mode, Tower.Mode.CLOSEST, "stored")


func test_leaks_cost_lives_and_lose_the_run() -> void:
	var sim := _sim({}, {"lives": 2})
	_play_wave(sim)
	check_eq(sim.economy.lives, 0, "three leaks of 2 from 5 lives")
	check_eq(sim.phase, GameSim.Phase.LOST, "lost")
	check(not sim.start_wave(), "cannot continue")
	check(not sim.build(0, "gun"), "cannot build")


func test_winning_every_wave_wins_the_run() -> void:
	var sim := _sim({"damage": 100})
	sim.build(0, "gun")
	sim.build(1, "gun")
	for wave in sim.wave_count():
		_play_wave(sim)
	check_eq(sim.phase, GameSim.Phase.WON, "won")
	check_eq(sim.economy.lives, 5, "no leaks")
	check_eq(sim.projectiles.size(), 0, "shots cleared")


func test_kills_and_wave_clear_pay_credits() -> void:
	var sim := _sim({"damage": 100}, {"reward": 7})
	sim.build(0, "gun")
	_play_wave(sim)
	# 3 grunts of 7, plus clear bonus 10 + 2 * wave 1.
	check_eq(sim.economy.credits, 50 + 21 + 12, "credits")


func test_splash_damages_neighbours() -> void:
	var sim := _sim({"damage": 100, "splash": 60, "projectile_speed": 100000})
	sim.build(0, "gun")
	sim.start_wave()
	# Three grunts stacked at the same spot, in range of the tower.
	var stacked := [sim.spawn_enemy("grunt"), sim.spawn_enemy("grunt"), sim.spawn_enemy("grunt")]
	for enemy: Enemy in stacked:
		enemy.distance = 300.0
	sim.step()
	for enemy: Enemy in stacked:
		check(not enemy.alive, "one shell killed it")


## State of every tick of a whole run.
func _trace(run_seed: int) -> Array:
	var sim := GameSim.new(GameData.load_files("map_01"), run_seed)
	sim.build(2, "pulse")
	sim.build(3, "mortar")
	var trace: Array = []
	while not sim.is_over():
		sim.start_wave()
		while sim.phase == GameSim.Phase.WAVE:
			sim.step()
			trace.append([sim.economy.credits, sim.economy.lives, sim.enemies.map(
					func(e: Enemy) -> Array: return [e.uid, e.type_id, e.distance, e.hp])])
	return trace


func test_same_seed_and_commands_give_same_run() -> void:
	var first := _trace(99)
	check(first == _trace(99), "identical tick by tick")
	check(first != _trace(100), "another seed plays differently")


## Greedy builder: fills the slots, alternating towers, then upgrades.
func _play_shipped_run(run_seed: int) -> GameSim:
	var sim := GameSim.new(GameData.load_files("map_01"), run_seed)
	var order := [2, 3, 7, 6, 0, 1, 8, 9, 4, 5]
	var built := 0
	while not sim.is_over():
		while built < order.size() and sim.build(order[built],
				"mortar" if built % 3 == 2 else "pulse"):
			built += 1
		if built >= 5:
			for slot in order:
				sim.upgrade(slot)
		_play_wave(sim)
	return sim


func test_shipped_map_is_winnable() -> void:
	for run_seed in [1, 2, 3, 4, 5]:
		var sim := _play_shipped_run(run_seed)
		check_eq(sim.phase, GameSim.Phase.WON, "seed %d reached wave %d" % [run_seed, sim.wave])


func test_shipped_map_is_lost_without_towers() -> void:
	var sim := GameSim.new(GameData.load_files("map_01"), 1)
	while not sim.is_over():
		_play_wave(sim)
	check_eq(sim.phase, GameSim.Phase.LOST, "lost")


func test_shipped_map_is_lost_with_a_single_tower() -> void:
	var sim := GameSim.new(GameData.load_files("map_01"), 1)
	sim.build(2, "pulse")
	while not sim.is_over():
		_play_wave(sim)
	check_eq(sim.phase, GameSim.Phase.LOST, "lost")

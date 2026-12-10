extends TestCase


func _progression(cores := 0) -> Progression:
	var save := SaveGame.new()
	save.cores = cores
	return Progression.new(Progression.load_defs(), save)


func test_buying_spends_cores_up_to_the_last_level() -> void:
	var progression := _progression(100)
	var first := progression.cost_of("hull")
	check(progression.buy("hull"), "bought")
	check_eq(progression.save.cores, 100 - first, "paid")
	check_eq(progression.level_of("hull"), 1, "level")
	progression.save.cores = 100000
	while progression.buy("hull"):
		pass
	check_eq(progression.level_of("hull"), 5, "maximum")
	check_eq(progression.cost_of("hull"), -1, "complete")


func test_requirements_and_money() -> void:
	check(not _progression(10).buy("hull"), "too expensive")
	var progression := _progression(100000)
	check(not progression.buy("slot_6"), "needs slot 5")
	check(progression.buy("slot_5") and progression.buy("slot_6"), "in order")


func test_bonuses_reach_the_run() -> void:
	var progression := _progression(100000)
	for id in ["slot_5", "slot_6", "hull", "hull", "aim", "unlock_laser"]:
		progression.buy(id)
	var data := GameData.load_files("stage_01")
	var plain := GameSim.new(data, 1)
	var sim := GameSim.new(data, 1, progression.run_bonuses())
	check_eq(sim.unlocked_slots, 6, "two more platforms")
	check_near(sim.zone_hp, plain.zone_hp + 200.0, "hull")
	check_near(sim.character.stats().damage, plain.character.stats().damage * 1.1, "aim")
	check("new:laser" in sim.card_weights(), "unlocked")
	check(not "new:missile" in sim.card_weights(), "still locked")


func test_experience_bonus_keeps_the_fractions() -> void:
	var sim := GameSim.new(Fixtures.data(), 1, {"xp": 0.25})
	for i in 4:
		sim.add_xp(1)
	check_eq(sim.xp, 5, "four points are worth five")


func test_rewards_and_stage_order() -> void:
	var progression := _progression(100000)
	var lost := progression.reward(100, 300.0, false, 0)
	check_eq(lost, 40, "kills and minutes")
	check_eq(progression.reward(100, 300.0, true, 0), 80, "win bonus")
	check(progression.reward(100, 300.0, true, 2) > 80, "later stages pay more")
	progression.buy("salvage")
	check_eq(progression.reward(100, 300.0, false, 0), 44, "salvage")
	var stages := ["stage_01", "stage_02", "stage_03"]
	check(progression.is_stage_open(stages, 0), "first is open")
	check(not progression.is_stage_open(stages, 1), "second is not")
	progression.record_win("stage_01")
	progression.record_win("stage_01")
	check(progression.is_stage_open(stages, 1), "opened")
	check_eq(progression.save.stages_won.size(), 1, "recorded once")


func test_tree_data_is_consistent() -> void:
	var defs := Progression.load_defs()
	var data := GameData.load_files("stage_01")
	for tower: String in defs.locked_towers:
		check(tower in data.towers, "locked turret exists: " + tower)
	for id: String in defs.tree:
		check(not defs.tree[id].costs.is_empty(), "costs of " + id)
		var required: String = defs.tree[id].get("requires", "")
		check(required.is_empty() or required in defs.tree, "requirement of " + id)


func test_daily_seed_and_best_score() -> void:
	check_eq(Progression.daily_seed("2026-12-10"), Progression.daily_seed("2026-12-10"), "same day")
	check(Progression.daily_seed("2026-12-10") != Progression.daily_seed("2026-12-11"), "next day")
	var progression := _progression()
	check(progression.record_daily("2026-12-10", 100), "first")
	check(not progression.record_daily("2026-12-10", 90), "lower")
	check(progression.record_daily("2026-12-11", 50), "a new day starts over")
	check_eq(progression.save.daily_best, 50, "today's best")
	check(not progression.is_endless_open(), "closed")
	progression.record_win("stage_03")
	check(progression.is_endless_open(), "opened by stage 3")

extends TestCase
## Level ups and the cards they offer.


func _rng(run_seed: int) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = run_seed
	return rng


func _any(_id: String) -> bool:
	return true


func _sim(defs := {}) -> GameSim:
	return Fixtures.sim({"cards": Fixtures.cards(defs),
			"towers": {"gun": Fixtures.tower(), "zap": Fixtures.tower(), "ice": Fixtures.tower()}})


func test_picks_are_distinct_and_weighted() -> void:
	var weights := {"a": 60.0, "b": 30.0, "c": 10.0, "d": 60.0}
	for run_seed in 200:
		var picks := Draft.roll(_rng(run_seed), weights, 3, _any)
		check(picks.size() == 3 and picks[0] != picks[1] and picks[1] != picks[2]
				and picks[0] != picks[2], "three different: %s" % [picks])
	var rng := _rng(5)
	var counts := {}
	for i in 4000:
		var pick := Draft.roll(rng, weights, 1, _any)[0]
		counts[pick] = counts.get(pick, 0) + 1
	check_near(counts.a / 4000.0, 60.0 / 160.0, "heavy", 0.03)
	check_near(counts.c / 4000.0, 10.0 / 160.0, "light", 0.02)


func test_wanted_card_is_always_there() -> void:
	var weights := {"a": 100.0, "b": 100.0, "c": 100.0, "rare": 0.01}
	for run_seed in 100:
		var picks := Draft.roll(_rng(run_seed), weights, 3,
				func(id: String) -> bool: return id == "rare")
		check("rare" in picks, "forced in")


func test_only_cards_that_do_something_are_offered() -> void:
	var sim := _sim({
		"turrets": Fixtures.card("damage", 0.1),
		"gun_only": Fixtures.card("damage", 0.1, {"target": "gun"}),
		"hero": Fixtures.card("damage", 0.1, {"target": "character"}),
		"heal": Fixtures.card("zone_repair", 0.5, {"target": "zone"}),
		"armor": Fixtures.card("zone_max_hp", 50, {"target": "zone"}),
	})
	var ids := sim.card_weights().keys()
	ids.sort()
	check_eq(ids, ["armor", "hero", "new:gun", "new:ice", "new:zap"], "no turret yet")
	sim.apply_card("new:gun")
	sim.zone_hp = 50.0
	ids = sim.card_weights().keys()
	for expected in ["turrets", "gun_only", "heal", "level:gun", "new:zap"]:
		check(expected in ids, expected)
	check(not "new:gun" in ids, "one of each turret")


func test_slots_and_levels_limit_turret_cards() -> void:
	var sim := _sim()
	sim.apply_card("new:gun")
	sim.apply_card("new:zap")
	check(not sim.card_weights().has("new:ice"), "both open platforms are taken")
	sim.apply_card("level:gun")
	sim.apply_card("level:gun")
	check_eq(sim.towers[0].level, 3, "max level")
	check(not sim.card_weights().has("level:gun"), "cannot go further")


func test_max_stacks() -> void:
	var sim := _sim({"hero": Fixtures.card("damage", 0.1, {"target": "character", "max_stacks": 2})})
	sim.apply_card("hero")
	check(sim.card_weights().has("hero"), "one more")
	sim.apply_card("hero")
	check(not sim.card_weights().has("hero"), "used up")


func test_card_with_gain_and_cost() -> void:
	var sim := _sim({"twin": {"rarity": "rare", "target": "gun",
			"effects": [{"stat": "projectiles", "value": 1}, {"stat": "damage", "value": -0.2}]}})
	sim.apply_card("twin")
	sim.apply_card("new:gun")
	check_eq(sim.towers[0].stats().projectiles, 2, "one more shot")
	check_near(sim.towers[0].stats().damage, 8.0, "less damage, also on turrets built later")


func test_zone_cards() -> void:
	var sim := _sim({"armor": Fixtures.card("zone_max_hp", 50, {"target": "zone"}),
			"heal": Fixtures.card("zone_repair", 0.5, {"target": "zone"})})
	sim.zone_hp = 20.0
	sim.apply_card("armor")
	check_near(sim.zone_max_hp, 150.0, "more max")
	check_near(sim.zone_hp, 70.0, "and the extra hp")
	sim.apply_card("heal")
	sim.apply_card("heal")
	check_near(sim.zone_hp, 150.0, "capped at max")


func test_level_up_pauses_until_a_card_is_chosen() -> void:
	var sim := _sim()
	sim.add_xp(25)
	check_eq(sim.level, 3, "two levels from 25 xp")
	sim.step()
	check_eq(sim.phase, GameSim.Phase.CHOOSING, "paused")
	var clock := sim.time
	sim.step()
	check_near(sim.time, clock, "clock stopped")
	check(sim.offer.any(func(id: String) -> bool: return id.begins_with("new:")),
			"first choice includes a turret: %s" % [sim.offer])
	check(not sim.choose_card(5), "bad index")
	check(sim.choose_card(0), "first card")
	check_eq(sim.phase, GameSim.Phase.CHOOSING, "second level is still waiting")
	check(sim.choose_card(0), "second card")
	check_eq(sim.phase, GameSim.Phase.PLAYING, "resumed")


func test_level_cap() -> void:
	var sim := _sim()
	sim.add_xp(100000)
	check_eq(sim.level, 5, "cap")
	check_eq(sim.xp, 0, "bar empty at the cap")

extends TestCase
## What happens when turrets and the character hit.


func _sim(level := {}, tower_overrides := {}, character := {}) -> GameSim:
	var sim := Fixtures.sim({"towers": {"gun": Fixtures.tower(level, tower_overrides)},
			"enemies": {"grunt": Fixtures.enemy({"hp": 1000, "speed": 1})},
			"base": Fixtures.base(character)})
	sim.apply_card("new:gun")
	return sim


func _place(sim: GameSim, at: Vector2, overrides := {}) -> Enemy:
	return sim.spawn_enemy("grunt", at, overrides)


func test_weakness_and_resistance() -> void:
	var sim := _sim({}, {"damage_type": "laser"})
	var weak := _place(sim, Vector2(360, 600), {"damage_taken": {"laser": 1.5}})
	sim.step()
	check_near(weak.hp, 985.0, "+50%")
	check_near(sim.hits[0].affinity, 1.5, "reported to the view")
	weak.alive = false
	sim.towers[0].cooldown_left = 0.0
	var tough := _place(sim, Vector2(360, 600), {"damage_taken": {"laser": 0.6}})
	sim.step()
	check_near(tough.hp, 994.0, "-40%")


func test_extra_projectiles_spread_over_targets() -> void:
	var sim := _sim({"projectiles": 3})
	var low := _place(sim, Vector2(360, 700))
	var high := _place(sim, Vector2(360, 400))
	sim.step()
	check_near(low.hp, 980.0, "two shots on the first target")
	check_near(high.hp, 990.0, "one on the second")


func test_splash_damages_neighbours() -> void:
	var sim := _sim({"splash": 60})
	var stack := [_place(sim, Vector2(360, 600)), _place(sim, Vector2(380, 600))]
	var far := _place(sim, Vector2(360, 300))
	sim.step()
	for enemy: Enemy in stack:
		check_near(enemy.hp, 990.0, "in the blast")
	check_near(far.hp, 1000.0, "outside")


func test_chain_jumps_with_falloff() -> void:
	var sim := _sim({"damage": 100, "chains": 2, "chain_range": 60})
	var line := [_place(sim, Vector2(360, 600)), _place(sim, Vector2(360, 560)),
			_place(sim, Vector2(360, 520)), _place(sim, Vector2(360, 480))]
	sim.step()
	check_near(line[0].hp, 900.0, "target")
	check_near(line[1].hp, 930.0, "first jump")
	check_near(line[2].hp, 951.0, "second jump")
	check_near(line[3].hp, 1000.0, "no third jump")
	check_eq(sim.arcs[0].size(), 3, "points for the view")


func test_bonus_against_ranged_enemies() -> void:
	var sim := _sim({"ranged_multiplier": 2.0})
	var shooter := _place(sim, Vector2(360, 600),
			{"attack": {"type": "ranged", "damage": 1, "interval": 9, "stop_y": 600}})
	sim.step()
	check_near(shooter.hp, 980.0, "double")


func test_beam_burns_for_its_duration_then_cools_down() -> void:
	var sim := _sim({"damage": 100, "duration": 1.0, "cooldown": 2.0},
			{"beam": true, "damage_type": "laser"})
	var enemy := _place(sim, Vector2(360, 500))
	Fixtures.run_for(sim, 2.0)
	check_near(enemy.hp, 900.0, "one second of beam", 0.5)
	Fixtures.run_for(sim, 2.5)
	check_near(enemy.hp, 800.0, "second beam after the cooldown", 0.5)


func test_beam_moves_on_when_its_target_dies() -> void:
	var sim := _sim({"damage": 100, "duration": 3.0}, {"beam": true})
	var first := _place(sim, Vector2(360, 700), {"hp": 50})
	var second := _place(sim, Vector2(360, 400))
	Fixtures.run_for(sim, 2.0)
	check(not first.alive, "killed")
	check(second.hp < 900.0, "beam moved to the other one, hp %s" % second.hp)


func test_aiming_shoots_straight_at_the_finger() -> void:
	var sim := _sim({"range": 1}, {}, {"range": 2000, "projectile_speed": 900})
	var in_line := _place(sim, Vector2(200, 700))
	var elsewhere := _place(sim, Vector2(600, 900))
	sim.aim_at(Vector2(200, 700))
	Fixtures.run_for(sim, 1.0)
	check(in_line.hp < 1000.0, "hit the one being aimed at")
	check_near(elsewhere.hp, 1000.0, "ignored the automatic target")
	sim.stop_aim()
	Fixtures.run_for(sim, 1.0)
	check(elsewhere.hp < 1000.0, "back to automatic: lowest first")


func test_zone_loses_hp_and_run_is_lost() -> void:
	var sim := Fixtures.sim()
	for i in 11:
		sim.spawn_enemy("grunt", Vector2(100, 989))
	sim.step()
	check_near(sim.zone_hp, 0.0, "no negative hp")
	check_eq(sim.phase, GameSim.Phase.LOST, "lost")
	check_eq(sim.enemies.size(), 0, "crashed enemies removed")


func test_damage_report_counts_only_hit_points_removed() -> void:
	var sim := _sim({"damage": 5000})
	_place(sim, Vector2(360, 600))
	sim.step()
	check_near(sim.damage_dealt.gun, 1000.0, "no overkill")
	check_eq(sim.kills, 1, "kill counted")


func test_split_beam_picks_up_a_second_target() -> void:
	var sim := _sim({"damage": 100, "duration": 3.0, "projectiles": 2}, {"beam": true})
	_place(sim, Vector2(360, 700))
	Fixtures.run_for(sim, 0.5)
	var late := _place(sim, Vector2(360, 400))
	Fixtures.run_for(sim, 1.0)
	check(late.hp < 1000.0, "the second beam found it, hp %s" % late.hp)


func test_a_penalty_never_leaves_a_weapon_without_shots() -> void:
	var sim := Fixtures.sim({"cards": Fixtures.cards({"jam": Fixtures.card("projectiles", -2)})})
	sim.apply_card("new:gun")
	sim.apply_card("jam")
	check_eq(sim.towers[0].stats().projectiles, 1, "at least one")


func test_aiming_at_the_character_itself_still_shoots_away() -> void:
	var sim := _sim({"range": 1}, {}, {"range": 2000, "projectile_speed": 900})
	sim.aim_at(sim.character.position)
	Fixtures.run_for(sim, 5.0)
	check(sim.projectiles.size() < 5, "shots leave the screen, %d alive" % sim.projectiles.size())


func test_a_health_penalty_cannot_end_the_run() -> void:
	var sim := Fixtures.sim({"cards": Fixtures.cards(
			{"glass": Fixtures.card("zone_max_hp", -500, {"target": "zone"})})})
	sim.apply_card("glass")
	check_near(sim.zone_max_hp, 1.0, "floor")
	check_near(sim.zone_hp, 1.0, "still standing")

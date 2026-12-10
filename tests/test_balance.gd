extends TestCase


func _run(strategy: String, won: bool, time: float, choices := [], turrets := []) -> Dictionary:
	return {"strategy": strategy, "won": won, "time": time, "level": 10, "zone": 1.0 if won else 0.0,
			"choices": choices, "turrets": turrets, "damage": {"gun": 75.0, "character": 25.0}}


func test_totals_and_strategies() -> void:
	var runs := [_run("random", true, 100.0), _run("random", false, 50.0),
			_run("turrets", true, 100.0)]
	check_near(BalanceReport.totals(runs).win_rate, 2.0 / 3.0, "win rate")
	check_near(BalanceReport.by_strategy(runs).random.time, 75.0, "average time")


func test_card_effect_compares_taken_with_passed_over() -> void:
	var took_a := [{"offer": ["a", "b"], "picked": "a"}]
	var took_b := [{"offer": ["a", "b"], "picked": "b"}]
	var runs: Array = []
	for i in 40:
		runs.append(_run("random", true, 100.0, took_a))
		runs.append(_run("random", false, 50.0, took_b))
		# Other strategies choose with a bias and must not count.
		runs.append(_run("turrets", false, 0.0, took_a))
	var cards := BalanceReport.cards(runs, 100.0)
	check_eq(cards.a.offered, 80, "only random runs")
	check_near(cards.a.delta, 0.75, "winning score 1.0 against 0.25")
	check_eq(cards.a.verdict, "MUY FUERTE", "strong")
	check_eq(cards.b.verdict, "MUY DÉBIL", "weak")
	check_eq(BalanceReport.verdict(0.5, 3), "pocos datos", "small sample")


func test_turret_damage_share() -> void:
	var runs := [_run("focus_gun", true, 100.0, [], ["gun"]), _run("focus_zap", false, 10.0)]
	var turrets := BalanceReport.turrets(runs, ["gun", "zap"])
	check_near(turrets.gun.damage_share, 0.75, "share when present")
	check_near(turrets.gun.win_rate_vs_average, 0.5, "above the focus average")
	check_eq(turrets.zap.runs_with_it, 0, "never built")


func test_bot_finishes_a_run_and_is_repeatable() -> void:
	var data := GameData.load_files("stage_01")
	var first := Bot.new().play(data, "turrets", 4)
	check(first.won or first.zone <= 0.0, "finished")
	check(not first.choices.is_empty(), "chose cards")
	var again := Bot.new().play(data, "turrets", 4)
	check_eq([again.time, again.level, again.kills], [first.time, first.level, first.kills], "same")


func test_focus_strategy_takes_its_turret() -> void:
	var sim := GameSim.new(GameData.load_files("stage_01"), 1)
	sim.phase = GameSim.Phase.CHOOSING
	sim.offer = ["marksman", "new:pulse", "new:laser"] as Array[String]
	var bot := Bot.new()
	bot._strategy = "focus_laser"
	check_eq(bot.pick(sim), 2, "the laser")


func test_expected_tree_grows_with_the_cores_spent() -> void:
	var none := Bot.bonuses_for(0)
	check_eq(none.locked, ["missile", "laser"], "nothing bought")
	var rich := Bot.bonuses_for(100000)
	check_eq([rich.slots, rich.locked], [2, []], "everything bought")

extends TestCase


func _report(parts: Dictionary) -> String:
	return "\n".join(Fixtures.data(parts).errors)


func test_shipped_data_is_valid() -> void:
	var data := GameData.load_files("stage_01")
	check_eq("\n".join(data.errors), "", "no validation errors")
	check_eq(data.towers.size(), 6, "turret count")
	check_eq(data.enemies.size(), 7, "enemy count, with both bosses")
	check_eq(data.base.slots.size(), 6, "platforms")
	check(data.cards.cards.size() >= 30, "about thirty cards")


func test_fixtures_are_valid() -> void:
	check_eq(_report({}), "", "valid")


func test_missing_file_is_reported() -> void:
	var data := GameData.load_files("no_such_stage")
	check("no_such_stage" in "\n".join(data.errors), "error names the file")


func test_rejects_bad_enemies() -> void:
	var bad := Fixtures.enemy({"hp": -5, "boss": "false", "color": 5,
			"damage_taken": {"plasma": 1.5}, "attack": {"type": "bite"}})
	var report := _report({"enemies": {"grunt": bad}})
	for expected in ["hp", "boss", "color", "unknown damage type plasma", "attack needs a type"]:
		check(expected in report, expected + " reported")


func test_ranged_attack_needs_interval_and_stop() -> void:
	var report := _report({"enemies": {"grunt": Fixtures.enemy(),
			"gunner": Fixtures.enemy({"attack": {"type": "ranged", "damage": 5}})}})
	check("interval" in report and "stop_y" in report, report)


func test_rejects_bad_turrets() -> void:
	var gun := Fixtures.tower({}, {"damage_type": "magic"})
	gun.levels.pop_back()
	var report := _report({"towers": {"gun": gun, "ray": Fixtures.tower({}, {"beam": true})}})
	check("damage_type" in report, "unknown type")
	check("needs 3 levels" in report, "level count")
	check("duration" in report, "a beam needs a duration")


func test_rejects_bad_cards() -> void:
	var report := _report({"cards": Fixtures.cards({
		"a": Fixtures.card("teleport", 1.0),
		"b": Fixtures.card("damage", 1.0, {"target": "laser"}),
		"c": Fixtures.card("damage", 1.0, {"rarity": "mythic"}),
		"d": Fixtures.card("damage", 1.0, {"target": "zone"}),
		"e": {"rarity": "common", "effects": []},
	})})
	for expected in ["card a: unknown stat", "card b: unknown target", "card c: unknown rarity",
			"card d: unknown stat", "card e: needs effects"]:
		check(expected in report, expected)


func test_rejects_bad_stage() -> void:
	check("slots" in _report({"stage": Fixtures.stage({"slots": 9})}), "too many slots")
	check("unknown type" in _report(
			{"stage": Fixtures.stage({"bosses": [{"level": 2, "type": "dragon"}]})}), "boss")
	check("min_time" in _report(
			{"enemies": {"late": Fixtures.enemy({"min_time": 30})}}), "nothing at the start")


func test_every_campaign_stage_and_mode_is_valid() -> void:
	var ids: Array = Progression.load_defs().stages.duplicate()
	ids.append_array(["endless", "daily"])
	for id: String in ids:
		var data := GameData.load_files(id)
		check(data.is_valid(), "%s: %s" % [id, "; ".join(data.errors)])

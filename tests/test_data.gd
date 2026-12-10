extends TestCase


func test_shipped_data_is_valid() -> void:
	var data := GameData.load_files("map_01")
	check_eq("\n".join(data.errors), "", "no validation errors")
	check_eq(data.towers.size(), 2, "tower count")
	check_eq(data.enemies.size(), 3, "enemy count")


func test_missing_file_is_reported() -> void:
	var data := GameData.load_files("no_such_map")
	check(not data.is_valid(), "invalid")
	check("no_such_map" in "\n".join(data.errors), "error names the file")


func test_fixtures_are_valid() -> void:
	check(Fixtures.data().is_valid(), "valid")


func test_rejects_missing_and_negative_values() -> void:
	var bad_enemy := Fixtures.enemy({"hp": -5})
	bad_enemy.erase("speed")
	var data := Fixtures.data({"grunt": bad_enemy})
	var report := "\n".join(data.errors)
	check("hp" in report, "negative hp reported")
	check("speed" in report, "missing speed reported")


func test_rejects_wrong_level_count() -> void:
	var data := Fixtures.data({}, {"gun": {"levels": [Fixtures.level()]}})
	check(not data.is_valid(), "one level is not enough")


func test_rejects_bad_path() -> void:
	var data := Fixtures.data({}, {}, {}, Fixtures.map({"path": [[0, 0], [1]]}))
	check(not data.is_valid(), "point without y")


func test_rejects_wrong_typed_flags_and_colors() -> void:
	var enemy := Fixtures.enemy({"flying": "false", "boss": "false", "color": 5})
	var tower := Fixtures.tower()
	tower["hits_air"] = "false"
	tower["color"] = "not a color"
	var report := "\n".join(Fixtures.data({"grunt": enemy}, {"gun": tower}).errors)
	for expected in ["enemy grunt: flying", "enemy grunt: boss", "enemy grunt: color",
			"tower gun: hits_air", "tower gun: color"]:
		check(expected in report, expected + " reported")


func test_rejects_waves_that_would_be_empty() -> void:
	var too_poor := Fixtures.data({}, {}, Fixtures.waves({"budget_base": 5}))
	check("budget_base" in "\n".join(too_poor.errors), "cannot afford any enemy")
	var shrinking := Fixtures.data({}, {}, Fixtures.waves({"budget_growth": 0.5}))
	check("budget_growth" in "\n".join(shrinking.errors), "budget shrinks")


func test_requires_an_enemy_for_wave_one() -> void:
	var data := Fixtures.data({"late": Fixtures.enemy({"min_wave": 3})})
	check(not data.is_valid(), "wave 1 would be empty")

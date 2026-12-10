extends TestCase


## A path nothing has used yet, so every test starts without files.
func _path(name: String) -> String:
	var path := "user://test_%s_%d.json" % [name, Time.get_ticks_usec()]
	check(not FileAccess.file_exists(path), "fresh path")
	return path


func _write_text(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _cleanup(path: String) -> void:
	for suffix in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(path + suffix):
			DirAccess.remove_absolute(path + suffix)


func test_missing_file_is_a_new_game() -> void:
	var save := SaveGame.load_from(_path("missing"))
	check_eq(save.cores, 0, "no cores")
	check(save.stages_won.is_empty(), "no stages")


func test_round_trip() -> void:
	var path := _path("round")
	var save := SaveGame.load_from(path)
	save.cores = 120
	save.tree = {"slot_5": 1}
	save.stages_won.append("stage_01")
	save.daily_date = "2026-12-10"
	save.daily_best = 321
	check(save.write(), "written")
	var loaded := SaveGame.load_from(path)
	check_eq(loaded.cores, 120, "cores")
	check_eq(loaded.tree, {"slot_5": 1}, "tree")
	check_eq(loaded.stages_won, ["stage_01"] as Array[String], "stages")
	check_eq([loaded.daily_date, loaded.daily_best], ["2026-12-10", 321], "daily")
	_cleanup(path)


func test_damaged_file_falls_back_to_the_backup() -> void:
	var path := _path("damaged")
	var save := SaveGame.load_from(path)
	save.cores = 10
	save.write()
	save.cores = 20
	save.write()
	_write_text(path, "{\"version\": 1, \"cor")
	var recovered := SaveGame.load_from(path)
	check_eq(recovered.cores, 10, "from the backup")
	recovered.write()
	_write_text(path, "")
	check_eq(SaveGame.load_from(path).cores, 10, "the damaged file never became the backup")
	_cleanup(path)


func test_a_save_interrupted_between_renames_is_recovered() -> void:
	var path := _path("interrupted")
	_write_text(path + ".bak", JSON.stringify({"version": 1, "cores": 10}))
	_write_text(path + ".tmp", JSON.stringify({"version": 1, "cores": 30}))
	check_eq(SaveGame.load_from(path).cores, 30, "the complete new file wins")
	_write_text(path + ".tmp", "{\"version\": 1, \"cor")
	check_eq(SaveGame.load_from(path).cores, 10, "a half-written one is skipped")
	_cleanup(path)


func test_old_or_odd_fields_use_defaults() -> void:
	var path := _path("old")
	_write_text(path, JSON.stringify({"version": 0, "cores": 7, "tree": "none",
			"stages_won": [3, "stage_02"]}))
	var save := SaveGame.load_from(path)
	check_eq(save.cores, 7, "kept")
	check(save.tree.is_empty(), "wrong type ignored")
	check_eq(save.stages_won, ["stage_02"] as Array[String], "only valid ids")
	check_eq(save.daily_best, 0, "missing field")
	_cleanup(path)


func test_newer_version_is_not_overwritten() -> void:
	var path := _path("newer")
	var text := JSON.stringify({"version": 99, "cores": 5})
	_write_text(path, text)
	var save := SaveGame.load_from(path)
	save.cores = 0
	check(not save.write(), "refused")
	check_eq(FileAccess.get_file_as_string(path), text, "untouched")
	_cleanup(path)

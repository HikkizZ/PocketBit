extends TestCase
## data/art.json must cover everything the game can show or play.


func test_every_turret_and_enemy_has_art() -> void:
	var art := Art.load_file()
	var data := GameData.load_files("stage_01")
	for id: String in data.towers:
		check(art.towers.has(id), "turret " + id)
		check(art.sounds.has("shot_" + id), "sound of " + id)
	for id: String in data.enemies:
		check(art.enemies.has(id), "enemy " + id)
	check(art.sounds.has("shot_character"), "sound of the character")


func test_every_listed_file_exists() -> void:
	var art := Art.load_file()
	var files := art.files()
	check(files.size() > 20, "found the files")
	for path in files:
		check(ResourceLoader.exists(path), path)


func test_every_sound_the_game_plays_is_listed() -> void:
	var art := Art.load_file()
	for sound: String in ["blast", "death", "boss_death", "zone_hit", "level_up", "card", "click",
			"won", "lost"]:
		check(art.sounds.has(sound), sound)


## A boss explosion lasts two seconds; the shots after it must not cut it off.
func test_long_sounds_keep_a_voice_of_their_own() -> void:
	var sfx := Sfx.new()
	var own := sfx.voice_for("boss_death")
	for i in Sfx.VOICES * 2:
		check(sfx.voice_for("shot_pulse") != own, "shots never take it")
	check(sfx.voice_for("boss_death") == own, "always the same one")
	sfx.free()

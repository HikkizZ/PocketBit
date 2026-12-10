extends Node2D
## The app: switches between the menu and a match, and keeps the save.

## Replaced by the play-through script, so it never touches real progress.
var save_path := SaveGame.PATH
var progression: Progression
var menu: Menu
var game: Match
var sfx := Sfx.new()

var _mode := ""  # "campaign", "endless" or "daily"
var _stage_id := ""
var _date := ""


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#0d1020"))
	# The back button navigates instead of closing the app.
	get_tree().quit_on_go_back = false
	add_child(sfx)
	progression = Progression.new(Progression.load_defs(), SaveGame.load_from(save_path))
	_open_menu("home")


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_GO_BACK_REQUEST:
		return
	if game != null:
		game.toggle_pause()
	elif menu.screen != "home":
		menu.open("home")
	else:
		get_tree().quit()


func _open_menu(screen: String) -> void:
	_close_match()
	menu = Menu.new()
	add_child(menu)
	menu.setup(progression)
	menu.open(screen)
	menu.stage_chosen.connect(_start.bind("campaign"))
	menu.endless_chosen.connect(_start.bind("endless", "endless"))
	menu.daily_chosen.connect(_start.bind("daily", "daily"))
	menu.purchased.connect(progression.save.write)
	menu.clicked.connect(sfx.play.bind("click"))


func _start(stage_id: String, mode: String) -> void:
	var data := GameData.load_files(stage_id)
	if not data.is_valid():
		push_error("Invalid game data:\n" + "\n".join(data.errors))
		return
	_mode = mode
	_stage_id = stage_id
	_date = Time.get_date_string_from_system()
	var run_seed := Progression.daily_seed(_date) if mode == "daily" else randi()

	_close_match()
	if menu != null:
		menu.queue_free()
		menu = null
	game = Match.new()
	game.setup(GameSim.new(data, run_seed, progression.run_bonuses()), _title(), sfx)
	add_child(game)
	game.ended.connect(_record_run)
	game.restart_requested.connect(_start.bind(stage_id, mode))
	game.exit_requested.connect(_open_menu.bind("stages" if mode == "campaign" else "home"))


func _close_match() -> void:
	if game != null:
		game.queue_free()
		game = null


func _title() -> String:
	match _mode:
		"endless":
			return tr("MENU_ENDLESS")
		"daily":
			return tr("MENU_DAILY")
	return tr("STAGE") % (_stage_index() + 1)


func _stage_index() -> int:
	return maxi(progression.defs.stages.find(_stage_id), 0)


## Saves what the finished run earned and shows it on the end screen.
func _record_run() -> void:
	var sim := game.sim
	var won := sim.phase == GameSim.Phase.WON
	var cores := progression.reward(sim.kills, sim.time, won, _stage_index())
	progression.save.cores += cores
	var lines: Array[String] = [tr("CORES_EARNED") % cores]
	match _mode:
		"campaign":
			if won:
				progression.record_win(_stage_id)
		"endless":
			progression.save.best_endless = maxf(progression.save.best_endless, sim.time)
		"daily":
			var points := Progression.score(sim)
			lines.append(tr("SCORE") % points)
			if progression.record_daily(_date, points):
				lines.append(tr("NEW_BEST"))
	progression.save.write()
	game.hud.set_result("\n".join(lines))

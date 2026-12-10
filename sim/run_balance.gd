extends SceneTree
## Headless balance run, spread over all cores:
##   godot --headless --path . -s sim/run_balance.gd -- --runs 200 --stages stage_01,stage_02
## --runs is per strategy and stage. Writes report.json and CSV files to --out.
## Each campaign stage is played with the tree a player would have bought by then:
## --cores-per-stage times the number of stages before it.

var _jobs: Array = []
var _results: Array = []
var _bonuses: Dictionary = {}


func _initialize() -> void:
	var options := _options({"runs": "100", "seed": "1", "stages": "stage_01", "out": "sim/reports",
			"cores-per-stage": "180"})
	var campaign: Array = Progression.load_defs().stages
	var started := Time.get_ticks_msec()
	var report := {}
	for stage_id: String in options.stages.split(","):
		var data := GameData.load_files(stage_id)
		if not data.is_valid():
			printerr("\n".join(data.errors))
			quit(1)
			return
		_bonuses = Bot.bonuses_for(int(options["cores-per-stage"]) * maxi(campaign.find(stage_id), 0))
		var runs := _play_all(data, stage_id, int(options.runs), int(options.seed))
		report[stage_id] = {
			"total": BalanceReport.totals(runs),
			"strategies": BalanceReport.by_strategy(runs),
			"turrets": BalanceReport.turrets(runs, data.towers.keys()),
			"cards": BalanceReport.cards(runs, data.stage.duration),
		}
		_print_stage(stage_id, report[stage_id])
	_write(report, options.out)
	print("\nTiempo: %.0f s en %d hilos. Informe en %s" % [
			(Time.get_ticks_msec() - started) / 1000.0, OS.get_processor_count(), options.out])
	quit()


func _options(defaults: Dictionary) -> Dictionary:
	var args := OS.get_cmdline_user_args()
	for i in range(0, args.size() - 1, 2):
		defaults[args[i].trim_prefix("--")] = args[i + 1]
	return defaults


func _play_all(data: GameData, stage_id: String, runs: int, first_seed: int) -> Array:
	_jobs.clear()
	for strategy: String in Bot.strategies(data):
		for i in runs:
			_jobs.append({"stage": stage_id, "strategy": strategy, "seed": first_seed + i})
	_results.clear()
	_results.resize(_jobs.size())
	var group := WorkerThreadPool.add_group_task(_play_one, _jobs.size(), -1, true)
	WorkerThreadPool.wait_for_group_task_completion(group)
	return _results


## Runs on a worker thread: every job loads its own data and writes only its slot.
func _play_one(index: int) -> void:
	var job: Dictionary = _jobs[index]
	_results[index] = Bot.new().play(GameData.load_files(job.stage), job.strategy, job.seed,
			_bonuses.duplicate(true))


func _print_stage(stage_id: String, stage: Dictionary) -> void:
	var total: Dictionary = stage.total
	print("\n== %s: %d partidas, victorias %.0f%%, tiempo medio %s, nivel medio %.1f" % [
			stage_id, total.runs, total.win_rate * 100.0, _clock(total.time), total.level])
	print("\nEstrategia        victorias  tiempo  nivel")
	for strategy: String in stage.strategies:
		var s: Dictionary = stage.strategies[strategy]
		print("%-18s %7.0f%%  %6s  %5.1f" % [strategy, s.win_rate * 100.0, _clock(s.time), s.level])
	print("\nTorreta    daño cuando está  victorias si se prioriza  contra la media")
	for id: String in stage.turrets:
		var t: Dictionary = stage.turrets[id]
		print("%-10s %15.0f%%  %23.0f%%  %+14.0f" % [id, t.damage_share * 100.0,
				t.focus_win_rate * 100.0, t.win_rate_vs_average * 100.0])
	print("\nCarta               ofrecida  elegida  efecto  juicio")
	var ids: Array = stage.cards.keys()
	ids.sort_custom(func(a: String, b: String) -> bool:
		return stage.cards[a].delta > stage.cards[b].delta)
	for id: String in ids:
		var c: Dictionary = stage.cards[id]
		print("%-19s %8d %8d %+7.3f  %s" % [id, c.offered, c.picked, c.delta, c.verdict])


func _write(report: Dictionary, out_dir: String) -> void:
	var dir := out_dir if out_dir.is_absolute_path() else "res://".path_join(out_dir)
	DirAccess.make_dir_recursive_absolute(dir)
	FileAccess.open(dir.path_join("report.json"), FileAccess.WRITE).store_string(
			JSON.stringify(report, "\t"))
	for table: String in ["strategies", "turrets", "cards"]:
		var file := FileAccess.open(dir.path_join(table + ".csv"), FileAccess.WRITE)
		var header_written := false
		for stage_id: String in report:
			for id: String in report[stage_id][table]:
				var row: Dictionary = report[stage_id][table][id]
				if not header_written:
					file.store_csv_line(PackedStringArray(["stage", "id"] + row.keys()))
					header_written = true
				file.store_csv_line(PackedStringArray([stage_id, id]
						+ row.values().map(func(v: Variant) -> String: return str(v))))


func _clock(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]

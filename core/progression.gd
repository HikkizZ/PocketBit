class_name Progression
extends RefCounted
## What the permanent tree costs and gives, and what a finished run earns.

var defs: Dictionary  # data/meta.json
var save: SaveGame


func _init(meta_defs: Dictionary, save_game: SaveGame) -> void:
	defs = meta_defs
	save = save_game


static func load_defs(path := "res://data/meta.json") -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(path))


func level_of(id: String) -> int:
	return mini(save.tree.get(id, 0), defs.tree[id].costs.size())


## Price of the next level, or -1 when the node is complete.
func cost_of(id: String) -> int:
	var level := level_of(id)
	var costs: Array = defs.tree[id].costs
	return int(costs[level]) if level < costs.size() else -1


func is_available(id: String) -> bool:
	var required: String = defs.tree[id].get("requires", "")
	return required.is_empty() or level_of(required) > 0


func can_buy(id: String) -> bool:
	var cost := cost_of(id)
	return cost >= 0 and save.cores >= cost and is_available(id)


func buy(id: String) -> bool:
	if not can_buy(id):
		return false
	save.cores -= cost_of(id)
	save.tree[id] = level_of(id) + 1
	return true


## What the tree gives to a run, in the form GameSim takes.
func run_bonuses() -> Dictionary:
	var locked: Array = defs.locked_towers.duplicate()
	var bonuses := {"slots": 0, "zone_hp": 0.0, "xp": 0.0, "stats": [], "locked": locked}
	for id: String in defs.tree:
		var level := level_of(id)
		if level == 0:
			continue
		var effect: Dictionary = defs.tree[id].effect
		match effect.type:
			"unlock":
				locked.erase(effect.tower)
			"slot":
				bonuses.slots += level
			"zone_hp":
				bonuses.zone_hp += effect.value * level
			"xp":
				bonuses.xp += effect.value * level
			"stat":
				bonuses.stats.append({"stat": effect.stat, "target": effect.target,
						"value": effect.value * level})
	return bonuses


## Cores for a run. `stage_index` counts from 0; later stages pay more.
func reward(kills: int, seconds: float, won: bool, stage_index: int) -> int:
	var rewards: Dictionary = defs.rewards
	var amount: float = kills * rewards.per_kill + seconds / 60.0 * rewards.per_minute
	if won:
		amount += rewards.win_bonus
	amount *= 1.0 + rewards.stage_bonus * stage_index
	for id: String in defs.tree:
		var effect: Dictionary = defs.tree[id].effect
		if effect.type == "cores":
			amount *= 1.0 + effect.value * level_of(id)
	return roundi(amount)


## Seed shared by every run of the same day ("YYYY-MM-DD").
static func daily_seed(date: String) -> int:
	return hash("daily:" + date)


## Points of a daily run: kills and seconds survived, plus the health left on a win.
static func score(sim: GameSim) -> int:
	var points := sim.kills * 10 + int(sim.time)
	if sim.phase == GameSim.Phase.WON:
		points += int(sim.zone_hp)
	return points


## Keeps the best score of `date`; true when this one is the new best.
func record_daily(date: String, points: int) -> bool:
	if save.daily_date != date:
		save.daily_date = date
		save.daily_best = 0
	if points <= save.daily_best:
		return false
	save.daily_best = points
	return true


func is_endless_open() -> bool:
	return defs.endless_after in save.stages_won


## A stage is open when it is the first or the one before it has been won.
func is_stage_open(stage_ids: Array, index: int) -> bool:
	return index == 0 or stage_ids[index - 1] in save.stages_won


func record_win(stage_id: String) -> void:
	if not stage_id in save.stages_won:
		save.stages_won.append(stage_id)

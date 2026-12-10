class_name BalanceReport
extends RefCounted
## Turns the results of many bot runs into the numbers used to tune the game.

## Fewer samples than this and a difference is noise.
const MIN_SAMPLES := 30
## Score difference that marks something as too strong or too weak.
const FLAG := 0.05


## How well a run went, from 0 to 1: time survived and health left.
static func score(run: Dictionary, duration: float) -> float:
	return (minf(run.time / duration, 1.0) + run.zone) / 2.0


## Win rate and averages of a group of runs.
static func totals(runs: Array) -> Dictionary:
	var result := {"runs": runs.size(), "win_rate": 0.0, "time": 0.0, "level": 0.0}
	for run: Dictionary in runs:
		result.win_rate += float(run.won) / runs.size()
		result.time += run.time / runs.size()
		result.level += float(run.level) / runs.size()
	return result


static func by_strategy(runs: Array) -> Dictionary:
	var groups := {}
	for run: Dictionary in runs:
		groups.get_or_add(run.strategy, []).append(run)
	for strategy: String in groups:
		groups[strategy] = totals(groups[strategy])
	return groups


## For each card: how often it is taken when offered, and how much better the run goes
## when it is taken than when it was offered and passed over. Only the random runs
## count: there the choice is a coin toss, so the difference is the card's doing.
static func cards(runs: Array, duration: float) -> Dictionary:
	var stats := {}
	for run: Dictionary in runs:
		if run.strategy != "random":
			continue
		var value := score(run, duration)
		for choice: Dictionary in run.choices:
			for id: String in choice.offer:
				var entry: Dictionary = stats.get_or_add(id,
						{"offered": 0, "picked": 0, "taken_score": 0.0, "passed_score": 0.0})
				entry.offered += 1
				if id == choice.picked:
					entry.picked += 1
					entry.taken_score += value
				else:
					entry.passed_score += value
	var result := {}
	for id: String in stats:
		var entry: Dictionary = stats[id]
		var passed: int = entry.offered - entry.picked
		var delta := 0.0
		if entry.picked > 0 and passed > 0:
			delta = entry.taken_score / entry.picked - entry.passed_score / passed
		result[id] = {"offered": entry.offered, "picked": entry.picked, "delta": delta,
				"verdict": verdict(delta, mini(entry.picked, passed))}
	return result


## For each turret: share of the damage it does and how its focus strategy fares.
static func turrets(runs: Array, type_ids: Array) -> Dictionary:
	var result := {}
	var groups := by_strategy(runs)
	var average := totals(runs.filter(
			func(r: Dictionary) -> bool: return r.strategy.begins_with("focus_")))
	for id: String in type_ids:
		var damage := 0.0
		var share := 0.0
		var with_it := 0
		for run: Dictionary in runs:
			if not id in run.turrets:
				continue
			var total := 0.0
			for dealt: float in run.damage.values():
				total += dealt
			damage = run.damage.get(id, 0.0)
			share += damage / maxf(total, 1.0)
			with_it += 1
		var focus: Dictionary = groups.get("focus_" + id, {"win_rate": 0.0, "time": 0.0})
		result[id] = {"runs_with_it": with_it, "damage_share": share / maxi(with_it, 1),
				"focus_win_rate": focus.win_rate, "focus_time": focus.time,
				"win_rate_vs_average": focus.win_rate - average.win_rate}
	return result


static func verdict(delta: float, samples: int) -> String:
	if samples < MIN_SAMPLES:
		return "pocos datos"
	if delta > FLAG:
		return "MUY FUERTE"
	if delta < -FLAG:
		return "MUY DÉBIL"
	return "ok"

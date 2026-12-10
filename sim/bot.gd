class_name Bot
extends RefCounted
## Plays a whole run through the same commands as the UI. It never aims, so it plays
## a little worse than a person.
##
## Strategies only differ in which card they take:
##   random     any of them (used to measure each card without bias)
##   turrets    new turrets first, then turret levels
##   upgrades   turret levels first, then bonus cards
##   defensive  bastion cards first, then new turrets
##   focus_<id> that turret, its levels and its cards first

const BASIC_STRATEGIES := ["random", "turrets", "upgrades", "defensive"]

var _strategy: String
var _rng := RandomNumberGenerator.new()


static func strategies(data: GameData) -> Array:
	return BASIC_STRATEGIES + data.towers.keys().map(
			func(id: String) -> String: return "focus_" + id)


## Runs to the end and returns a plain summary of the run.
func play(data: GameData, strategy: String, run_seed: int, bonuses := {}) -> Dictionary:
	_strategy = strategy
	_rng.seed = hash([run_seed, strategy])
	var sim := GameSim.new(data, run_seed, bonuses)
	sim.record_events = false
	var choices: Array = []
	while not sim.is_over():
		if sim.phase == GameSim.Phase.CHOOSING:
			var index := pick(sim)
			choices.append({"offer": sim.offer.duplicate(), "picked": sim.offer[index]})
			sim.choose_card(index)
		else:
			sim.step()
	var turrets: Array = []
	for tower in sim.towers:
		if tower != null:
			turrets.append(tower.type_id)
	return {"strategy": strategy, "won": sim.phase == GameSim.Phase.WON, "time": sim.time,
			"level": sim.level, "zone": sim.zone_hp / sim.zone_max_hp, "kills": sim.kills,
			"turrets": turrets, "damage": sim.damage_dealt, "choices": choices}


## Tree bonuses of a player who has spent `cores`, always buying the cheapest node.
static func bonuses_for(cores: int) -> Dictionary:
	var save := SaveGame.new()
	save.cores = cores
	var progression := Progression.new(Progression.load_defs(), save)
	while true:
		var cheapest := ""
		for id: String in progression.defs.tree:
			if progression.can_buy(id) and (cheapest.is_empty()
					or progression.cost_of(id) < progression.cost_of(cheapest)):
				cheapest = id
		if cheapest.is_empty():
			break
		progression.buy(cheapest)
	return progression.run_bonuses()


## Index of the card this strategy takes; ties are broken at random.
func pick(sim: GameSim) -> int:
	var best: Array[int] = []
	var best_score := -1
	for i in sim.offer.size():
		var score := _score(sim, sim.offer[i])
		if score > best_score:
			best_score = score
			best.clear()
		if score == best_score:
			best.append(i)
	return best[_rng.randi() % best.size()]


func _score(sim: GameSim, id: String) -> int:
	var new_turret := id.begins_with(GameSim.NEW_CARD)
	var level_up := id.begins_with(GameSim.LEVEL_CARD)
	var def: Dictionary = {} if new_turret or level_up else sim.data.cards.cards[id]
	match _strategy:
		"random":
			return 0
		"turrets":
			return 3 if new_turret else 2 if level_up else 1
		"upgrades":
			if sim.towers.all(func(t: Tower) -> bool: return t == null):
				return 1 if new_turret else 0
			return 3 if level_up else 2 if not new_turret else 1
		"defensive":
			if def.get("target", "") == "zone":
				return 3
			return 2 if new_turret else 1
	var focus := _strategy.trim_prefix("focus_")
	if id == GameSim.NEW_CARD + focus:
		return 5
	if id == GameSim.LEVEL_CARD + focus:
		return 4
	if def.get("target", "") == focus:
		return 3
	return 2 if new_turret else 1

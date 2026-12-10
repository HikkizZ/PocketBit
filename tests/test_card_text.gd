extends TestCase


func _sim() -> GameSim:
	return GameSim.new(GameData.load_files("stage_01"), 1)


func _keys() -> PackedStringArray:
	var file := FileAccess.open("res://data/i18n/strings.csv", FileAccess.READ)
	var keys := PackedStringArray()
	while not file.eof_reached():
		var row := file.get_csv_line()
		if row.size() == 3:
			keys.append(row[0])
	return keys


func test_every_card_and_turret_has_its_text() -> void:
	var data := _sim().data
	var keys := _keys()
	for id: String in data.cards.cards:
		check("CARD_" + id.to_upper() in keys, "name of card " + id)
		for effect: Dictionary in data.cards.cards[id].effects:
			check("STAT_" + effect.stat.to_upper() in keys, "stat " + effect.stat)
	for id: String in data.towers:
		check("TOWER_" + id.to_upper() in keys, "name of " + id)
		check("DESC_" + id.to_upper() in keys, "description of " + id)


func test_values_are_formatted() -> void:
	check_eq(CardText.format_value("fire_rate", 0.3), "+30%", "percentage")
	check_eq(CardText.format_value("damage", -0.15), "-15%", "cost")
	check_eq(CardText.format_value("projectiles", 1), "+1", "units")


func test_gains_and_costs_are_marked() -> void:
	var card := CardText.describe(_sim(), "twin_barrel")
	check_eq(card.lines.map(func(l: Dictionary) -> bool: return l.good), [true, false], "gain, cost")
	check_eq(card.rarity, "rare", "rarity")


func test_turret_cards() -> void:
	var sim := _sim()
	check_eq(CardText.describe(sim, "new:laser").lines.size(), 2, "description and damage type")
	sim.apply_card("new:arc")
	var upgrade := CardText.describe(sim, "level:arc")
	check(upgrade.lines.size() >= 3, "damage, fire rate and jumps")


func test_every_tree_node_has_its_text() -> void:
	var keys := _keys()
	for id: String in Progression.load_defs().tree:
		check("NODE_" + id.to_upper() in keys, "name of " + id)
		check("NODE_" + id.to_upper() + "_DESC" in keys, "description of " + id)

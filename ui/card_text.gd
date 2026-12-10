class_name CardText
extends RefCounted
## What a card says: {title, subtitle, lines: [{text, good}], rarity}.

## Stats counted in units; the rest are percentages.
const FLAT_STATS := ["projectiles", "chains", "zone_max_hp"]


static func describe(sim: GameSim, id: String) -> Dictionary:
	if id.begins_with(GameSim.NEW_CARD):
		return _new_turret(sim, id.trim_prefix(GameSim.NEW_CARD))
	if id.begins_with(GameSim.LEVEL_CARD):
		return _turret_level(sim, id.trim_prefix(GameSim.LEVEL_CARD))
	var def: Dictionary = sim.data.cards.cards[id]
	var lines: Array = def.effects.map(
			func(e: Dictionary) -> Dictionary: return _line(e.stat, e.value))
	return {"title": _tr("CARD_" + id.to_upper()), "subtitle": _target_name(def.get("target", "")),
			"lines": lines, "rarity": def.rarity}


static func format_value(stat: String, value: float) -> String:
	var shown := value if stat in FLAT_STATS else value * 100.0
	var text := "%+d" % roundi(shown)
	return text if stat in FLAT_STATS else text + "%"


static func _line(stat: String, value: float) -> Dictionary:
	return {"text": _tr("STAT_" + stat.to_upper()) % format_value(stat, value), "good": value > 0}


static func _new_turret(sim: GameSim, type_id: String) -> Dictionary:
	var type_name: String = sim.data.towers[type_id].damage_type
	return {"title": _tower_name(type_id), "subtitle": _tr("NEW_TURRET"), "rarity": "turret",
			"lines": [
				{"text": _tr("DESC_" + type_id.to_upper()), "good": true},
				{"text": _tr("DAMAGE_TYPE") % _tr("TYPE_" + type_name.to_upper()), "good": true},
			]}


static func _turret_level(sim: GameSim, type_id: String) -> Dictionary:
	var next: int = sim.towers[sim.slot_of(type_id)].level + 1
	var levels: Array = sim.data.towers[type_id].levels
	var before: Dictionary = levels[next - 2]
	var after: Dictionary = levels[next - 1]
	var lines: Array = [_line("damage", after.damage / float(before.damage) - 1.0),
			_line("fire_rate", before.cooldown / float(after.cooldown) - 1.0)]
	if after.has("chains"):
		lines.append(_line("chains", after.chains - before.get("chains", 0)))
	if after.has("duration"):
		lines.append(_line("duration", after.duration / float(before.duration) - 1.0))
	return {"title": _tower_name(type_id), "subtitle": _tr("TURRET_LEVEL") % next,
			"lines": lines, "rarity": "turret"}


static func _target_name(target: String) -> String:
	match target:
		"":
			return _tr("TARGET_ALL")
		"character", "zone":
			return _tr("TARGET_" + target.to_upper())
	return _tower_name(target)


static func _tower_name(type_id: String) -> String:
	return _tr("TOWER_" + type_id.to_upper())


static func _tr(key: String) -> String:
	return TranslationServer.translate(key)

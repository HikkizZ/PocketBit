class_name Modifiers
extends RefCounted
## Bonuses collected from cards. A bonus applies to one turret type, to the
## character ("character") or to all turrets ("").

const CHARACTER := "character"

var _bonuses: Dictionary = {}  # [stat, target] -> float


func add(stat: String, target: String, value: float) -> void:
	var key := [stat, target]
	_bonuses[key] = _bonuses.get(key, 0.0) + value


## Bonuses for all turrets do not apply to the character.
func bonus(stat: String, target: String) -> float:
	var total: float = _bonuses.get([stat, target], 0.0)
	if target != CHARACTER and target != "":
		total += _bonuses.get([stat, ""], 0.0)
	return total

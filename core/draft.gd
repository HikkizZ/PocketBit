class_name Draft
extends RefCounted
## Weighted draw of the cards offered at each level up.


## Up to `count` different ids from `weights` (id -> weight). At least one of them
## satisfies `is_wanted` when any candidate does.
static func roll(rng: RandomNumberGenerator, weights: Dictionary, count: int,
		is_wanted: Callable) -> Array[String]:
	var left: Array = weights.keys()
	var picks: Array[String] = []
	while picks.size() < count and not left.is_empty():
		var pick := _weighted(rng, left, weights)
		picks.append(pick)
		left.erase(pick)

	if not picks.is_empty() and not picks.any(is_wanted):
		var wanted := left.filter(is_wanted)
		if not wanted.is_empty():
			picks[rng.randi() % picks.size()] = _weighted(rng, wanted, weights)
	return picks


static func _weighted(rng: RandomNumberGenerator, ids: Array, weights: Dictionary) -> String:
	var total := 0.0
	for id: String in ids:
		total += weights[id]
	var point := rng.randf() * total
	for id: String in ids:
		point -= weights[id]
		if point < 0.0:
			return id
	return ids.back()

class_name SpatialGrid
extends RefCounted
## Buckets enemies by cell so towers only inspect the ones nearby.

var _cell_size: float
var _cells: Dictionary = {}  # Vector2i -> Array[Enemy]


func _init(cell_size := 120.0) -> void:
	_cell_size = cell_size


## Empties the buckets but keeps them allocated for the next tick.
func clear() -> void:
	for bucket: Array in _cells.values():
		bucket.clear()


func insert(enemy: Enemy) -> void:
	var cell := _cell_of(enemy.position)
	if not _cells.has(cell):
		_cells[cell] = []
	_cells[cell].append(enemy)


## Fills `out` with the enemies whose center is within `radius` of `center`.
func query(center: Vector2, radius: float, out: Array[Enemy]) -> void:
	out.clear()
	var low := _cell_of(center - Vector2(radius, radius))
	var high := _cell_of(center + Vector2(radius, radius))
	var radius_squared := radius * radius
	for x in range(low.x, high.x + 1):
		for y in range(low.y, high.y + 1):
			var bucket: Variant = _cells.get(Vector2i(x, y))
			if bucket == null:
				continue
			for enemy: Enemy in bucket:
				if center.distance_squared_to(enemy.position) <= radius_squared:
					out.append(enemy)


func _cell_of(point: Vector2) -> Vector2i:
	return Vector2i((point / _cell_size).floor())

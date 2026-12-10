class_name RoutePath
extends RefCounted
## Polyline enemies walk along, addressed by travelled distance.

var points: PackedVector2Array = []
var length := 0.0
## Distance from the start to each point.
var _marks: PackedFloat32Array = [0.0]


func _init(waypoints: Array) -> void:
	for waypoint: Array in waypoints:
		points.append(Vector2(waypoint[0], waypoint[1]))
	for i in range(1, points.size()):
		length += points[i - 1].distance_to(points[i])
		_marks.append(length)


func position_at(distance: float) -> Vector2:
	if distance <= 0.0:
		return points[0]
	for i in range(1, points.size()):
		if distance < _marks[i]:
			var t := (distance - _marks[i - 1]) / (_marks[i] - _marks[i - 1])
			return points[i - 1].lerp(points[i], t)
	return points[points.size() - 1]

class_name BoardView
extends Node2D
## Draws the state of a GameSim with placeholder shapes. Never changes it.

const SLOT_RADIUS := 36.0
const TOUCH_RADIUS := 55.0
const EFFECT_TIME := 0.25
const MAX_EFFECTS := 64

var sim: GameSim
var selected_slot := -1

# Fixed ring of impact effects, reused so hits never allocate during a wave.
var _effects: Array[Dictionary] = []
var _next_effect := 0


func _ready() -> void:
	for i in MAX_EFFECTS:
		_effects.append({"position": Vector2.ZERO, "radius": 0.0, "color": Color.WHITE, "left": 0.0})


func add_impact(impact: Dictionary) -> void:
	var effect := _effects[_next_effect]
	_next_effect = (_next_effect + 1) % MAX_EFFECTS
	effect.position = impact.position
	effect.radius = maxf(impact.splash, 14.0)
	effect.color = _color(sim.data.towers[impact.type_id])
	effect.left = EFFECT_TIME


## Slot under a point in board coordinates, or -1.
func slot_at(point: Vector2) -> int:
	for i in sim.slots.size():
		if point.distance_to(sim.slots[i]) <= TOUCH_RADIUS:
			return i
	return -1


func _process(delta: float) -> void:
	for effect in _effects:
		effect.left = maxf(effect.left - delta, 0.0)
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_path()
	_draw_slots()
	_draw_enemies()
	for shot in sim.projectiles:
		draw_circle(shot.position, 9.0 if shot.splash > 0.0 else 5.0,
				_color(sim.data.towers[shot.type_id]))
	for effect in _effects:
		if effect.left > 0.0:
			var color: Color = effect.color
			color.a = effect.left / EFFECT_TIME * 0.6
			draw_circle(effect.position, effect.radius, color)


func _draw_path() -> void:
	draw_polyline(sim.path.points, Color("#2a3150"), 56.0)
	for point in sim.path.points:
		draw_circle(point, 28.0, Color("#2a3150"))
	var base := sim.path.points[sim.path.points.size() - 1]
	draw_circle(base, 46.0, Color("#5c6bc0"))
	draw_arc(base, 54.0, 0.0, TAU, 48, Color("#9fa8da"), 4.0)


func _draw_slots() -> void:
	for i in sim.slots.size():
		var at := sim.slots[i]
		draw_circle(at, SLOT_RADIUS, Color("#1b2138"))
		draw_arc(at, SLOT_RADIUS, 0.0, TAU, 32,
				Color.WHITE if i == selected_slot else Color("#4a547d"), 3.0)
		var tower := sim.towers[i]
		if tower == null:
			continue
		draw_circle(at, 24.0, _color(tower.def))
		for level in tower.level:
			draw_circle(at + Vector2((level - (tower.level - 1) / 2.0) * 12.0, 30.0), 4.0, Color.WHITE)
		if i == selected_slot:
			draw_arc(at, tower.stats().range, 0.0, TAU, 64, Color(1, 1, 1, 0.35), 2.0)


func _draw_enemies() -> void:
	for enemy in sim.enemies:
		draw_circle(enemy.position, enemy.radius, _color(sim.data.enemies[enemy.type_id]))
		if enemy.armor > 0.0:
			draw_arc(enemy.position, enemy.radius + 3.0, 0.0, TAU, 24, Color.WHITE, 2.0)
		if enemy.hp < enemy.max_hp:
			var width := enemy.radius * 2.0
			var corner := enemy.position + Vector2(-enemy.radius, -enemy.radius - 10.0)
			draw_rect(Rect2(corner, Vector2(width, 4.0)), Color("#40101a"))
			draw_rect(Rect2(corner, Vector2(width * enemy.hp / enemy.max_hp, 4.0)), Color("#ff5252"))


func _color(def: Dictionary) -> Color:
	return Color(def.get("color", "#ffffff") as String)

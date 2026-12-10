class_name BoardView
extends Node2D
## Draws the state of a GameSim with placeholder shapes. Never changes it.

const TOUCH_RADIUS := 48.0
const MAX_EFFECTS := 96
const MAX_NUMBERS := 80
const NUMBER_TIME := 0.7

var sim: GameSim
## Point the player is holding, or null.
var aim: Variant = null

# Fixed rings of effects and damage numbers, reused so hits never allocate.
var _effects: Array[Dictionary] = []
var _next_effect := 0
var _numbers: Array[Dictionary] = []
var _next_number := 0
var _stars: PackedVector2Array = []
var _clock := 0.0


func _ready() -> void:
	for i in MAX_EFFECTS:
		_effects.append({"left": 0.0, "time": 1.0, "points": PackedVector2Array(),
				"radius": 0.0, "color": Color.WHITE})
	for i in MAX_NUMBERS:
		_numbers.append({"left": 0.0, "position": Vector2.ZERO, "text": "",
				"size": 24, "color": Color.WHITE})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_stars.append(Vector2(rng.randf_range(-200, 920), rng.randf_range(-400, 1000)))


## Turns the events of the last sim step into effects.
func consume_events() -> void:
	for hit in sim.hits:
		_add_number(hit)
	for blast in sim.blasts:
		_add_effect(PackedVector2Array([blast.position]), blast.radius,
				_color(_weapon_def(blast.type_id)), 0.25)
	for links in sim.arcs:
		_add_effect(links, 0.0, Color("#fff176"), 0.15)
	for attack in sim.zone_attacks:
		var from: Vector2 = attack.from
		if attack.ranged:
			_add_effect(PackedVector2Array([from, Vector2(from.x, sim.zone_y)]), 0.0,
					Color("#ff5252"), 0.2)
		_add_effect(PackedVector2Array([Vector2(from.x, sim.zone_y)]), 36.0, Color("#ff7043"), 0.3)


## Slot of the turret under a point in board coordinates, or -1.
func turret_at(point: Vector2) -> int:
	for i in sim.towers.size():
		if sim.towers[i] != null and point.distance_to(sim.slot_positions[i]) <= TOUCH_RADIUS:
			return i
	return -1


func _process(delta: float) -> void:
	_clock += delta
	for effect in _effects:
		effect.left = maxf(effect.left - delta, 0.0)
	for number in _numbers:
		if number.left > 0.0:
			number.left -= delta
			number.position.y -= 45.0 * delta
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	for star in _stars:
		draw_circle(star, 1.5, Color(1, 1, 1, 0.25))
	_draw_zone()
	_draw_platforms()
	_draw_character()
	for enemy in sim.enemies:
		_draw_enemy(enemy)
	_draw_shots()
	_draw_effects()
	_draw_numbers()
	if aim != null:
		draw_arc(aim, 26.0, 0.0, TAU, 32, Color(1, 1, 1, 0.8), 3.0)
		draw_circle(aim, 4.0, Color.WHITE)


func _draw_zone() -> void:
	var health := sim.zone_hp / sim.zone_max_hp
	var color := Color("#ff5252").lerp(Color("#4dd0e1"), health)
	var points := PackedVector2Array()
	for i in 33:
		var x := lerpf(-240.0, 960.0, i / 32.0)
		points.append(Vector2(x, sim.zone_y + pow((x - 360.0) / 600.0, 2.0) * 60.0))
	var outline := points.duplicate()
	points.append(Vector2(960, 1700))
	points.append(Vector2(-240, 1700))
	draw_colored_polygon(points, Color(color, 0.10))
	draw_polyline(outline, Color(color, 0.7), 3.0, true)
	draw_rect(Rect2(-240, 1195, 1200, 500), Color("#151a2e"))

	# Integrity bar and number above the defender.
	var center := sim.character.position
	draw_arc(center, 62.0, PI * 1.2, PI * 1.8, 32, Color(0, 0, 0, 0.5), 10.0)
	draw_arc(center, 62.0, PI * 1.2, PI * 1.2 + PI * 0.6 * health, 32, color, 10.0)
	_text(center + Vector2(0, -76), str(ceili(sim.zone_hp)), 26, color)


func _draw_platforms() -> void:
	for i in sim.slot_positions.size():
		var at := sim.slot_positions[i]
		var locked := i >= sim.unlocked_slots
		draw_rect(Rect2(at + Vector2(-34, 22), Vector2(68, 12)),
				Color("#222842") if locked else Color("#5a679c"))
		if locked:
			draw_line(at + Vector2(-9, 3), at + Vector2(9, 21), Color("#3a4266"), 4.0)
			draw_line(at + Vector2(9, 3), at + Vector2(-9, 21), Color("#3a4266"), 4.0)
			continue
		var tower := sim.towers[i]
		if tower == null:
			continue
		var color := _color(tower.def)
		draw_rect(Rect2(at + Vector2(-10, -4), Vector2(20, 28)), color.darkened(0.45))
		draw_circle(at + Vector2(0, -10), 20.0, color)
		for pip in tower.level:
			draw_circle(at + Vector2((pip - (tower.level - 1) / 2.0) * 14.0, 44.0), 4.0, Color.WHITE)


func _draw_character() -> void:
	var at := sim.character.position
	var color := _color(sim.character.def)
	var direction := Vector2.UP
	if aim != null:
		direction = at.direction_to(aim)
	draw_rect(Rect2(at + Vector2(-13, 6), Vector2(26, 34)), Color("#26334f"))
	draw_circle(at + Vector2(0, -4), 15.0, Color("#e0f7fa"))
	draw_line(at + Vector2(0, 14), at + Vector2(0, 14) + direction * 42.0, color, 10.0)


func _draw_enemy(enemy: Enemy) -> void:
	var def: Dictionary = sim.data.enemies[enemy.type_id]
	# Fade in at the top, so nothing pops into view on tall screens.
	var alpha := clampf((enemy.position.y + 50.0) / 120.0, 0.0, 1.0)
	var color := Color(_color(def), alpha)
	var at := enemy.position
	var r := enemy.radius
	if enemy.attack_type == "crash":
		draw_colored_polygon(PackedVector2Array([at + Vector2(-r * 0.8, -r * 0.2),
				at + Vector2(0, -r * 3.2), at + Vector2(r * 0.8, -r * 0.2)]),
				Color(1.0, 0.55, 0.2, 0.35 * alpha))
	if enemy.attack_type == "ranged" and not enemy.is_boss:
		draw_colored_polygon(PackedVector2Array([at + Vector2(-r, -r * 0.7),
				at + Vector2(r, -r * 0.7), at + Vector2(0, r)]), color)
	else:
		draw_circle(at, r, color)
		draw_circle(at + Vector2(-r * 0.35, r * 0.15), r * 0.18, Color(0, 0, 0, alpha))
		draw_circle(at + Vector2(r * 0.35, r * 0.15), r * 0.18, Color(0, 0, 0, alpha))
	if enemy.type_id == "armored":
		draw_arc(at, r + 3.0, 0.0, TAU, 28, Color(1, 1, 1, alpha), 4.0)
	if enemy.regen > 0.0:
		draw_line(at + Vector2(-6, -r * 0.45), at + Vector2(6, -r * 0.45), Color.WHITE, 3.0)
		draw_line(at + Vector2(0, -r * 0.45 - 6), at + Vector2(0, -r * 0.45 + 6), Color.WHITE, 3.0)
	if enemy.slow_left > 0.0:
		draw_arc(at, r + 6.0, 0.0, TAU, 28, Color("#b3e5fc", 0.8), 2.0)
	if enemy.hp < enemy.max_hp:
		var width := r * 2.0
		var corner := at + Vector2(-r, -r - 12.0)
		var height := 8.0 if enemy.is_boss else 4.0
		draw_rect(Rect2(corner, Vector2(width, height)), Color("#40101a"))
		draw_rect(Rect2(corner, Vector2(width * enemy.hp / enemy.max_hp, height)), Color("#ff5252"))


func _draw_shots() -> void:
	for shot in sim.projectiles:
		var color := _color(_weapon_def(shot.type_id))
		var tail := shot.position - shot.previous.direction_to(shot.position) * 26.0
		draw_line(tail, shot.position, Color(color, 0.6), 4.0)
		draw_circle(shot.position, 9.0 if shot.splash > 0.0 else 5.0, color)
	for tower in sim.towers:
		if tower == null or tower.beam_left <= 0.0:
			continue
		var color := _color(tower.def)
		var width := 7.0 + sin(_clock * 40.0) * 2.0
		for i in tower.beam_targets.size():
			var enemy := tower.beam_targets[i]
			# While paused on a card, a dead or reused enemy can still be listed.
			if not enemy.alive or enemy.uid != tower.beam_uids[i]:
				continue
			draw_line(tower.position + Vector2(0, -10), enemy.position, Color(color, 0.55), width * 2.0)
			draw_line(tower.position + Vector2(0, -10), enemy.position, Color.WHITE, width * 0.5)


func _draw_effects() -> void:
	for effect in _effects:
		if effect.left <= 0.0:
			continue
		var fade: float = effect.left / effect.time
		if effect.points.size() == 1:
			draw_circle(effect.points[0], effect.radius, Color(effect.color, fade * 0.5))
		else:
			draw_polyline(effect.points, Color(effect.color, fade), 4.0)


func _draw_numbers() -> void:
	for number in _numbers:
		if number.left > 0.0:
			var color := Color(number.color, clampf(number.left / NUMBER_TIME * 2.0, 0.0, 1.0))
			_text(number.position, number.text, number.size, color)


func _add_effect(points: PackedVector2Array, radius: float, color: Color, time: float) -> void:
	var effect := _effects[_next_effect]
	_next_effect = (_next_effect + 1) % MAX_EFFECTS
	effect.points = points
	effect.radius = radius
	effect.color = color
	effect.time = time
	effect.left = time


## Colour and size say whether the hit exploited a weakness or met a resistance.
func _add_number(hit: Dictionary) -> void:
	var number := _numbers[_next_number]
	_next_number = (_next_number + 1) % MAX_NUMBERS
	number.text = str(maxi(roundi(hit.amount), 1))
	number.position = hit.position + Vector2(randf_range(-18, 18), -14)
	number.left = NUMBER_TIME
	if hit.affinity > 1.0:
		number.color = Color("#ff9800")
		number.size = 32
	elif hit.affinity < 1.0:
		number.color = Color("#90a4ae")
		number.size = 20
	else:
		number.color = Color.WHITE
		number.size = 24


## Text centred horizontally on a point.
func _text(at: Vector2, text: String, size: int, color: Color) -> void:
	var font := ThemeDB.fallback_font
	var origin := at + Vector2(-100, 0)
	draw_string_outline(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, 6,
			Color(0, 0, 0, color.a))
	draw_string(font, origin, text, HORIZONTAL_ALIGNMENT_CENTER, 200, size, color)


## Definition of the turret or character that fired.
func _weapon_def(type_id: String) -> Dictionary:
	return sim.character.def if type_id == Modifiers.CHARACTER else sim.data.towers[type_id]


func _color(def: Dictionary) -> Color:
	return Color(def.get("color", "#ffffff") as String)

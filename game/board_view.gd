class_name BoardView
extends Node2D
## Draws the state of a GameSim with the art of data/art.json. Never changes it.

const TOUCH_RADIUS := 48.0
const MAX_EFFECTS := 96
const MAX_NUMBERS := 80
const NUMBER_TIME := 0.7
const RECOIL_TIME := 0.12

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
var _art := Art.load_file()
var _textures: Dictionary = {}  # file name -> Texture2D
# Per weapon id: where it points, and how long its recoil still lasts.
var _facing: Dictionary = {}
var _recoil: Dictionary = {}


func _ready() -> void:
	for i in MAX_EFFECTS:
		_effects.append({"left": 0.0, "time": 1.0, "texture": "", "from": Vector2.ZERO,
				"to": Vector2.ZERO, "width": 0.0, "grow": 0.0, "angle": 0.0, "color": Color.WHITE})
	for i in MAX_NUMBERS:
		_numbers.append({"left": 0.0, "position": Vector2.ZERO, "text": "",
				"size": 24, "color": Color.WHITE})
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 90:
		_stars.append(Vector2(rng.randf_range(-200, 920), rng.randf_range(-400, 1000)))


## Turns the events of the last sim step into effects.
func consume_events() -> void:
	for shot in sim.shots:
		_facing[shot.type_id] = shot.direction.angle()
		_recoil[shot.type_id] = RECOIL_TIME
	for hit in sim.hits:
		_add_number(hit)
		_puff("spark", hit.position, 44.0, 0.12, Color.WHITE)
	for blast in sim.blasts:
		var color := _color(_weapon_def(blast.type_id))
		_puff("glow", blast.position, blast.radius * 3.0, 0.25, color)
		_puff("fire", blast.position, blast.radius * 2.0, 0.3, color)
	for death in sim.deaths:
		var size: float = death.radius * 5.0
		_puff("smoke", death.position, size, 0.6, Color(0.6, 0.6, 0.7))
		_puff("fire", death.position, size, 0.35, Color("#ffab40"))
		if death.boss:
			_puff("glow", death.position, size * 2.0, 0.5, Color("#ffe082"))
	for links in sim.arcs:
		for i in links.size() - 1:
			_add_effect("bolt", links[i], links[i + 1], 60.0, 0.15, Color("#fff176"))
	for attack in sim.zone_attacks:
		var from: Vector2 = attack.from
		var struck := Vector2(from.x, sim.zone_y)
		if attack.ranged:
			_add_effect("bolt", from, struck, 34.0, 0.2, Color("#ff5252"))
		_puff("fire", struck, 110.0, 0.3, Color("#ff7043"))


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
	for id: String in _recoil:
		_recoil[id] = maxf(_recoil[id] - delta, 0.0)
	for number in _numbers:
		if number.left > 0.0:
			number.left -= delta
			number.position.y -= 45.0 * delta
	queue_redraw()


func _draw() -> void:
	if sim == null:
		return
	_draw_stars()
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


## Stars drift down in three speeds, so the sky has some depth.
func _draw_stars() -> void:
	for i in _stars.size():
		var layer := i % 3 + 1
		var at := _stars[i]
		at.y = wrapf(at.y + _clock * 6.0 * layer, -400.0, 1000.0)
		draw_circle(at, 0.6 * layer, Color(1, 1, 1, 0.1 * layer))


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
		_sprite(_art.platform.texture, at, _art.platform.width, 0.0,
				Color(0.22, 0.24, 0.36) if locked else Color(0.5, 0.55, 0.75))
		if locked:
			draw_line(at + Vector2(-9, -9), at + Vector2(9, 9), Color("#8089b0"), 4.0)
			draw_line(at + Vector2(9, -9), at + Vector2(-9, 9), Color("#8089b0"), 4.0)
			continue
		var tower := sim.towers[i]
		if tower == null:
			continue
		_draw_turret(tower)
		for pip in tower.level:
			draw_circle(at + Vector2((pip - (tower.level - 1) / 2.0) * 14.0, 46.0), 4.0, Color.WHITE)


## Turret images point up; they turn to whatever they last shot at.
func _draw_turret(tower: Tower) -> void:
	var look: Dictionary = _art.towers[tower.type_id]
	var angle: float = _facing.get(tower.type_id, -PI / 2.0)
	# A beam follows its target while it burns.
	if tower.beam_left > 0.0 and not tower.beam_targets.is_empty():
		angle = tower.position.direction_to(tower.beam_targets[0].position).angle()
		# Stays there when the beam turns off.
		_facing[tower.type_id] = angle
	var forward := Vector2.from_angle(angle)
	var recoil: float = _recoil.get(tower.type_id, 0.0) / RECOIL_TIME
	var color := _color(tower.def) if look.get("tint", false) else Color.WHITE
	_sprite(look.texture, tower.position - forward * 8.0 * recoil, look.width, angle + PI / 2.0,
			color.lightened(0.25))
	if recoil > 0.0:
		_sprite(_art.fx.muzzle, tower.position + forward * 50.0, 60.0, angle + PI / 2.0,
				Color(_color(tower.def), recoil))
	if look.get("sparks", false):
		_sprite(_art.fx.spark, tower.position, 50.0 + sin(_clock * 18.0) * 14.0, _clock * 3.0,
				_color(tower.def))


## The soldier image faces right.
func _draw_character() -> void:
	var at := sim.character.position
	var angle: float = _facing.get(Modifiers.CHARACTER, -PI / 2.0)
	if aim != null:
		angle = at.angle_to_point(aim)
	var forward := Vector2.from_angle(angle)
	var recoil: float = _recoil.get(Modifiers.CHARACTER, 0.0) / RECOIL_TIME
	draw_circle(at, 34.0, Color(_color(sim.character.def), 0.25))
	_sprite(_art.character.texture, at - forward * 5.0 * recoil, _art.character.width, angle)
	if recoil > 0.0:
		_sprite(_art.fx.muzzle, at + forward * 46.0, 54.0, angle + PI / 2.0,
				Color(_color(sim.character.def), recoil))


func _draw_enemy(enemy: Enemy) -> void:
	var look: Dictionary = _art.enemies[enemy.type_id]
	# Fade in at the top, so nothing pops into view on tall screens.
	var alpha := clampf((enemy.position.y + 50.0) / 120.0, 0.0, 1.0)
	var at := enemy.position
	var r := enemy.radius
	if enemy.attack_type == "crash":
		var flicker := 1.0 + sin(_clock * 30.0 + enemy.uid) * 0.2
		_sprite(_art.fx.muzzle, at + Vector2(0, -r * 1.8), r * 2.6 * flicker, 0.0,
				Color(1.0, 0.55, 0.2, 0.7 * alpha))
	# Spinning craft turn; ships sway a little as they fly.
	var angle: float = (_clock * look.spin + enemy.uid if look.has("spin")
			else sin(_clock * 2.0 + enemy.uid) * 0.08)
	var color := Color(look.get("tint", "#ffffff") as String, alpha)
	if enemy.slow_left > 0.0:
		color = color * Color(0.6, 0.8, 1.0)
	_sprite(look.texture, at, r * 2.5, angle, color)
	if enemy.regen > 0.0:
		draw_line(at + Vector2(-6, 0), at + Vector2(6, 0), Color(0.6, 1.0, 0.6, alpha), 3.0)
		draw_line(at + Vector2(0, -6), at + Vector2(0, 6), Color(0.6, 1.0, 0.6, alpha), 3.0)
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
		var look: Dictionary = (_art.character if shot.type_id == Modifiers.CHARACTER
				else _art.towers[shot.type_id]).shot
		var direction := shot.previous.direction_to(shot.position)
		_sprite(look.texture, shot.position, look.width, direction.angle() + PI / 2.0)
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
			draw_line(tower.position, enemy.position, Color(color, 0.55), width * 2.0)
			draw_line(tower.position, enemy.position, Color.WHITE, width * 0.5)
			_sprite(_art.fx.glow, enemy.position, 90.0, 0.0, color)


func _draw_effects() -> void:
	for effect in _effects:
		if effect.left <= 0.0:
			continue
		var fade: float = effect.left / effect.time
		var color := Color(effect.color, fade)
		if effect.from == effect.to:
			_sprite(effect.texture, effect.from, effect.width + effect.grow * (1.0 - fade),
					effect.angle, color)
			continue
		# A bolt: the upright image stretched from one point to the other.
		var along: Vector2 = effect.to - effect.from
		draw_set_transform((effect.from + effect.to) / 2.0, along.angle() + PI / 2.0)
		draw_texture_rect(_texture(effect.texture),
				Rect2(-effect.width / 2.0, -along.length() / 2.0, effect.width, along.length()),
				false, color)
		draw_set_transform(Vector2.ZERO)


func _draw_numbers() -> void:
	for number in _numbers:
		if number.left > 0.0:
			var color := Color(number.color, clampf(number.left / NUMBER_TIME * 2.0, 0.0, 1.0))
			_text(number.position, number.text, number.size, color)


## A cloud or flash that grows while it fades.
func _puff(kind: String, at: Vector2, width: float, time: float, color: Color) -> void:
	_add_effect(kind, at, at, width, time, color)


func _add_effect(kind: String, from: Vector2, to: Vector2, width: float, time: float,
		color: Color) -> void:
	var effect := _effects[_next_effect]
	_next_effect = (_next_effect + 1) % MAX_EFFECTS
	effect.texture = _art.fx[kind]
	effect.from = from
	effect.to = to
	effect.width = width * 0.6 if from == to else width
	effect.grow = width * 0.4
	effect.angle = randf() * TAU
	effect.color = color
	effect.time = time
	effect.left = time


## An image centred on a point, scaled to `width` and turned by `angle`.
func _sprite(file: String, at: Vector2, width: float, angle := 0.0, color := Color.WHITE) -> void:
	var texture := _texture(file)
	var size := texture.get_size() * (width / texture.get_width())
	draw_set_transform(at, angle)
	draw_texture_rect(texture, Rect2(-size / 2.0, size), false, color)
	draw_set_transform(Vector2.ZERO)


func _texture(file: String) -> Texture2D:
	if not _textures.has(file):
		_textures[file] = Art.texture(file)
	return _textures[file]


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

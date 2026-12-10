class_name GameSim
extends RefCounted
## One run of the game, without any graphics. The UI and bots drive it through
## aim_at / stop_aim / set_target_mode / choose_card and advance it with step().

enum Phase { PLAYING, CHOOSING, WON, LOST }

const TICK := 1.0 / 30.0
## Each jump of a chained shot keeps this share of the previous damage.
const CHAIN_FALLOFF := 0.7
const BEAM_NUMBER_EVERY := 0.3
const NEW_CARD := "new:"
const LEVEL_CARD := "level:"
## Extra reach of a straight shot around an enemy.
const STRAIGHT_HIT_MARGIN := 6.0
const MAX_ENEMY_RADIUS := 80.0

var data: GameData
var phase := Phase.PLAYING
var time := 0.0
var zone_y := 0.0
var zone_hp := 0.0
var zone_max_hp := 0.0
var level := 1
var xp := 0
var character: Tower
var slot_positions: PackedVector2Array = []
var unlocked_slots := 0
var towers: Array[Tower] = []  # one entry per platform, null when empty
var enemies: Array[Enemy] = []
var projectiles: Array[Projectile] = []
var modifiers := Modifiers.new()
## Card ids to choose from while phase is CHOOSING.
var offer: Array[String] = []
var taken: Dictionary = {}  # card id -> times chosen
var damage_dealt: Dictionary = {}  # turret type id -> hit points removed
var kills := 0
## Set to false in headless runs to skip the events below.
var record_events := true
## Events of the last step, for the view.
var hits: Array[Dictionary] = []  # {position, amount, affinity}
var blasts: Array[Dictionary] = []  # {position, radius, type_id}
var arcs: Array[PackedVector2Array] = []
var zone_attacks: Array[Dictionary] = []  # {from, ranged}
var shots: Array[Dictionary] = []  # {type_id, direction}, one per volley
var deaths: Array[Dictionary] = []  # {position, radius, boss}, killed by a weapon

var _seed := 0
var _locked_towers: Array = []
var _xp_factor := 1.0
var _xp_part := 0.0
var _spawner: Spawner
var _pending_levels := 0
var _offers_rolled := 0
var _bosses_spawned: Array[int] = []
var _repeats_spawned := 0
var _aiming := false
var _aim := Vector2.ZERO
var _next_uid := 0
var _grid := SpatialGrid.new()
var _enemy_pool := ObjectPool.new(Enemy.new)
var _projectile_pool := ObjectPool.new(Projectile.new)
var _nearby: Array[Enemy] = []


## `bonuses` is what the permanent tree gives (see Progression.run_bonuses).
func _init(game_data: GameData, run_seed: int, bonuses := {}) -> void:
	data = game_data
	_seed = run_seed
	_spawner = Spawner.new(data.enemies, data.stage, run_seed)
	zone_y = data.base.zone_y
	zone_max_hp = data.stage.zone_hp
	zone_hp = zone_max_hp
	var at: Array = data.base.character_position
	character = Tower.new(Modifiers.CHARACTER, data.base.character, Vector2(at[0], at[1]))
	for slot: Array in data.base.slots:
		slot_positions.append(Vector2(slot[0], slot[1]))
	towers.resize(slot_positions.size())
	unlocked_slots = mini(int(data.stage.slots) + bonuses.get("slots", 0), slot_positions.size())
	zone_max_hp += bonuses.get("zone_hp", 0.0)
	zone_hp = zone_max_hp
	_xp_factor = 1.0 + bonuses.get("xp", 0.0)
	_locked_towers = bonuses.get("locked", [])
	for bonus: Dictionary in bonuses.get("stats", []):
		modifiers.add(bonus.stat, bonus.target, bonus.value)
	character.refresh(modifiers)


func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST


## Experience needed to go from `from_level` to the next one.
func xp_needed(from_level: int) -> int:
	return roundi(data.stage.xp_base * pow(data.stage.xp_growth, from_level - 1))


## An endless stage has no clock to beat: it only ends when the zone falls.
func is_endless() -> bool:
	return data.stage.get("endless", false)


func level_cap() -> int:
	return int(data.stage.level_cap)


## While aiming, the character shoots straight towards the point.
func aim_at(point: Vector2) -> void:
	_aiming = true
	_aim = point


func stop_aim() -> void:
	_aiming = false


func set_target_mode(slot: int, mode: Tower.Mode) -> bool:
	if slot < 0 or slot >= towers.size() or towers[slot] == null:
		return false
	towers[slot].mode = mode
	return true


## Slot of the turret of this type, or -1.
func slot_of(type_id: String) -> int:
	for i in towers.size():
		if towers[i] != null and towers[i].type_id == type_id:
			return i
	return -1


func choose_card(index: int) -> bool:
	if phase != Phase.CHOOSING or index < 0 or index >= offer.size():
		return false
	apply_card(offer[index])
	_pending_levels -= 1
	offer.clear()
	phase = Phase.PLAYING
	_open_draft()
	return true


func step(delta := TICK) -> void:
	_clear_events()
	if phase != Phase.PLAYING:
		return
	time += delta
	if time < data.stage.duration or is_endless():
		for type_id in _spawner.advance(time, delta):
			spawn_enemy(type_id, _spawner.spawn_position())
	_move_enemies(delta)
	_fire(character, delta)
	for tower in towers:
		if tower != null:
			_fire(tower, delta)
	_move_projectiles(delta)
	_remove_dead()
	_spawn_due_bosses()
	_check_end()


## Adds an enemy with the hp scaling of the current time.
func spawn_enemy(type_id: String, at: Vector2, overrides := {}) -> Enemy:
	_next_uid += 1
	var def: Dictionary = data.enemies[type_id]
	if not overrides.is_empty():
		def = def.merged(overrides, true)
	var enemy: Enemy = _enemy_pool.acquire()
	enemy.spawn(_next_uid, type_id, def, _spawner.hp_multiplier(time), at, zone_y)
	enemies.append(enemy)
	return enemy


func add_xp(amount: int) -> void:
	if level >= level_cap():
		return
	_xp_part += amount * _xp_factor
	var whole := floori(_xp_part + 0.0001)
	_xp_part -= whole
	xp += whole
	while level < level_cap() and xp >= xp_needed(level):
		xp -= xp_needed(level)
		level += 1
		_pending_levels += 1
	if level >= level_cap():
		xp = 0


func _clear_events() -> void:
	hits.clear()
	blasts.clear()
	arcs.clear()
	zone_attacks.clear()
	shots.clear()
	deaths.clear()


func _move_enemies(delta: float) -> void:
	_grid.clear()
	for enemy in enemies:
		var damage := enemy.advance(delta)
		if damage > 0.0:
			zone_hp = maxf(zone_hp - damage, 0.0)
			if record_events:
				zone_attacks.append({"from": enemy.position, "ranged": enemy.attack_type == "ranged"})
		if enemy.alive:
			_grid.insert(enemy)


func _fire(tower: Tower, delta: float) -> void:
	if tower.beam_left > 0.0:
		_burn(tower, delta)
		return
	tower.cooldown_left = maxf(tower.cooldown_left - delta, 0.0)
	if tower.cooldown_left > 0.0001:
		return
	var stats := tower.stats()
	if tower == character and _aiming:
		_fire_aimed(tower)
		tower.cooldown_left = stats.cooldown
		return
	_grid.query(tower.position, stats.range, _nearby)
	if tower.is_beam():
		_lock_beam(tower)
		if not tower.beam_targets.is_empty():
			tower.beam_left = stats.duration
			_record_shot(tower, tower.position.direction_to(tower.beam_targets[0].position))
		return
	var targets: Array[Enemy] = []
	if stats.projectiles == 1:
		var best := tower.pick_target(_nearby)
		if best != null:
			targets.append(best)
	else:
		targets = tower.pick_targets(_nearby, stats.projectiles)
	if targets.is_empty():
		return
	# Extra shots go to other enemies, or double up when there are not enough.
	for i in stats.projectiles:
		var shot: Projectile = _projectile_pool.acquire()
		shot.launch(tower, targets[i % targets.size()])
		projectiles.append(shot)
	_record_shot(tower, tower.position.direction_to(targets[0].position))
	tower.cooldown_left = stats.cooldown


func _fire_aimed(tower: Tower) -> void:
	var count: int = tower.stats().projectiles
	var direction := tower.position.direction_to(_aim)
	if direction == Vector2.ZERO:
		direction = Vector2.UP
	for i in count:
		var shot: Projectile = _projectile_pool.acquire()
		shot.launch_straight(tower, direction.rotated((i - (count - 1) / 2.0) * 0.09))
		projectiles.append(shot)
	_record_shot(tower, direction)


func _record_shot(tower: Tower, direction: Vector2) -> void:
	if record_events:
		shots.append({"type_id": tower.type_id, "direction": direction})


## A beam stays on for its duration; its cooldown starts when it turns off.
func _burn(tower: Tower, delta: float) -> void:
	var stats := tower.stats()
	var step_time := minf(delta, tower.beam_left)
	var lost: bool = tower.beam_targets.size() < stats.projectiles
	for i in tower.beam_targets.size():
		var held := tower.beam_targets[i]
		lost = lost or not held.alive or held.uid != tower.beam_uids[i]
	if lost:
		_lock_beam(tower)
	for enemy in tower.beam_targets:
		var dealt := _damage(enemy, tower.type_id, stats.damage * step_time, tower.def.damage_type)
		if record_events:
			var shown: Dictionary = tower.beam_unshown.get_or_add(enemy.uid,
					{"amount": 0.0, "affinity": enemy.affinity(tower.def.damage_type)})
			shown.position = enemy.position
			shown.amount += dealt
	tower.beam_left -= delta
	tower.beam_clock += delta
	if tower.beam_clock >= BEAM_NUMBER_EVERY or tower.beam_left <= 0.0:
		tower.beam_clock = 0.0
		hits.append_array(tower.beam_unshown.values())
		tower.beam_unshown.clear()
	if tower.beam_left <= 0.0:
		tower.beam_left = 0.0
		tower.beam_targets.clear()
		tower.cooldown_left = stats.cooldown


## Points the beam at the best enemies in range.
func _lock_beam(tower: Tower) -> void:
	_grid.query(tower.position, tower.stats().range, _nearby)
	tower.beam_targets = tower.pick_targets(_nearby, tower.stats().projectiles)
	tower.beam_uids.clear()
	for enemy in tower.beam_targets:
		tower.beam_uids.append(enemy.uid)


func _move_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[i]
		var done := shot.advance(delta)
		if shot.straight:
			done = _resolve_straight(shot)
		elif done:
			_resolve_hit(shot, shot.target if shot.target_alive() else null)
		if done:
			projectiles.remove_at(i)
			_projectile_pool.release(shot)


## Returns true when the straight shot hit something or left the screen.
func _resolve_straight(shot: Projectile) -> bool:
	var middle := (shot.previous + shot.position) / 2.0
	var reach := shot.previous.distance_to(shot.position) / 2.0 + MAX_ENEMY_RADIUS
	_grid.query(middle, reach, _nearby)
	var first: Enemy = null
	for enemy in _nearby:
		var closest := Geometry2D.get_closest_point_to_segment(
				enemy.position, shot.previous, shot.position)
		if not enemy.alive or closest.distance_to(enemy.position) > enemy.radius + STRAIGHT_HIT_MARGIN:
			continue
		if first == null or (shot.previous.distance_squared_to(enemy.position)
				< shot.previous.distance_squared_to(first.position)):
			first = enemy
	if first != null:
		shot.position = first.position
		_resolve_hit(shot, first)
		return true
	return (shot.position.y < -100.0 or shot.position.y > zone_y + 200.0
			or shot.position.x < -100.0 or shot.position.x > Spawner.WIDTH + 100.0)


func _resolve_hit(shot: Projectile, target: Enemy) -> void:
	if shot.splash > 0.0:
		_grid.query(shot.position, shot.splash, _nearby)
		for enemy in _nearby:
			if enemy.alive:
				_strike(shot, enemy, shot.damage)
		if record_events:
			blasts.append({"position": shot.position, "radius": shot.splash, "type_id": shot.type_id})
	elif target != null:
		_strike(shot, target, shot.damage)
		if shot.chains > 0:
			_chain(shot, target)


## Jumps from enemy to nearest enemy not yet hit, losing damage each time.
func _chain(shot: Projectile, start: Enemy) -> void:
	var struck: Array[Enemy] = [start]
	var links := PackedVector2Array([start.position])
	var from := start.position
	var damage := shot.damage
	for jump in shot.chains:
		_grid.query(from, shot.chain_range, _nearby)
		var next: Enemy = null
		for enemy in _nearby:
			if not enemy.alive or enemy in struck:
				continue
			if next == null or (from.distance_squared_to(enemy.position)
					< from.distance_squared_to(next.position)):
				next = enemy
		if next == null:
			break
		damage *= CHAIN_FALLOFF
		_strike(shot, next, damage)
		struck.append(next)
		from = next.position
		links.append(from)
	if record_events and links.size() > 1:
		arcs.append(links)


func _strike(shot: Projectile, enemy: Enemy, damage: float) -> void:
	if shot.slow > 0.0:
		enemy.apply_slow(shot.slow, shot.slow_time)
	if enemy.attack_type == "ranged":
		damage *= shot.ranged_multiplier
	var dealt := _damage(enemy, shot.type_id, damage, shot.damage_type)
	if record_events:
		_record_hit(enemy, dealt, shot.damage_type)


func _damage(enemy: Enemy, type_id: String, amount: float, damage_type: String) -> float:
	var dealt := enemy.take_damage(amount * enemy.affinity(damage_type))
	damage_dealt[type_id] = damage_dealt.get(type_id, 0.0) + dealt
	if not enemy.alive:
		kills += 1
		add_xp(enemy.xp)
		if record_events:
			deaths.append({"position": enemy.position, "radius": enemy.radius, "boss": enemy.is_boss})
	return dealt


func _record_hit(enemy: Enemy, amount: float, damage_type: String) -> void:
	hits.append({"position": enemy.position, "amount": amount,
			"affinity": enemy.affinity(damage_type)})


func _remove_dead() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		if not enemies[i].alive:
			_enemy_pool.release(enemies[i])
			enemies.remove_at(i)


func _spawn_due_bosses() -> void:
	var events: Array = data.stage.get("bosses", [])
	for i in events.size():
		var event: Dictionary = events[i]
		if level >= event.level and not i in _bosses_spawned:
			_bosses_spawned.append(i)
			var overrides := {}
			if event.has("damage_taken"):
				overrides["damage_taken"] = event.damage_taken
			_spawn_boss(event.type, overrides)
	var repeat: Dictionary = data.stage.get("repeat_boss", {})
	if not repeat.is_empty() and time >= repeat.every * (_repeats_spawned + 1):
		_repeats_spawned += 1
		_spawn_boss(repeat.type, {})


func _spawn_boss(type_id: String, overrides: Dictionary) -> void:
	spawn_enemy(type_id, Vector2(Spawner.WIDTH / 2.0, Spawner.SPAWN_Y), overrides)


func _check_end() -> void:
	if zone_hp <= 0.0:
		phase = Phase.LOST
	elif not is_endless() and time >= data.stage.duration and not enemies.any(
			func(e: Enemy) -> bool: return e.is_boss):
		phase = Phase.WON
	else:
		_open_draft()


## Opens a card choice if a level up is waiting.
func _open_draft() -> void:
	while _pending_levels > 0 and phase == Phase.PLAYING:
		offer = _roll_offer()
		if offer.is_empty():
			_pending_levels -= 1
		else:
			phase = Phase.CHOOSING


func _roll_offer() -> Array[String]:
	_offers_rolled += 1
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([_seed, "cards", _offers_rolled])
	var weights := card_weights()
	# With no turret yet, one of the cards is always a turret.
	var needs_turret := towers.all(func(t: Tower) -> bool: return t == null)
	var wanted := func(id: String) -> bool: return not needs_turret or id.begins_with(NEW_CARD)
	return Draft.roll(rng, weights, int(data.cards.choices), wanted)


## Every card that would do something right now, with its weight.
func card_weights() -> Dictionary:
	var weights := {}
	var has_free_slot := range(unlocked_slots).any(func(i: int) -> bool: return towers[i] == null)
	for type_id: String in data.towers:
		var slot := slot_of(type_id)
		if slot < 0 and has_free_slot and not type_id in _locked_towers:
			weights[NEW_CARD + type_id] = float(data.cards.new_turret_weight)
		elif slot >= 0 and towers[slot].can_upgrade():
			weights[LEVEL_CARD + type_id] = float(data.cards.turret_level_weight)
	for id: String in data.cards.cards:
		var def: Dictionary = data.cards.cards[id]
		if taken.get(id, 0) < def.get("max_stacks", 1) and _card_applies(def):
			weights[id] = float(data.cards.rarity_weights[def.rarity])
	return weights


func _card_applies(def: Dictionary) -> bool:
	var target: String = def.get("target", "")
	match target:
		"character":
			return true
		"zone":
			# A card that only repairs is useless at full health.
			return zone_hp < zone_max_hp or def.effects.any(
					func(e: Dictionary) -> bool: return e.stat == "zone_max_hp")
		"":
			return towers.any(func(t: Tower) -> bool: return t != null)
	return slot_of(target) >= 0


## Gives the effect of a card, whether or not it was offered.
func apply_card(id: String) -> void:
	taken[id] = taken.get(id, 0) + 1
	if id.begins_with(NEW_CARD):
		_add_turret(id.trim_prefix(NEW_CARD))
		return
	if id.begins_with(LEVEL_CARD):
		var tower := towers[slot_of(id.trim_prefix(LEVEL_CARD))]
		tower.level += 1
		tower.refresh(modifiers)
		return
	var def: Dictionary = data.cards.cards[id]
	for effect: Dictionary in def.effects:
		match effect.stat:
			"zone_max_hp":
				zone_max_hp = maxf(zone_max_hp + effect.value, 1.0)
				zone_hp = clampf(zone_hp + effect.value, 1.0, zone_max_hp)
			"zone_repair":
				zone_hp = minf(zone_hp + zone_max_hp * effect.value, zone_max_hp)
			_:
				modifiers.add(effect.stat, def.get("target", ""), effect.value)
	character.refresh(modifiers)
	for tower in towers:
		if tower != null:
			tower.refresh(modifiers)


func _add_turret(type_id: String) -> void:
	for i in unlocked_slots:
		if towers[i] == null:
			var tower := Tower.new(type_id, data.towers[type_id], slot_positions[i])
			tower.refresh(modifiers)
			towers[i] = tower
			return

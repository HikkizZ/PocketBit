class_name GameSim
extends RefCounted
## One run of the game, without any graphics. The UI and bots drive it through
## build / upgrade / set_target_mode / start_wave, then advance it with step().

enum Phase { BUILD, WAVE, WON, LOST }

const TICK := 1.0 / 30.0

var data: GameData
var path: RoutePath
var economy: Economy
var phase := Phase.BUILD
var wave := 0
var slots: PackedVector2Array = []
var towers: Array[Tower] = []  # one entry per slot, null when empty
var enemies: Array[Enemy] = []
var projectiles: Array[Projectile] = []
## Hits that landed in the last step, for the view: {position, splash, type_id}.
var impacts: Array[Dictionary] = []

var _seed := 0
var _waves: WaveGenerator
var _spawn_queue: Array[String] = []
var _spawn_timer := 0.0
var _next_uid := 0
var _grid := SpatialGrid.new()
var _enemy_pool := ObjectPool.new(Enemy.new)
var _projectile_pool := ObjectPool.new(Projectile.new)
var _nearby: Array[Enemy] = []


func _init(game_data: GameData, run_seed: int) -> void:
	data = game_data
	_seed = run_seed
	path = RoutePath.new(data.map.path)
	economy = Economy.new(int(data.map.start_credits), int(data.map.lives))
	_waves = WaveGenerator.new(data.enemies, data.waves)
	for slot: Array in data.map.slots:
		slots.append(Vector2(slot[0], slot[1]))
	towers.resize(slots.size())


func wave_count() -> int:
	return int(data.waves.wave_count)


func is_over() -> bool:
	return phase == Phase.WON or phase == Phase.LOST


func build_cost(tower_type_id: String) -> int:
	return int(data.towers[tower_type_id].levels[0].cost)


func build(slot: int, tower_type_id: String) -> bool:
	if is_over() or not _is_slot(slot) or towers[slot] != null:
		return false
	if not data.towers.has(tower_type_id) or not economy.spend(build_cost(tower_type_id)):
		return false
	towers[slot] = Tower.new(tower_type_id, data.towers[tower_type_id], slots[slot])
	return true


func upgrade(slot: int) -> bool:
	if is_over() or not _is_slot(slot) or towers[slot] == null:
		return false
	var tower := towers[slot]
	if not tower.can_upgrade() or not economy.spend(tower.upgrade_cost()):
		return false
	tower.level += 1
	return true


func set_target_mode(slot: int, mode: Tower.Mode) -> bool:
	if not _is_slot(slot) or towers[slot] == null:
		return false
	towers[slot].mode = mode
	return true


func start_wave() -> bool:
	if phase != Phase.BUILD:
		return false
	wave += 1
	phase = Phase.WAVE
	_spawn_queue = _waves.generate(_seed, wave)
	_spawn_timer = 0.0
	return true


func step(delta := TICK) -> void:
	impacts.clear()
	if phase != Phase.WAVE:
		return
	_spawn(delta)
	_move_enemies(delta)
	_fire_towers(delta)
	_move_projectiles(delta)
	_remove_dead()
	_check_end()


func _is_slot(slot: int) -> bool:
	return slot >= 0 and slot < slots.size()


func _spawn(delta: float) -> void:
	_spawn_timer -= delta
	while _spawn_timer <= 0.0 and not _spawn_queue.is_empty():
		var type_id: String = _spawn_queue.pop_front()
		spawn_enemy(type_id)
		_spawn_timer += data.waves.spawn_interval


## Puts an enemy at the start of the path with this wave's hp scaling.
func spawn_enemy(type_id: String) -> Enemy:
	_next_uid += 1
	var enemy: Enemy = _enemy_pool.acquire()
	enemy.spawn(_next_uid, type_id, data.enemies[type_id],
			_waves.hp_multiplier(maxi(wave, 1)), path)
	enemies.append(enemy)
	return enemy


func _move_enemies(delta: float) -> void:
	_grid.clear()
	for enemy in enemies:
		if enemy.advance(delta):
			enemy.alive = false
			economy.lose_lives(enemy.lives_cost)
		else:
			_grid.insert(enemy)


func _fire_towers(delta: float) -> void:
	for tower in towers:
		if tower == null:
			continue
		tower.cooldown_left = maxf(tower.cooldown_left - delta, 0.0)
		if tower.cooldown_left > 0.0001:
			continue
		var stats := tower.stats()
		_grid.query(tower.position, stats.range, _nearby)
		var target := tower.pick_target(_nearby)
		if target == null:
			continue
		var shot: Projectile = _projectile_pool.acquire()
		shot.launch(tower, target)
		projectiles.append(shot)
		tower.cooldown_left = stats.cooldown


func _move_projectiles(delta: float) -> void:
	for i in range(projectiles.size() - 1, -1, -1):
		var shot := projectiles[i]
		if not shot.advance(delta):
			continue
		_resolve_hit(shot)
		projectiles.remove_at(i)
		_projectile_pool.release(shot)


func _resolve_hit(shot: Projectile) -> void:
	impacts.append({"position": shot.position, "splash": shot.splash, "type_id": shot.type_id})
	if shot.splash <= 0.0:
		if shot.target_alive():
			_damage(shot.target, shot.damage)
		return
	_grid.query(shot.position, shot.splash, _nearby)
	for enemy in _nearby:
		if enemy.alive and (shot.hits_air or not enemy.flying):
			_damage(enemy, shot.damage)


func _damage(enemy: Enemy, amount: float) -> void:
	enemy.take_damage(amount)
	if not enemy.alive:
		economy.earn(enemy.reward)


func _remove_dead() -> void:
	for i in range(enemies.size() - 1, -1, -1):
		if not enemies[i].alive:
			_enemy_pool.release(enemies[i])
			enemies.remove_at(i)


func _check_end() -> void:
	if economy.lives <= 0:
		phase = Phase.LOST
	elif _spawn_queue.is_empty() and enemies.is_empty():
		economy.earn(int(data.waves.clear_bonus_base + data.waves.clear_bonus_per_wave * wave))
		for shot in projectiles:
			_projectile_pool.release(shot)
		projectiles.clear()
		phase = Phase.WON if wave >= wave_count() else Phase.BUILD

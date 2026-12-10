class_name Match
extends Node2D
## Glues one GameSim to its view and HUD.

## The run is over; `main` records it and tells the HUD what it earned.
signal ended
signal restart_requested
signal exit_requested

const DESIGN_SIZE := Vector2(720, 1280)
## Cap per frame, so a stall slows the game down instead of freezing it.
const MAX_STEPS_PER_FRAME := 5
const MODE_KEYS := ["TARGET_FIRST", "TARGET_CLOSEST", "TARGET_STRONGEST"]

var sim: GameSim
var board: BoardView
var hud: Hud
var speed := 1
var paused := false
var _sfx: Sfx
var _pending_time := 0.0
var _reported := false


func setup(game: GameSim, title: String, sfx: Sfx = null) -> void:
	sim = game
	_sfx = sfx
	board = BoardView.new()
	board.sim = sim
	add_child(board)
	hud = Hud.new()
	add_child(hud)
	hud.setup(title)
	hud.card_chosen.connect(_choose_card)
	hud.speed_toggled.connect(func() -> void:
		speed = 3 - speed
		_play("click"))
	hud.pause_toggled.connect(func() -> void:
		_play("click")
		toggle_pause())
	hud.restart_requested.connect(restart_requested.emit)
	hud.exit_requested.connect(exit_requested.emit)


func _ready() -> void:
	get_viewport().size_changed.connect(_place_board)
	_place_board()


## Also what the Android back button does during a run.
func toggle_pause() -> void:
	if sim.is_over():
		exit_requested.emit()
		return
	paused = not paused


## A call or a switch to another app must not cost the run.
func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_PAUSED and sim != null and not sim.is_over():
		paused = true


func _process(delta: float) -> void:
	if sim.phase != GameSim.Phase.PLAYING or paused:
		_release_aim()
		_pending_time = 0.0
	else:
		_pending_time = minf(_pending_time + delta * speed,
				GameSim.TICK * MAX_STEPS_PER_FRAME * speed)
	while _pending_time >= GameSim.TICK and sim.phase == GameSim.Phase.PLAYING:
		_pending_time -= GameSim.TICK
		sim.step()
		board.consume_events()
		_play_events()
		if sim.phase == GameSim.Phase.CHOOSING:
			_play("level_up")
	board.process_mode = Node.PROCESS_MODE_DISABLED if paused else Node.PROCESS_MODE_INHERIT
	if sim.is_over() and not _reported:
		_reported = true
		_play("won" if sim.phase == GameSim.Phase.WON else "lost")
		ended.emit()
	hud.refresh(sim, delta, speed, paused)


## Holding aims; tapping a turret changes its target. Touches arrive as mouse events.
func _unhandled_input(event: InputEvent) -> void:
	if paused or sim.phase != GameSim.Phase.PLAYING:
		return
	var local := board.make_input_local(event)
	if local is InputEventMouseButton and local.button_index == MOUSE_BUTTON_LEFT:
		if not local.pressed:
			_release_aim()
			return
		var slot := board.turret_at(local.position)
		if slot >= 0:
			_cycle_mode(slot)
		else:
			_aim_at(local.position)
	elif local is InputEventMouseMotion and board.aim != null:
		_aim_at(local.position)


func _choose_card(index: int) -> void:
	if sim.choose_card(index):
		_play("card")


func _play_events() -> void:
	for shot in sim.shots:
		_play("shot_" + shot.type_id)
	if not sim.blasts.is_empty():
		_play("blast")
	for death in sim.deaths:
		_play("boss_death" if death.boss else "death")
	if not sim.zone_attacks.is_empty():
		_play("zone_hit")


func _play(sound: String) -> void:
	if _sfx != null:
		_sfx.play(sound)


func _aim_at(point: Vector2) -> void:
	board.aim = point
	sim.aim_at(point)


func _release_aim() -> void:
	board.aim = null
	sim.stop_aim()


func _cycle_mode(slot: int) -> void:
	var tower := sim.towers[slot]
	sim.set_target_mode(slot, (tower.mode + 1) % Tower.Mode.size() as Tower.Mode)
	hud.show_toast(tr("TURRET_INFO") % [tr("TOWER_" + tower.type_id.to_upper()), tower.level,
			tr(MODE_KEYS[tower.mode])])


## The platforms stay at the bottom edge on screens taller or wider than the design.
func _place_board() -> void:
	var view := get_viewport_rect().size
	board.position = Vector2((view.x - DESIGN_SIZE.x) / 2.0, view.y - DESIGN_SIZE.y)

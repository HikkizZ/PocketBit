extends Node2D
## Glues one GameSim to its view and HUD.

const STAGE_ID := "stage_01"
const DESIGN_SIZE := Vector2(720, 1280)
## Cap per frame, so a stall slows the game down instead of freezing it.
const MAX_STEPS_PER_FRAME := 5
const MODE_KEYS := ["TARGET_FIRST", "TARGET_CLOSEST", "TARGET_STRONGEST"]

var sim: GameSim
var board: BoardView
var hud: Hud
var speed := 1
var _pending_time := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#0d1020"))
	var data := GameData.load_files(STAGE_ID)
	if not data.is_valid():
		push_error("Invalid game data:\n" + "\n".join(data.errors))
		get_tree().quit(1)
		return
	sim = GameSim.new(data, randi())

	board = BoardView.new()
	board.sim = sim
	add_child(board)
	hud = Hud.new()
	add_child(hud)
	hud.setup()
	hud.card_chosen.connect(sim.choose_card)
	hud.speed_toggled.connect(func() -> void: speed = 3 - speed)
	hud.restart_requested.connect(get_tree().reload_current_scene)

	get_viewport().size_changed.connect(_place_board)
	_place_board()


func _process(delta: float) -> void:
	if sim == null:
		return
	if sim.phase != GameSim.Phase.PLAYING:
		_release_aim()
		_pending_time = 0.0
	_pending_time = minf(_pending_time + delta * speed,
			GameSim.TICK * MAX_STEPS_PER_FRAME * speed)
	while _pending_time >= GameSim.TICK and sim.phase == GameSim.Phase.PLAYING:
		_pending_time -= GameSim.TICK
		sim.step()
		board.consume_events()
	hud.refresh(sim, delta, speed)


## Holding aims; tapping a turret changes its target. Touches arrive as mouse events.
func _unhandled_input(event: InputEvent) -> void:
	if sim == null or sim.phase != GameSim.Phase.PLAYING:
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

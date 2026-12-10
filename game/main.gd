extends Node2D
## Glues one GameSim to its view and HUD.

const MAP_ID := "map_01"
const DESIGN_SIZE := Vector2(720, 1280)
## Cap per frame, so a stall slows the game down instead of freezing it.
const MAX_STEPS_PER_FRAME := 5

var sim: GameSim
var board: BoardView
var hud: Hud
var _pending_time := 0.0


func _ready() -> void:
	RenderingServer.set_default_clear_color(Color("#0d1020"))
	var data := GameData.load_files(MAP_ID)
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
	hud.setup(data.towers.keys())
	hud.build_requested.connect(func(id: String) -> void: sim.build(board.selected_slot, id))
	hud.upgrade_requested.connect(func() -> void: sim.upgrade(board.selected_slot))
	hud.mode_requested.connect(_cycle_mode)
	hud.wave_requested.connect(sim.start_wave)
	hud.restart_requested.connect(get_tree().reload_current_scene)

	get_viewport().size_changed.connect(_center_board)
	_center_board()


func _process(delta: float) -> void:
	if sim == null:
		return
	_pending_time = minf(_pending_time + delta, GameSim.TICK * MAX_STEPS_PER_FRAME)
	while _pending_time >= GameSim.TICK:
		_pending_time -= GameSim.TICK
		sim.step()
		for impact in sim.impacts:
			board.add_impact(impact)
	hud.refresh(sim, board.selected_slot)


## Touches arrive here as mouse clicks (Godot emulates the mouse from touch).
func _unhandled_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		var local := board.make_input_local(click) as InputEventMouseButton
		board.selected_slot = board.slot_at(local.position)


func _cycle_mode() -> void:
	var tower := sim.towers[board.selected_slot]
	sim.set_target_mode(board.selected_slot, (tower.mode + 1) % Tower.Mode.size() as Tower.Mode)


## The window can be taller or wider than the design size (stretch aspect "expand").
func _center_board() -> void:
	board.position = (get_viewport_rect().size - DESIGN_SIZE) / 2.0

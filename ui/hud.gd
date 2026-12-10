class_name Hud
extends CanvasLayer
## Minimal in-game controls. Emits requests; main.gd applies them to the sim.

signal build_requested(tower_type_id: String)
signal upgrade_requested
signal mode_requested
signal wave_requested
signal restart_requested

const BUTTON_HEIGHT := 88.0
const MODE_KEYS := ["TARGET_FIRST", "TARGET_CLOSEST", "TARGET_STRONGEST"]

var lives_label: Label
var credits_label: Label
var wave_label: Label
var info_label: Label
var build_buttons: Dictionary = {}  # tower type id -> Button
var upgrade_button: Button
var mode_button: Button
var wave_button: Button
var restart_button: Button


func setup(tower_type_ids: Array) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font_size = 28
	root.theme = theme
	add_child(root)

	var top_panel := PanelContainer.new()
	top_panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	var top_style := StyleBoxFlat.new()
	top_style.bg_color = Color(0.08, 0.09, 0.14, 0.9)
	top_style.content_margin_left = 20.0
	top_style.content_margin_right = 20.0
	top_panel.add_theme_stylebox_override("panel", top_style)
	root.add_child(top_panel)
	var top := HBoxContainer.new()
	top.custom_minimum_size.y = BUTTON_HEIGHT * 0.75
	top_panel.add_child(top)
	lives_label = _label(top, HORIZONTAL_ALIGNMENT_LEFT)
	wave_label = _label(top, HORIZONTAL_ALIGNMENT_CENTER)
	credits_label = _label(top, HORIZONTAL_ALIGNMENT_RIGHT)

	var bottom := VBoxContainer.new()
	bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 12)
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN
	root.add_child(bottom)
	info_label = _label(bottom, HORIZONTAL_ALIGNMENT_CENTER)

	var tower_row := HBoxContainer.new()
	tower_row.custom_minimum_size.y = BUTTON_HEIGHT
	bottom.add_child(tower_row)
	for id: String in tower_type_ids:
		build_buttons[id] = _button(tower_row, build_requested.emit.bind(id))
	upgrade_button = _button(tower_row, upgrade_requested.emit)
	mode_button = _button(tower_row, mode_requested.emit)

	var run_row := HBoxContainer.new()
	bottom.add_child(run_row)
	wave_button = _button(run_row, wave_requested.emit)
	restart_button = _button(run_row, restart_requested.emit)


func refresh(sim: GameSim, selected_slot: int) -> void:
	lives_label.text = tr("HUD_LIVES") % sim.economy.lives
	credits_label.text = tr("HUD_CREDITS") % sim.economy.credits
	wave_label.text = tr("HUD_WAVE") % [sim.wave, sim.wave_count()]

	var over := sim.is_over()
	var tower: Tower = sim.towers[selected_slot] if selected_slot >= 0 else null
	var empty_slot := selected_slot >= 0 and tower == null and not over

	for id: String in build_buttons:
		var button: Button = build_buttons[id]
		button.visible = empty_slot
		button.text = tr("BTN_BUILD") % [_tower_name(id), sim.build_cost(id)]
		button.disabled = sim.economy.credits < sim.build_cost(id)

	upgrade_button.visible = tower != null and not over
	mode_button.visible = upgrade_button.visible
	if tower != null:
		upgrade_button.text = (tr("BTN_UPGRADE") % tower.upgrade_cost()
				if tower.can_upgrade() else tr("BTN_MAX_LEVEL"))
		upgrade_button.disabled = (not tower.can_upgrade()
				or sim.economy.credits < tower.upgrade_cost())
		mode_button.text = tr(MODE_KEYS[tower.mode])

	wave_button.visible = not over
	wave_button.disabled = sim.phase != GameSim.Phase.BUILD
	wave_button.text = tr("BTN_START_WAVE")
	restart_button.visible = over
	restart_button.text = tr("BTN_RESTART")

	if over:
		info_label.text = tr("MSG_WON") if sim.phase == GameSim.Phase.WON else tr("MSG_LOST")
	elif tower != null:
		info_label.text = tr("INFO_TOWER") % [_tower_name(tower.type_id), tower.level]
	else:
		info_label.text = tr("HINT_CHOOSE") if empty_slot else tr("HINT_SELECT")


func _tower_name(id: String) -> String:
	return tr("TOWER_" + id.to_upper())


func _label(parent: Control, alignment: HorizontalAlignment) -> Label:
	var label := Label.new()
	label.horizontal_alignment = alignment
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(label)
	return label


func _button(parent: Control, on_pressed: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size.y = BUTTON_HEIGHT
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.pressed.connect(on_pressed)
	parent.add_child(button)
	return button

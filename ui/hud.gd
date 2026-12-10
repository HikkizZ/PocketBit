class_name Hud
extends CanvasLayer
## Clock, level bar, buttons, card choice, pause and end screen.

signal card_chosen(index: int)
signal speed_toggled
signal restart_requested
signal exit_requested
signal pause_toggled

## Cards ignore taps for a moment, so a finger that was aiming does not pick one.
const CARD_GUARD := 0.45
const RARITY_COLORS := {"common": Color("#b0bec5"), "rare": Color("#64b5f6"),
		"epic": Color("#ce93d8"), "turret": Color("#ffd54f")}
const GOOD := Color("#81c784")
const BAD := Color("#e57373")

var stage_label: Label
var clock_label: Label
var level_label: Label
var xp_bar: ProgressBar
var speed_button: Button
var toast: Label
var card_layer: Control
var card_title: Label
var card_buttons: Array[Button] = []
var end_layer: Control
var end_label: Label
var summary_label: Label
var restart_button: Button
var result_label: Label
var exit_button: Button
var pause_button: Button
var pause_layer: Control
var resume_button: Button
var abandon_button: Button

var _card_box: VBoxContainer
var _shown_offer: Array[String] = []
var _guard_left := 0.0
var _toast_left := 0.0


func setup(title: String) -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var theme := Theme.new()
	theme.default_font_size = 28
	root.theme = theme
	add_child(root)
	_build_top(root)
	toast = _label(root, 26)
	toast.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, 20)
	toast.grow_vertical = Control.GROW_DIRECTION_BEGIN
	stage_label.text = title
	_build_cards(root)
	_build_pause(root)
	_build_end(root)


func set_result(text: String) -> void:
	result_label.text = text


func show_toast(text: String) -> void:
	toast.text = text
	_toast_left = 2.0


func refresh(sim: GameSim, delta: float, speed: int, paused: bool) -> void:
	clock_label.text = (format_clock(sim.time) if sim.is_endless()
			else "%s / %s" % [format_clock(sim.time), format_clock(sim.data.stage.duration)])
	pause_layer.visible = paused
	level_label.text = tr("LEVEL") % sim.level
	xp_bar.max_value = sim.xp_needed(sim.level)
	xp_bar.value = xp_bar.max_value if sim.level >= sim.level_cap() else sim.xp
	speed_button.text = "x%d" % speed

	_toast_left -= delta
	toast.visible = _toast_left > 0.0

	_refresh_cards(sim, delta, paused)
	end_layer.visible = sim.is_over()
	if sim.is_over():
		end_label.text = tr("MSG_WON") if sim.phase == GameSim.Phase.WON else tr("MSG_LOST")
		summary_label.text = tr("RUN_SUMMARY") % [sim.level, sim.kills, format_clock(sim.time)]


func _refresh_cards(sim: GameSim, delta: float, paused: bool) -> void:
	card_layer.visible = sim.phase == GameSim.Phase.CHOOSING
	if not card_layer.visible:
		_shown_offer.clear()
		return
	if sim.offer != _shown_offer:
		_shown_offer = sim.offer.duplicate()
		_guard_left = CARD_GUARD
		card_title.text = tr("LEVEL_UP") % sim.level
		_fill_cards(sim)
	# Resuming from pause guards again, so a double tap cannot pick a card.
	_guard_left = CARD_GUARD if paused else _guard_left - delta
	for button in card_buttons:
		button.disabled = _guard_left > 0.0


func _fill_cards(sim: GameSim) -> void:
	for button in card_buttons:
		_card_box.remove_child(button)
		button.queue_free()
	card_buttons.clear()
	for i in sim.offer.size():
		var card := CardText.describe(sim, sim.offer[i])
		var button := Button.new()
		button.custom_minimum_size.y = 220.0
		button.focus_mode = Control.FOCUS_NONE
		button.pressed.connect(_choose.bind(i))
		_card_box.add_child(button)
		card_buttons.append(button)

		var lines := VBoxContainer.new()
		lines.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 14)
		lines.alignment = BoxContainer.ALIGNMENT_CENTER
		lines.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(lines)
		_label(lines, 34, RARITY_COLORS[card.rarity]).text = card.title
		_label(lines, 22, Color("#90a4ae")).text = card.subtitle
		for line: Dictionary in card.lines:
			_label(lines, 26, GOOD if line.good else BAD).text = line.text


## Forgetting the offer makes the next one rebuild and guard, even if it is identical.
func _choose(index: int) -> void:
	_shown_offer.clear()
	card_chosen.emit(index)


func _build_top(root: Control) -> void:
	var panel := PanelContainer.new()
	panel.set_anchors_preset(Control.PRESET_TOP_WIDE)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.08, 0.09, 0.14, 0.85)
	style.set_content_margin_all(14.0)
	panel.add_theme_stylebox_override("panel", style)
	root.add_child(panel)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 18)
	panel.add_child(row)
	speed_button = Button.new()
	speed_button.custom_minimum_size = Vector2(88, 88)
	speed_button.focus_mode = Control.FOCUS_NONE
	speed_button.pressed.connect(speed_toggled.emit)
	row.add_child(speed_button)

	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var titles := HBoxContainer.new()
	column.add_child(titles)
	stage_label = _label(titles, 28)
	stage_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	clock_label = _label(titles, 28)
	clock_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var bar_row := HBoxContainer.new()
	column.add_child(bar_row)
	level_label = _label(bar_row, 24)
	xp_bar = ProgressBar.new()
	xp_bar.show_percentage = false
	xp_bar.custom_minimum_size.y = 22.0
	xp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	xp_bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp_bar.add_theme_stylebox_override("background", _flat(Color("#24304a")))
	xp_bar.add_theme_stylebox_override("fill", _flat(Color("#4dd0e1")))
	bar_row.add_child(xp_bar)

	pause_button = Button.new()
	pause_button.text = "II"
	pause_button.custom_minimum_size = Vector2(88, 88)
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.pressed.connect(pause_toggled.emit)
	row.add_child(pause_button)


func _flat(color: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = color
	style.set_corner_radius_all(6)
	return style


func _build_cards(root: Control) -> void:
	card_layer = _overlay(root)
	_card_box = VBoxContainer.new()
	_card_box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)
	_card_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_card_box.add_theme_constant_override("separation", 22)
	card_layer.add_child(_card_box)
	card_title = _label(_card_box, 38)


func _build_end(root: Control) -> void:
	end_layer = _overlay(root)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 30)
	end_layer.add_child(box)
	end_label = _label(box, 40)
	summary_label = _label(box, 28)
	result_label = _label(box, 30, Color("#ffd54f"))
	restart_button = _menu_button(box, "BTN_RESTART", restart_requested.emit)
	exit_button = _menu_button(box, "BTN_MENU", exit_requested.emit)


func _build_pause(root: Control) -> void:
	pause_layer = _overlay(root)
	var box := VBoxContainer.new()
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 60)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 30)
	pause_layer.add_child(box)
	_label(box, 40).text = tr("PAUSED")
	resume_button = _menu_button(box, "BTN_RESUME", pause_toggled.emit)
	abandon_button = _menu_button(box, "BTN_ABANDON", exit_requested.emit)


func _menu_button(parent: Node, key: String, action: Callable) -> Button:
	var button := Button.new()
	button.text = tr(key)
	button.custom_minimum_size.y = 100.0
	button.focus_mode = Control.FOCUS_NONE
	button.pressed.connect(action)
	parent.add_child(button)
	return button


## A dimmed full-screen layer that swallows every tap.
func _overlay(root: Control) -> Control:
	var layer := ColorRect.new()
	layer.color = Color(0.02, 0.03, 0.07, 0.82)
	layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.visible = false
	root.add_child(layer)
	return layer


func _label(parent: Node, font_size: int, color := Color.WHITE) -> Label:
	var label := Label.new()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(label)
	return label


static func format_clock(seconds: float) -> String:
	return "%02d:%02d" % [int(seconds) / 60, int(seconds) % 60]

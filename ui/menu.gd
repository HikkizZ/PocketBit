class_name Menu
extends CanvasLayer
## Home, stage list and permanent tree.

signal stage_chosen(stage_id: String)
signal endless_chosen
signal daily_chosen
## Something was bought, so the save must be written.
signal purchased
## Any button was pressed.
signal clicked

const ACCENT := Color("#ffd54f")
const DIM := Color("#90a4ae")

var progression: Progression
## "home", "stages" or "tree".
var screen := "home"
## Buttons of the current screen by id, also used by the play-through script.
var buttons: Dictionary = {}

var _box: VBoxContainer


func setup(progress: Progression) -> void:
	progression = progress
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	var theme := Theme.new()
	theme.default_font_size = 28
	root.theme = theme
	add_child(root)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 40)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	# Without it, a finger that rolls a couple of pixels scrolls instead of tapping.
	scroll.scroll_deadzone = 24
	root.add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_box.add_theme_constant_override("separation", 18)
	scroll.add_child(_box)
	open("home")


func open(which: String) -> void:
	screen = which
	buttons.clear()
	for child in _box.get_children():
		_box.remove_child(child)
		child.queue_free()
	match which:
		"home":
			_build_home()
		"stages":
			_build_stages()
		"tree":
			_build_tree()


func _build_home() -> void:
	var save := progression.save
	_label("ORBITAL BASTION", 56, ACCENT)
	_label(tr("CORES") % save.cores, 30, DIM)
	_button("campaign", tr("MENU_CAMPAIGN"), open.bind("stages"))
	var endless := _button("endless", tr("MENU_ENDLESS"), endless_chosen.emit)
	endless.disabled = not progression.is_endless_open()
	if endless.disabled:
		_label(tr("ENDLESS_LOCKED"), 22, DIM)
	elif save.best_endless > 0.0:
		_label(tr("BEST_TIME") % Hud.format_clock(save.best_endless), 22, DIM)
	_button("daily", tr("MENU_DAILY"), daily_chosen.emit)
	if save.daily_date == Time.get_date_string_from_system():
		_label(tr("BEST_TODAY") % save.daily_best, 22, DIM)
	_button("tree", tr("MENU_TREE"), open.bind("tree"))


func _build_stages() -> void:
	_label(tr("MENU_CAMPAIGN"), 40, ACCENT)
	var stages: Array = progression.defs.stages
	for i in stages.size():
		var id: String = stages[i]
		var text := tr("STAGE") % (i + 1)
		if id in progression.save.stages_won:
			text += "  ★"
		var button := _button(id, text, stage_chosen.emit.bind(id), 80.0)
		button.disabled = not progression.is_stage_open(stages, i)
	_button("back", tr("BTN_BACK"), open.bind("home"))


func _build_tree() -> void:
	_label(tr("MENU_TREE"), 40, ACCENT)
	_label(tr("CORES") % progression.save.cores, 30, DIM)
	for id: String in progression.defs.tree:
		var costs: Array = progression.defs.tree[id].costs
		var cost := progression.cost_of(id)
		var text := "%s  %d/%d\n%s" % [tr("NODE_" + id.to_upper()), progression.level_of(id),
				costs.size(), tr("NODE_" + id.to_upper() + "_DESC")]
		if cost < 0:
			text += "\n" + tr("NODE_COMPLETE")
		elif not progression.is_available(id):
			text += "\n" + tr("NODE_NEEDS") % tr("NODE_" + progression.defs.tree[id].requires.to_upper())
		else:
			text += "\n" + tr("CORES") % cost
		var button := _button(id, text, _buy.bind(id), 120.0)
		button.add_theme_font_size_override("font_size", 24)
		button.disabled = not progression.can_buy(id)
	_button("back", tr("BTN_BACK"), open.bind("home"))


func _buy(id: String) -> void:
	if progression.buy(id):
		purchased.emit()
		open("tree")


func _button(id: String, text: String, action: Callable, height := 100.0) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size.y = height
	button.focus_mode = Control.FOCUS_NONE
	# Lets a drag that starts on a button still scroll the list.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.pressed.connect(clicked.emit)
	button.pressed.connect(action)
	_box.add_child(button)
	buttons[id] = button
	return button


func _label(text: String, font_size: int, color: Color) -> void:
	var label := Label.new()
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	_box.add_child(label)

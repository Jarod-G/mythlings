class_name SavedTeamsSheet
extends ColorRect
## The saved teams of the placement screen (#748): one card per slot with its name, its portraits and
## its power, then "Charger", "Sauver", "Nom" and "Vider". Replacing and emptying ask first. Display
## only: the screen loads a team and `main.gd` stores the changes.

## The player wants `units` (C1 units with their cell and orders) stored under `team_name` in `slot`;
## no unit frees it.
signal slot_changed(slot: int, team_name: String, units: Array)
signal load_requested(units: Array)

const PORTRAIT := Vector2(48, 48)
const ACTION_SIZE := Vector2(64, 48)

var _slots: Array = []
var _current: Array = []
var _elements := {}
var _powers := {}
var _rows := VBoxContainer.new()
var _ask: GamePopup
var _entry: LineEdit


func _init() -> void:
	color = GamePopup.DIM
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func _ready() -> void:
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 8)
	add_child(margin)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.size_flags_vertical = SIZE_SHRINK_CENTER
	margin.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var title := GamePopup.make_line(&"SectionLabel")
	title.text = tr("ui.teams.title")
	column.add_child(title)
	_rows.add_theme_constant_override("separation", 8)
	column.add_child(_rows)
	var close := Button.new()
	close.text = tr("ui.letter.close")
	close.custom_minimum_size = Vector2(0, 48)
	close.pressed.connect(hide)
	column.add_child(close)


## `slots` as `PlayerState.get_saved_teams`, `current` the units on the grid now.
func show_slots(slots: Array, current: Array, elements: Dictionary, powers: Dictionary) -> void:
	_slots = slots
	_current = current
	_elements = elements
	_powers = powers
	_close_ask()
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	for slot in _slots.size():
		_rows.add_child(_row(slot))
	show()


## The name shown for `slot`: a slot restored from the cloud only kept its number.
func name_of(slot: int) -> String:
	var stored: String = _slots[slot]["name"] if _slots[slot] != null else ""
	return tr("ui.teams.default") % (slot + 1) if stored in ["", str(slot + 1)] else stored


## The buttons of `slot`: "load", "save", "rename", "empty".
func get_action(slot: int, action: String) -> Button:
	return _rows.get_child(slot).find_child(action, true, false)


func get_popup() -> GamePopup:
	return _ask


func get_name_entry() -> LineEdit:
	return _entry


func _row(slot: int) -> Control:
	var filled: bool = _slots[slot] != null
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	var head := HBoxContainer.new()
	box.add_child(head)
	var name_label := Label.new()
	name_label.theme_type_variation = &"SmallLabel"
	name_label.add_theme_color_override("font_color", UiPalette.GOLD)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.text = name_of(slot) if filled else tr("ui.teams.free") % (slot + 1)
	head.add_child(name_label)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.custom_minimum_size.y = PORTRAIT.y
	box.add_child(line)
	if filled:
		var power := 0
		for unit: Dictionary in _slots[slot]["units"]:
			var id: String = unit["monster_id"]
			power += int(_powers.get(id, 0))
			var portrait := MonsterPortrait.new()
			portrait.custom_minimum_size = PORTRAIT
			line.add_child(portrait)
			portrait.show_monster(id, _elements.get(id, ""), true)
		var power_label := Label.new()
		power_label.theme_type_variation = &"SmallLabel"
		power_label.text = tr("ui.team.power") % NumberFormat.compact(power)
		head.add_child(power_label)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 6)
	box.add_child(actions)
	_add_action(actions, "load", filled,
			func() -> void:
				hide()
				load_requested.emit(_slots[slot]["units"].duplicate(true)))
	_add_action(actions, "save", not _current.is_empty(), _save.bind(slot))
	_add_action(actions, "rename", filled, _rename.bind(slot))
	_add_action(actions, "empty", filled, _empty.bind(slot))
	return box


func _add_action(parent: Control, action: String, enabled: bool, call: Callable) -> void:
	var button := Button.new()
	button.name = action
	button.text = tr("ui.teams.%s" % action)
	button.disabled = not enabled
	button.custom_minimum_size = ACTION_SIZE
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(call)
	parent.add_child(button)


func _save(slot: int) -> void:
	var team_name := name_of(slot)
	var store := func() -> void: slot_changed.emit(slot, team_name, _current.duplicate(true))
	if _slots[slot] == null:
		store.call()
		return
	_confirm(slot, "ui.teams.replace_ask", "ui.teams.replace", store)


func _empty(slot: int) -> void:
	_confirm(slot, "ui.teams.empty_ask", "ui.teams.empty",
			func() -> void: slot_changed.emit(slot, "", []))


func _rename(slot: int) -> void:
	_open_ask(GamePopup.Place.TOP, tr("ui.teams.rename_title"))
	_entry = LineEdit.new()
	_entry.max_length = PlayerState.SAVED_TEAM_NAME_MAX
	_entry.text = name_of(slot)
	_entry.custom_minimum_size.y = 48
	_ask.add_content(_entry)
	var ok := _ask.add_button(tr("ui.teams.ok"), true)
	var units: Array = _slots[slot]["units"].duplicate(true)
	ok.pressed.connect(func() -> void:
		var team_name := _entry.text.strip_edges()
		_close_ask()
		slot_changed.emit(slot, team_name, units))
	_entry.text_changed.connect(func(text: String) -> void: ok.disabled = text.strip_edges() == "")
	_ask.add_button(tr("ui.teams.cancel")).pressed.connect(_close_ask)


## Asks before `action` on the team of `slot`, headed by its name.
func _confirm(slot: int, question_key: String, yes_key: String, action: Callable) -> void:
	_open_ask(GamePopup.Place.CENTER, name_of(slot))
	var line := GamePopup.make_line()
	line.text = tr(question_key)
	_ask.add_content(line)
	_ask.add_button(tr(yes_key), true).pressed.connect(func() -> void:
		_close_ask()
		action.call())
	_ask.add_button(tr("ui.teams.cancel")).pressed.connect(_close_ask)


func _open_ask(place: GamePopup.Place, title: String) -> void:
	_close_ask()
	_ask = GamePopup.new(place)
	_ask.set_title(title)
	add_child(_ask)


func _close_ask() -> void:
	if _ask:
		remove_child(_ask)
		_ask.queue_free()
		_ask = null
		_entry = null

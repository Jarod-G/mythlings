class_name LostEchoesScreen
extends Control
## "Les Échos perdus" (E17-12): the tower of the week, top floor first, under the modifier the team
## has to respect and the chest of the summit. A tap on the current floor, or the main button, asks
## for the placement. All rules are the core `LostEchoes`'. Display only.

## "Back": to the Événements tab.
signal back_requested
## The placement for the current floor.
signal place_requested

const ROW_HEIGHT := 56
const PORTRAIT_SIZE := Vector2(40, 40)

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _rules: LostEchoes
var _catalog: MonsterCatalog
var _back := Button.new()
var _modifier := Label.new()
var _chest := HBoxContainer.new()
var _scroll := ScrollContainer.new()
var _floors := VBoxContainer.new()
var _fight := Button.new()
var _rows: Array[Button] = []  # index = floor - 1


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.lost_echoes.title"
	title.add_theme_font_size_override("font_size", 24)
	ScreenTemplate.apply(layout, title, _back)
	_back.pressed.connect(func() -> void: back_requested.emit())
	_modifier.theme_type_variation = &"SectionLabel"
	_modifier.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_modifier.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_modifier)
	_chest.alignment = BoxContainer.ALIGNMENT_CENTER
	_chest.add_theme_constant_override(&"separation", 4)
	layout.add_child(_chest)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_scroll)
	_floors.size_flags_horizontal = SIZE_EXPAND_FILL
	_floors.add_theme_constant_override(&"separation", 4)
	_scroll.add_child(_floors)
	_fight.custom_minimum_size = Vector2(0, 56)
	_fight.pressed.connect(func() -> void: place_requested.emit())
	layout.add_child(_fight)
	ScreenTemplate.pin_primary(layout, [_fight])


## Call once.
func setup(loader: DataLoader) -> void:
	_rules = LostEchoes.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)


func show_state(state: PlayerState) -> void:
	var view := _rules.view(state, GameDay.of(clock.call()))
	var current: int = view["floor"] + 1
	var done := current > _rules.floor_count()
	_modifier.text = tr("ui.lost_echoes.banner") % tr(_rules.modifier_of(view["week"])["name_key"])
	_show_chest(done)
	_clear(_floors)
	_rows.clear()
	_rows.resize(_rules.floor_count())
	for number in range(_rules.floor_count(), 0, -1):
		var row := _floor_row(_rules.floor_at(number), current)
		_rows[number - 1] = row
		_floors.add_child(row)
	_fight.disabled = done
	_fight.text = tr("ui.lost_echoes.done") if done else tr("ui.lost_echoes.fight") % current
	if not done:
		_scroll_to.call_deferred(_rows[current - 1])


func get_modifier_text() -> String:
	return _modifier.text


func get_fight_button() -> Button:
	return _fight


func get_back_button() -> Button:
	return _back


func get_floor_button(number: int) -> Button:
	return _rows[number - 1]


func get_floor_count() -> int:
	return _rows.size()


func _scroll_to(row: Control) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(row):
		# In the middle: the cleared floors show under it.
		_scroll.scroll_vertical = int(row.position.y - (_scroll.size.y - row.size.y) / 2.0)


func _show_chest(taken: bool) -> void:
	_clear(_chest)
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.text = tr("ui.lost_echoes.chest_taken" if taken else "ui.lost_echoes.chest")
	_chest.add_child(label)
	var rewards: Dictionary = _rules.floor_at(_rules.floor_count())["rewards"]
	for currency: String in rewards:
		var chip := CurrencyChip.new()
		_chest.add_child(chip)
		chip.show_amount(currency, rewards[currency], "+")


func _floor_row(data: Dictionary, current: int) -> Button:
	var number: int = data["floor"]
	var row := Button.new()
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	row.mouse_filter = Control.MOUSE_FILTER_PASS  # a drag on a row scrolls the tower
	row.disabled = number != current
	row.theme_type_variation = &"PrimaryButton" if number == current else &"GhostButton"
	row.pressed.connect(func() -> void: place_requested.emit())
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(line)
	var name_label := Label.new()
	name_label.theme_type_variation = &"SmallLabel"
	name_label.text = tr("ui.lost_echoes.floor") % [number, data["enemy_level"]]
	if number < current:
		name_label.text += "\n" + tr("ui.lost_echoes.cleared")
	if number == current:  # dim text is unreadable on the amber button
		name_label.add_theme_color_override(&"font_color", UiPalette.PRIMARY_TEXT)
		name_label.add_theme_constant_override(&"outline_size", 0)
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(name_label)
	for enemy: Dictionary in data["enemies"]:
		var id: String = enemy["monster_id"]
		var portrait := MonsterPortrait.new()
		portrait.usual_colours = true
		portrait.custom_minimum_size = PORTRAIT_SIZE
		portrait.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(portrait)
		portrait.show_monster(id, _catalog.get_def(id).element, true)
	return row


static func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

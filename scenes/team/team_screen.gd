class_name TeamScreen
extends Control
## The Team tab (E7-5): every owned monster, tapped to put it in the team or send it to the bench,
## where it goes on expedition. Each change is saved through the core at once. Placing the team on
## the grid stays on the placement screen.

const ROW_HEIGHT := 64
const MARGIN := 8

## Current Unix time in seconds, given by the owner (the state records when it changed).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _catalog: MonsterCatalog
var _state: PlayerState
var _rows := {}  # monster id -> Button
var _glossary := GlossaryRow.new()

@onready var _title: Label = %Title
@onready var _count: Label = %Count
@onready var _list: VBoxContainer = %List
@onready var _hint: Label = %Hint


func _ready() -> void:
	_title.text = tr("ui.nav.team")
	_count.add_sibling(_glossary)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_catalog = MonsterCatalog.load_from(loader)


## Lists the monsters `state` owns, highest level first.
func show_state(state: PlayerState) -> void:
	_state = state
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	var ids := Array(state.get_monster_ids()).filter(_catalog.has)
	ids.sort_custom(func(a: String, b: String) -> bool:
		return [-state.get_monster(a)["level"], a] < [-state.get_monster(b)["level"], b])
	for id: String in ids:
		var row := _make_row(id)
		_list.add_child(row)
		_rows[id] = row
	_refresh()


## Adds `monster_id` to the team, or sends it to the bench.
func toggle(monster_id: String) -> void:
	var team := _state.get_team()
	var full := team.size() >= PlayerState.TEAM_SIZE_MAX and not TeamPicks.has(team, monster_id)
	if not full:
		var errors := _state.set_team(TeamPicks.toggled(team, monster_id), clock.call())
		if not errors.is_empty():
			push_warning("team: %s" % "; ".join(errors))
	_refresh()
	if full:
		_hint.text = tr("ui.team.full")


func get_row(monster_id: String) -> Button:
	return _rows.get(monster_id)


## Monster ids in list order.
func get_row_ids() -> Array:
	return _rows.keys()


func get_status_text(monster_id: String) -> String:
	return _rows[monster_id].get_meta(&"status").text


func get_glossary() -> GlossaryRow:
	return _glossary


## The traits of the team's monsters, then the hidden links.
func _show_glossary() -> void:
	var terms := []
	for unit: Dictionary in _state.get_team():
		if _catalog.has(unit["monster_id"]):
			var definition := _catalog.get_def(unit["monster_id"])
			terms.append_array([definition.element, definition.role, definition.lineage])
	_glossary.show_terms(terms + ["hidden_links"])


func get_count_text() -> String:
	return _count.text


func get_hint_text() -> String:
	return _hint.text


func _refresh() -> void:
	_show_glossary()
	var team := _state.get_team()
	for id: String in _rows:
		var picked := TeamPicks.has(team, id)
		_rows[id].set_pressed_no_signal(picked)
		var status: Label = _rows[id].get_meta(&"status")
		status.text = tr("ui.team.picked" if picked else "ui.team.bench")
		status.add_theme_color_override("font_color",
				UiPalette.GOLD if picked else UiPalette.TEXT_DIM)
	_count.text = tr("ui.team.count") % [team.size(), PlayerState.TEAM_SIZE_MAX]
	_hint.text = tr("ui.team.empty" if _rows.is_empty() else "ui.team.bench_hint")


func _make_row(id: String) -> Button:
	var row := Button.new()
	row.theme_type_variation = &"CardButton"
	row.toggle_mode = true
	row.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	# Lets a finger drag scroll the list.
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := HBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", MARGIN)
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, MARGIN)
	row.add_child(box)
	var badge := ElementBadge.new()
	badge.element_id = _catalog.get_def(id).element
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.size_flags_vertical = SIZE_SHRINK_CENTER
	box.add_child(badge)
	var names := VBoxContainer.new()
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override("separation", 0)
	box.add_child(names)
	var title := Label.new()
	title.text = tr("monster.%s.name" % id)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	names.add_child(title)
	var level := Label.new()
	level.text = tr("ui.team.level") % _state.get_monster(id)["level"]
	level.theme_type_variation = &"SmallLabel"
	names.add_child(level)
	var status := Label.new()
	status.theme_type_variation = &"SmallLabel"
	status.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	box.add_child(status)
	row.set_meta(&"status", status)
	row.pressed.connect(toggle.bind(id))
	return row

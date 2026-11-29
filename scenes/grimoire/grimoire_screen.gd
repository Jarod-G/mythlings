class_name GrimoireScreen
extends Control
## The Grimoire (E7-3): every monster in a grid, grey silhouettes for those not owned, and a sheet
## on tap; the sheet of an owned monster opens its progression screen (E7-4).

const COLUMNS := 4
const CELL_SIZE := Vector2(80, 112)
const NAME_LINES := 3
## Narrow, so that the longest names fit without splitting a word.
const CELL_MARGIN := 1
const PORTRAIT_SIZE := Vector2(48, 48)

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Passed to the monster screen, see `MonsterScreen.cap_source`.
var cap_source: Callable = func() -> int: return 0

var _catalog: MonsterCatalog
var _state: PlayerState
var _cells := {}  # monster id -> Button
var _upgrade_id := ""

@onready var _title: Label = %Title
@onready var _count: Label = %Count
@onready var _grid: GridContainer = %Grid
@onready var _sheet: MonsterSheet = %Sheet
@onready var _upgrade: MonsterScreen = %Upgrade


func _ready() -> void:
	_title.text = tr("ui.nav.grimoire")
	_grid.columns = COLUMNS
	_sheet.upgrade_requested.connect(open_upgrade)
	# The sheet under the progression screen shows the new level and stats at once.
	_upgrade.upgraded.connect(func() -> void: open_sheet(_upgrade_id))


## Builds the grid from `loader`'s data tables. Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_catalog = MonsterCatalog.load_from(loader)
	_sheet.setup(loader)
	_upgrade.setup(loader)
	for id in _sorted_ids():
		var cell := _make_cell(id)
		_grid.add_child(cell)
		_cells[id] = cell


## Updates the grid for `state` and closes the sheet.
func show_state(state: PlayerState) -> void:
	_state = state
	var owned := 0
	for id: String in _cells:
		var has := state.owns(id)
		owned += int(has)
		var portrait: MonsterPortrait = _cells[id].get_meta(&"portrait")
		portrait.show_monster(id, _catalog.get_def(id).element, has)
	_count.text = tr("ui.grimoire.count") % [owned, _cells.size()]
	close_sheet()


func open_sheet(monster_id: String) -> void:
	_sheet.show_monster(_catalog.get_def(monster_id), _state)


## Opens the progression screen of an owned monster, over its sheet.
func open_upgrade(monster_id: String) -> void:
	_upgrade_id = monster_id
	_upgrade.clock = clock
	_upgrade.cap_source = cap_source
	_upgrade.show_monster(_catalog.get_def(monster_id), _state)


## Closes what is on top: a panel of the progression screen, that screen, otherwise the sheet.
func go_back() -> void:
	if _upgrade.visible:
		_upgrade.go_back()
	else:
		_sheet.hide()


func close_sheet() -> void:
	_upgrade.hide()
	_sheet.hide()


func is_sheet_open() -> bool:
	return _sheet.visible


func get_sheet() -> MonsterSheet:
	return _sheet


func get_upgrade_screen() -> MonsterScreen:
	return _upgrade


func get_cell(monster_id: String) -> Button:
	return _cells.get(monster_id)


## Monster ids in grid order.
func get_cell_ids() -> Array:
	return _cells.keys()


func get_count_text() -> String:
	return _count.text


## By element, then from common to legendary.
func _sorted_ids() -> Array:
	var ids := Array(_catalog.ids())
	ids.sort_custom(func(a: String, b: String) -> bool:
		return _sort_key(a) < _sort_key(b))
	return ids


func _sort_key(id: String) -> Array:
	var definition := _catalog.get_def(id)
	return [MonsterDef.ELEMENTS.find(definition.element),
			MonsterDef.RARITIES.find(definition.rarity), id]


func _make_cell(id: String) -> Button:
	var cell := Button.new()
	cell.custom_minimum_size = CELL_SIZE
	cell.clip_contents = true
	# Lets a finger drag scroll the grid.
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, CELL_MARGIN)
	cell.add_child(box)
	var portrait := MonsterPortrait.new()
	portrait.custom_minimum_size = PORTRAIT_SIZE
	portrait.size_flags_horizontal = SIZE_SHRINK_CENTER
	box.add_child(portrait)
	var label := Label.new()
	label.text = tr("monster.%s.name" % id)
	label.theme_type_variation = &"SmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.max_lines_visible = NAME_LINES
	label.add_theme_constant_override("line_spacing", 0)
	box.add_child(label)
	cell.set_meta(&"portrait", portrait)
	cell.pressed.connect(open_sheet.bind(id))
	return cell

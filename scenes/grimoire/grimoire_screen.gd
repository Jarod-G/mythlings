class_name GrimoireScreen
extends Control
## The Grimoire (E7-3): every monster in a grid, grey silhouettes for those not owned, and a sheet
## on tap; the sheet of an owned monster holds its progression screen (E7-4, E10-23). The grid shows the
## completion per region and element and filters by element and by state (E10-5).

## The sheet asked for a chapter of the Book.
signal book_requested(chapter: String)
## The sheet closed: what the player upgraded may change the badges of the bar.
signal sheet_closed
## A monster's sheet was shown: its card no longer carries the "new" mark.
signal sheet_shown(monster_id: String)


const COLUMNS := 4
## Room for a name on three lines and the capture place of a met monster; four columns and the
## scroll bar fit between the screen margins.
const CELL_SIZE := Vector2(78, 136)
const NAME_LINES := 3
## Narrow, so that the longest names fit without splitting a word.
const CELL_MARGIN := 1
const PORTRAIT_SIZE := Vector2(48, 48)

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Passed to the monster screen, see `MonsterScreen.cap_source`.
var cap_source: Callable = func() -> int: return 0
## True for a monster the player captured and has not opened the sheet of yet: a "!" on its card (E10-62).
var is_new: Callable = func(_id: String) -> bool: return false

var _catalog: MonsterCatalog
var _state: PlayerState
var _cells := {}  # monster id -> Button
var _upgrade_id := ""
## The monsters the arrows of the sheet go through.
var _sequence: Array = []
var _info: Grimoire
var _insight: TeamInsight
var _regions := Label.new()
## Shows the completion per region.
var _regions_button := Button.new()
var _element_filter := OptionButton.new()
var _status_filter := OptionButton.new()
## The elements offered, in filter order after "all".
var _elements := PackedStringArray()

@onready var _title: Label = %Title
@onready var _count: Label = %Count
@onready var _grid: GridContainer = %Grid
@onready var _sheet: MonsterSheet = %Sheet
@onready var _upgrade: MonsterScreen = %Upgrade


func _ready() -> void:
	_title.text = tr("ui.nav.grimoire")
	ScreenTemplate.apply(_title.get_parent(), _title)
	_grid.columns = COLUMNS
	_regions.theme_type_variation = &"SmallLabel"
	_regions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_regions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_regions.hide()
	_count.add_sibling(_regions)
	_regions_button.text = tr("ui.grimoire.regions")
	_regions_button.toggle_mode = true
	_regions_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_count.add_sibling(_regions_button)
	_regions_button.custom_minimum_size = Vector2(0, 48)
	_regions_button.toggled.connect(func(on: bool) -> void: _regions.visible = on)
	var filters := HBoxContainer.new()
	filters.add_theme_constant_override("separation", 8)
	_regions.add_sibling(filters)
	for filter: OptionButton in [_element_filter, _status_filter]:
		filter.custom_minimum_size = Vector2(0, 48)
		filter.size_flags_horizontal = SIZE_EXPAND_FILL
		filter.clip_text = true
		# The two share the line, whatever their longest choice.
		filter.fit_to_longest_item = false
		filter.item_selected.connect(func(_index: int) -> void: _apply_filters())
		filters.add_child(filter)
	_status_filter.add_item(tr("ui.grimoire.filter.all_states"))
	for status in Grimoire.STATUSES:
		_status_filter.add_item(tr("ui.grimoire.filter.%s" % status))
	_sheet.cap_source = func() -> int: return cap_source.call()
	_sheet.upgrade_requested.connect(open_upgrade)
	# Closing the sheet with its button closes the progression screen too.
	_sheet.hidden.connect(func() -> void: _upgrade.hide())
	_sheet.step_requested.connect(_step)
	_sheet.book_requested.connect(func(chapter: String) -> void: book_requested.emit(chapter))
	# The sheet under the progression screen shows the new level and stats at once.
	_upgrade.upgraded.connect(func() -> void: _show_sheet(_upgrade_id))


## Builds the grid from `loader`'s data tables. Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_catalog = MonsterCatalog.load_from(loader)
	_sheet.setup(loader)
	_upgrade.setup(loader)
	_upgrade.reparent(_sheet.get_upgrade_box())
	_upgrade.owner = self
	_upgrade.embed(self)
	_info = Grimoire.load_from(loader)
	_insight = TeamInsight.load_from(loader)
	for id in _sorted_ids():
		var cell := _make_cell(id)
		_grid.add_child(cell)
		_cells[id] = cell
		var element := _catalog.get_def(id).element
		if not element in _elements:
			_elements.append(element)
	_element_filter.add_item(tr("ui.grimoire.filter.all_elements"))
	for element in _elements:
		_element_filter.add_item(element)


## Updates the grid for `state` and closes the sheet.
func show_state(state: PlayerState) -> void:
	_state = state
	var owned := 0
	for id: String in _cells:
		var has := state.owns(id)
		owned += int(has)
		var portrait: MonsterPortrait = _cells[id].get_meta(&"portrait")
		portrait.show_monster(id, _catalog.get_def(id).element, has)
		_show_cell_texts(id, Grimoire.status(state, id))
		_cells[id].get_meta(&"max_outline").visible = has and _is_max_awakened(state, id)
		# A monster never met stays neutral.
		_cells[id].get_meta(&"backdrop").element_id = "" 				if Grimoire.status(state, id) == Grimoire.UNKNOWN else _catalog.get_def(id).element
	_refresh_badges()
	_count.text = tr("ui.grimoire.count") % [owned, _cells.size()]
	_regions.text = " · ".join(PackedStringArray(Array(_info.regions()).map(
			func(region: String) -> String: return tr("ui.grimoire.completion") % [
					tr("region.%s.name" % region), _info.region_completion(state, region)])))
	for i in _elements.size():
		_element_filter.set_item_text(i + 1, tr("ui.grimoire.completion") % [
				tr("element.%s.name" % _elements[i]),
				_info.element_completion(state, _elements[i])])
	_apply_filters()
	close_sheet()


## Marks the cards of the monsters that can be upgraded, by the rule of the team screen.
func _refresh_badges() -> void:
	for id: String in _cells:
		_cells[id].get_meta(&"badge").visible = _state.owns(id) and (is_new.call(id)
				or _insight.is_upgradable(_state, id, cap_source.call()))


## The name under the portrait ("???" while unknown) and, for a met monster, where to capture it.
func _show_cell_texts(id: String, status: String) -> void:
	var label: Label = _cells[id].get_meta(&"label")
	label.text = tr(MonsterSheet.UNKNOWN_NAME_KEY) if status == Grimoire.UNKNOWN \
			else tr("monster.%s.name" % id)
	var place := _info.first_source(id) if status == Grimoire.SEEN else {}
	var source: Label = _cells[id].get_meta(&"source")
	source.visible = not place.is_empty()
	if place.is_empty():
		source.text = ""
	elif place["region"] == "":
		source.text = tr("ui.grimoire.cell_source_well") % place["number"]
	else:
		source.text = tr("ui.grimoire.cell_source") % [
				tr("region.%s.short" % place["region"]), place["number"]]


## The element of the backdrop of a card, "" for a neutral one.
func get_cell_style(monster_id: String) -> String:
	return _cells[monster_id].get_meta(&"backdrop").element_id


## Where a met monster can be captured, "" on the other cells.
func get_cell_source_text(monster_id: String) -> String:
	return _cells[monster_id].get_meta(&"source").text


## Opens the sheet of a monster; the arrows go through `sequence`, the cards shown by default.
func open_sheet(monster_id: String, sequence: Array = []) -> void:
	_sequence = sequence if not sequence.is_empty() else get_shown_ids()
	_show_sheet(monster_id)


func _show_sheet(monster_id: String) -> void:
	sheet_shown.emit(monster_id)
	var at := _sequence.find(monster_id)
	_sheet.set_neighbours(at > 0, at >= 0 and at < _sequence.size() - 1)
	_sheet.show_monster(_catalog.get_def(monster_id), _state)


func _step(step: int) -> void:
	var at := _sequence.find(_sheet.get_monster_id()) + step
	if at >= 0 and at < _sequence.size():
		_upgrade.hide()
		_show_sheet(_sequence[at])


## Shows only the monsters of `element` ("" for all) in `status` (of `Grimoire.STATUSES`, "" for
## all).
func filter_by(element: String, status: String) -> void:
	_element_filter.select(_elements.find(element) + 1)
	_status_filter.select(Grimoire.STATUSES.find(status) + 1)
	_apply_filters()


func get_shown_ids() -> Array:
	return _cells.keys().filter(func(id: String) -> bool: return _cells[id].visible)


func get_regions_button() -> Button:
	return _regions_button


func is_completion_shown() -> bool:
	return _regions.visible



func get_regions_text() -> String:
	return _regions.text


## Fills the upgrades of the sheet's stats tab with the progression screen of an owned monster.
func open_upgrade(monster_id: String) -> void:
	if _sheet.get_tab() != "stats":
		_sheet.show_tab("stats")
		return
	# Refreshed after an upgrade: an open relic or talent panel stays.
	if _upgrade.visible and _upgrade_id == monster_id:
		return
	_upgrade_id = monster_id
	_upgrade.clock = clock
	_upgrade.cap_source = cap_source
	_upgrade.show_monster(_catalog.get_def(monster_id), _state)


## Closes what is on top: a relic or talent panel or the recap, otherwise the sheet.
func go_back() -> void:
	if _sheet.close_recap():
		return
	if _upgrade.visible and _upgrade.has_open_panel():
		_upgrade.go_back()
	else:
		close_sheet()


func close_sheet() -> void:
	var was_open := _sheet.visible
	_upgrade.hide()
	_sheet.hide()
	if was_open:
		_refresh_badges()
		sheet_closed.emit()


## True when the card of `monster_id` shows the "upgrade available" mark of the team screen.
func has_upgrade_badge(monster_id: String) -> bool:
	return _cells[monster_id].get_meta(&"badge").visible


func is_sheet_open() -> bool:
	return _sheet.visible


func get_upgrade_screen() -> MonsterScreen:
	return _upgrade


func get_sheet() -> MonsterSheet:
	return _sheet


func get_cell(monster_id: String) -> Button:
	return _cells.get(monster_id)


## Monster ids in grid order.
func get_cell_ids() -> Array:
	return _cells.keys()


func get_count_text() -> String:
	return _count.text


func _apply_filters() -> void:
	var element := _element_filter.selected - 1
	var status := _status_filter.selected - 1
	for id: String in _cells:
		_cells[id].visible = (element < 0 or _catalog.get_def(id).element == _elements[element]) \
				and (status < 0 or Grimoire.status(_state, id) == Grimoire.STATUSES[status])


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


## True when the card of `monster_id` shows the golden outline of a max awakening.
func has_max_outline(monster_id: String) -> bool:
	return _cells[monster_id].get_meta(&"max_outline").visible


## Transparent frame with a golden border, for a max-awakened monster.
static func max_outline_style() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0)
	box.border_color = UiPalette.GLOW
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	return box


static func _is_max_awakened(state: PlayerState, id: String) -> bool:
	return state.owns(id) and int(state.get_monster(id)["stars"]) >= PlayerState.STARS_MAX


func _make_cell(id: String) -> Button:
	var cell := Button.new()
	cell.custom_minimum_size = CELL_SIZE
	cell.clip_contents = true
	# Lets a finger drag scroll the grid.
	cell.mouse_filter = Control.MOUSE_FILTER_PASS
	var backdrop := ElementBackdrop.new()
	cell.add_child(backdrop)
	cell.set_meta(&"backdrop", backdrop)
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
	# The golden outline of a monster awakened to the last star (E10-68).
	var outline := Panel.new()
	outline.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outline.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	outline.add_theme_stylebox_override(&"panel", max_outline_style())
	outline.hide()
	cell.add_child(outline)
	cell.set_meta(&"max_outline", outline)
	cell.set_meta(&"portrait", portrait)
	cell.set_meta(&"label", label)
	var source := Label.new()
	source.theme_type_variation = &"SmallLabel"
	source.add_theme_color_override("font_color", UiPalette.GOLD)
	source.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	source.clip_text = true
	source.hide()
	box.add_child(source)
	cell.set_meta(&"source", source)
	cell.pressed.connect(open_sheet.bind(id))
	var badge := Badge.new()
	cell.add_child(badge)
	badge.show_alert()
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -24.0
	badge.offset_right = 0.0
	badge.hide()
	cell.set_meta(&"badge", badge)
	return cell

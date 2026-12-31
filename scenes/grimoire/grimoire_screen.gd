class_name GrimoireScreen
extends Control
## The Grimoire (E7-3, #702): every monster in a grid under the library banner, grey silhouettes for those not owned, and a sheet
## on tap; the sheet of an owned monster holds its progression screen (E7-4, E10-23). The grid shows the
## completion per region and element and filters by element (E10-5). It opens on the captured
## monsters; the "Tous" tab shows them all. Those that can level up now come first, in their own section
## (#917).

## The sheet asked for a chapter of the Book.
signal book_requested(chapter: String)
## The sheet closed: what the player upgraded may change the badges of the bar.
signal sheet_closed
## The player wants the place where `currency` is earned (#902).
signal earn_requested(currency: String)
## A region step was paid: titles and badges may follow (#739).
signal reward_claimed
## A level cap tapped that a region Titan would raise (#890).
signal titan_requested(level_id: String)
signal rank_requested(rank: int)
## A monster's sheet was shown: its card no longer carries the "new" mark.
signal sheet_shown(monster_id: String)


const COLUMNS := 3
const BANNER := "res://assets/sprites/ambiance/library.png"
## The sprites at twice their size.
const PORTRAIT := Vector2(64, 64)
## The library is the header only.
const BANNER_HEIGHT := 144.0
const BANNER_CUT := 20.0
## Room under the title, so that the tabs start below the library.
const HEADER_GAP := 68
const FAINT_MOTIF := 0.16
## The dark strip around the tabs and the filters.
const STRIP := Color("2b211c")
## The orders of the sort button, the first one by default.
const SORTS: Array[String] = ["rarity", "level", "power", "name"]
## The two tabs; "" shows every monster.
const TAB_OWNED := Grimoire.OWNED
const TAB_ALL := ""
## Room for the sprite, a name on two lines, the level and the capture place of a met monster.
const CELL_SIZE := Vector2(108, 148)
const NAME_LINES := 2
const CELL_MARGIN := MonsterCard.MARGIN
## Where names wrap, clear of the frame.
const NAME_ROOM := CELL_SIZE.x - 2.0 * CELL_MARGIN - 8.0

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Passed to the monster screen, see `MonsterScreen.cap_source`.
var cap_source: Callable = func() -> int: return 0
## True for a monster the player captured and has not opened the sheet of yet: a "!" on its card (E10-62).
var is_new: Callable = func(_id: String) -> bool: return false

var _catalog: MonsterCatalog
var _state: PlayerState
var _friendship: Friendship
var _cells := {}  # monster id -> Button
## #917: the levels each owned monster could gain, as of the last fill of the grid; only those above 0.
var _ready_levels := {}
var _ready_grid := GridContainer.new()
var _ready_header: HBoxContainer
var _others_header: HBoxContainer
var _upgrade_id := ""
## The monsters the arrows of the sheet go through.
var _sequence: Array = []
var _info: Grimoire
var _insight: TeamInsight
var _regions := Label.new()
var _region_page := RegionRewards.new()
var _rewards: GrimoireRewards
var _campaign: Campaign
var _regions_alert: Badge
## Shows the completion per region.
var _regions_button := Button.new()
var _duos_button := Button.new()
var _duos_page := DuosPage.new()
var _links: HiddenLinks
var _element_filter := FilterChips.new()
var _sort_button := Button.new()
var _sort := SORTS[0]
## #785: the orders, above the button; anything outside the panel closes it.
var _sort_menu := Control.new()
var _sort_panel := PanelContainer.new()
var _sort_rows := {}  # order -> Button
var _discovery := ProgressBar.new()
## E4 #736: monsters whose rare colours are unlocked.
var _rare_count := Label.new()
var _tabs := FilterChips.new()
## The elements offered, in filter order after "all".
var _elements := PackedStringArray()
## Shown instead of the grid when the filters match nothing.
var _empty := EmptyState.new("nav_grimoire", "ui.grimoire.empty", "ui.grimoire.show_all")

@onready var _title: Label = %Title
@onready var _count: Label = %Count
@onready var _grid: GridContainer = %Grid
@onready var _sheet: MonsterSheet = %Sheet
@onready var _upgrade: MonsterScreen = %Upgrade


## The Souls owned, in the header, left of the title.
var _souls := OwnedPlate.new()
@onready var _scroll: ScrollContainer = _grid.get_parent()


func _ready() -> void:
	_title.text = tr("ui.nav.grimoire")
	ScreenTemplate.apply(_title.get_parent(), _title)
	(_title.get_parent().get_parent() as VBoxContainer).add_theme_constant_override("separation", 6)
	var banner := ScreenBanner.new(BANNER)
	banner.crop(BANNER_HEIGHT, BANNER_CUT)
	add_child(banner)
	move_child(banner, 0)
	_grid.columns = COLUMNS
	_build_sections()
	_regions.theme_type_variation = &"SmallLabel"
	_regions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_regions.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_regions_button.text = tr("ui.grimoire.regions")
	_regions_button.custom_minimum_size = Vector2(0, 48)
	_sort_button.custom_minimum_size = Vector2(0, 48)
	_sort_button.pressed.connect(open_sort_menu)
	_build_sort_menu()
	_regions_button.pressed.connect(open_regions)
	_regions_alert = Badge.attach_alert(_regions_button)
	# On the corner, clear of the word.
	_regions_alert.offset_left = -14.0
	_regions_alert.offset_right = 10.0
	_regions_alert.offset_top = -10.0
	_count.get_parent().add_child(_tabs)
	_count.get_parent().move_child(_tabs, _count.get_index())
	var gap := Control.new()
	gap.custom_minimum_size.y = HEADER_GAP
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_tabs.get_parent().add_child(gap)
	_tabs.get_parent().move_child(gap, _tabs.get_index())
	_tabs.reparent(_strip(_tabs.get_index()))
	_discovery.custom_minimum_size = Vector2(0, 6)
	_discovery.show_percentage = false
	_discovery.size_flags_horizontal = SIZE_EXPAND_FILL
	_discovery.size_flags_vertical = SIZE_SHRINK_CENTER
	_discovery.theme_type_variation = &"AmberBar"
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override("separation", 8)
	_tabs.get_parent().add_sibling(bar)
	bar.add_child(_discovery)
	_count.reparent(bar)
	_count.owner = self
	_rare_count.theme_type_variation = &"SmallLabel"
	bar.add_child(_rare_count)
	var tools := HBoxContainer.new()
	tools.alignment = BoxContainer.ALIGNMENT_CENTER
	tools.add_theme_constant_override("separation", 8)
	tools.add_child(_sort_button)
	tools.add_child(_regions_button)
	_duos_button.custom_minimum_size = Vector2(0, 48)
	_duos_button.pressed.connect(open_duos)
	tools.add_child(_duos_button)
	var strip := _strip(bar.get_index() + 1)
	strip.add_child(_element_filter)
	# The two buttons sit under the grid: the cards come first.
	_scroll.add_sibling(tools)
	_region_page.hide()
	add_child(_region_page)
	_region_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_region_page.close_requested.connect(_region_page.hide)
	_region_page.claim_requested.connect(_claim_reward)
	_duos_page.hide()
	add_child(_duos_page)
	_duos_page.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_duos_page.close_requested.connect(_duos_page.hide)
	for filter: FilterChips in [_element_filter, _tabs]:
		filter.chosen.connect(func(_id: String) -> void: _apply_filters())
	_tabs.add_chip(TAB_OWNED, tr("ui.grimoire.tab.owned"))
	_tabs.add_chip(TAB_ALL, tr("ui.team.filter_all"))
	_tabs.set_filled()
	_empty.size_flags_vertical = SIZE_EXPAND_FILL
	_empty.hide()
	_empty.action_requested.connect(func() -> void:
		_element_filter.select("")
		_tabs.select(TAB_ALL)
		_apply_filters())
	_scroll.add_sibling(_empty)
	# At the right of the tabs: the header keeps its title centred.
	var strip_of_tabs: Control = _tabs.get_parent()
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	strip_of_tabs.add_sibling(line)
	strip_of_tabs.reparent(line)
	strip_of_tabs.size_flags_horizontal = SIZE_EXPAND_FILL
	_souls.size_flags_vertical = SIZE_SHRINK_CENTER
	_souls.earn_requested.connect(earn_requested.emit)
	line.add_child(_souls)
	_sheet.earn_requested.connect(earn_requested.emit)
	_sheet.cap_source = func() -> int: return cap_source.call()
	_sheet.colours_chosen.connect(_choose_colours)
	_sheet.form_chosen.connect(_choose_form)
	_sheet.upgrade_requested.connect(_fill_upgrades)
	_sheet.close_requested.connect(close_sheet)
	# Hiding the sheet closes the progression screen too.
	_sheet.hidden.connect(func() -> void: _upgrade.hide())
	_sheet.step_requested.connect(_step)
	_sheet.book_requested.connect(func(chapter: String) -> void: book_requested.emit(chapter))
	# The sheet under the progression screen shows the new level and stats at once.
	_upgrade.shop_requested.connect(earn_requested.emit.bind("unique_relics"))
	_upgrade.upgraded.connect(func() -> void: _show_sheet(_upgrade_id))
	_upgrade.rank_requested.connect(func(rank: int) -> void: rank_requested.emit(rank))
	_upgrade.titan_requested.connect(func(level_id: String) -> void: titan_requested.emit(level_id))


## The two sections of the grid, one grid each, under their headers.
func _build_sections() -> void:
	var list := VBoxContainer.new()
	list.size_flags_horizontal = SIZE_EXPAND_FILL
	list.add_theme_constant_override("separation", 8)
	_scroll.add_child(list)
	_ready_header = _section_header("ui.grimoire.section.ready", MonsterCard.GROWTH_GREEN)
	_others_header = _section_header("ui.grimoire.section.others", UiPalette.TEXT_DIM)
	_ready_grid.columns = COLUMNS
	_ready_grid.size_flags_horizontal = _grid.size_flags_horizontal
	for constant: StringName in [&"h_separation", &"v_separation"]:
		_ready_grid.add_theme_constant_override(constant, _grid.get_theme_constant(constant))
	list.add_child(_ready_header)
	list.add_child(_ready_grid)
	list.add_child(_others_header)
	_grid.reparent(list)
	_grid.owner = self


## A title, a line and the number of cards under it; hidden until a section has some.
func _section_header(key: String, color: Color) -> HBoxContainer:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	var line := HSeparator.new()
	line.size_flags_horizontal = SIZE_EXPAND_FILL
	var stroke := StyleBoxLine.new()
	stroke.color = Color(color, 0.5)
	line.add_theme_stylebox_override(&"separator", stroke)
	var title := Label.new()
	title.text = tr(key)
	var count := Label.new()
	for label: Label in [title, count]:
		label.theme_type_variation = &"SmallLabel"
		label.add_theme_color_override("font_color", color)
	header.add_child(title)
	header.add_child(line)
	header.add_child(count)
	header.set_meta(&"count", count)
	header.hide()
	return header


## A dark panel at `index` of the layout, for one line of choices.
func _strip(index: int) -> PanelContainer:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Strip"
	var layout: Node = _title.get_parent().get_parent()
	layout.add_child(panel)
	layout.move_child(panel, index)
	return panel


## Builds the grid from `loader`'s data tables. Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_catalog = MonsterCatalog.load_from(loader)
	_sheet.setup(loader)
	_sheet.clock = func() -> int: return clock.call()
	_friendship = Friendship.load_from(loader)
	_upgrade.setup(loader)
	_upgrade.reparent(_sheet.get_upgrade_box())
	_upgrade.owner = self
	_upgrade.embed(self, _sheet.get_pinned_box())
	_info = Grimoire.load_from(loader)
	_campaign = Campaign.load_from(loader)
	_rewards = GrimoireRewards.load_from(loader)
	_insight = TeamInsight.load_from(loader)
	_links = HiddenLinks.load_from(loader)
	for id in _catalog.ids():
		var cell := _make_cell(id)
		_grid.add_child(cell)
		_cells[id] = cell
		var element := _catalog.get_def(id).element
		if not element in _elements:
			_elements.append(element)
	_element_filter.add_chip("", tr("ui.team.filter_all"))
	var order := Array(_elements)
	order.sort_custom(func(a: String, b: String) -> bool:
		return MonsterDef.ELEMENTS.find(a) < MonsterDef.ELEMENTS.find(b))
	for element: String in order:
		_element_filter.add_icon_chip(element, ElementBadge.icon(element),
				tr("element.%s.name" % element), UiPalette.element(element))
	_element_filter.set_filled()


## Updates the grid for `state` and closes the sheet.
func show_state(state: PlayerState) -> void:
	_state = state
	_refresh_grid()
	_region_page.hide()
	_duos_page.hide()
	close_sheet()


## Every card and counter from the player state, then the current sort and filters (#903).
func _refresh_grid() -> void:
	var state := _state
	var owned := 0
	for id: String in _cells:
		var has := state.owns(id)
		owned += int(has)
		var definition := _catalog.get_def(id)
		var card: MonsterCard = _cells[id]
		# A monster never met stays neutral.
		card.show_monster(id, definition.element, definition.rarity,
				state.get_monster(id) if has else {},
				Grimoire.status(state, id) != Grimoire.UNKNOWN)
		_show_cell_texts(id, Grimoire.status(state, id))
	_refresh_sections()
	_refresh_badges()
	var discovered := _cells.keys().filter(func(id: String) -> bool:
		return Grimoire.status(state, id) != Grimoire.UNKNOWN).size()
	_count.text = tr("ui.grimoire.discovered") % [discovered, _cells.size()]
	_discovery.max_value = _cells.size()
	_discovery.value = discovered
	_rare_count.text = tr("ui.grimoire.rare_count") % [_cells.keys().filter(
			func(id: String) -> bool:
				return state.get_monster(id).get("rare_colours", false)).size(), _cells.size()]
	_tabs.set_chip_text(TAB_OWNED, tr("ui.grimoire.tab_count") % [tr("ui.grimoire.tab.owned"), owned])
	_tabs.set_chip_text(TAB_ALL, tr("ui.grimoire.tab_count") % [tr("ui.team.filter_all"), _cells.size()])
	var shares := PackedStringArray()
	for element in _elements:
		shares.append(tr("ui.grimoire.completion") % [
				tr("element.%s.name" % element), _info.element_completion(state, element)])
	_regions.text = " · ".join(shares)
	_regions_alert.visible = _rewards.has_ready(state, _open_regions(state))
	_show_souls()
	var seen := state.get_duos_seen()
	_duos_button.text = tr("ui.grimoire.duos") % [Array(_links.ids()).filter(
			func(id: String) -> bool: return id in seen).size(), _links.ids().size()]
	set_sort(_sort)
	_apply_filters()


## The regions out of the Mist: the only ones with a chest to claim.
func _open_regions(state: PlayerState) -> PackedStringArray:
	return PackedStringArray(Array(_rewards.regions()).filter(
			func(region: String) -> bool: return _campaign.is_region_open(region, state)))


func _show_souls() -> void:
	_souls.show_total("souls", _state.get_currency("souls"))


func get_souls_plate() -> OwnedPlate:
	return _souls


## Puts each card in its section, with the levels it could gain. Only on a fill of the grid, so that
## no card moves under the finger.
func _refresh_sections() -> void:
	_ready_levels = {}
	var cap: int = cap_source.call()
	for id: String in _cells:
		var levels := _insight.levels_ready(_state, id, cap)
		if levels > 0:
			_ready_levels[id] = levels
		var card: MonsterCard = _cells[id]
		card.set_growth(levels)
		var section := _ready_grid if levels > 0 else _grid
		if card.get_parent() != section:
			card.reparent(section, false)


## Marks the cards of the monsters that are new or have a star or a talent to take; a level to pay
## has its green arrow instead.
func _refresh_badges() -> void:
	for id: String in _cells:
		(_cells[id] as MonsterCard).set_alert(_state.owns(id) and (is_new.call(id)
				or _friendship.has_new_page(_state, id)
				or _insight.can_improve(_state, id)))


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
		var open := _campaign.is_region_open(place["region"], _state)
		source.text = tr("ui.grimoire.cell_source") % [
				tr(Campaign.region_key(place["region"], open, true)), place["number"]] if open \
				else tr(Campaign.HIDDEN_REGION_KEY)


## The element of the backdrop of a card, "" for a neutral one.
func get_cell_style(monster_id: String) -> String:
	return (_cells[monster_id] as MonsterCard).get_backdrop().element_id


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
	_mark_short()


func _step(step: int) -> void:
	var at := _sequence.find(_sheet.get_monster_id()) + step
	if at >= 0 and at < _sequence.size():
		_upgrade.hide()
		_show_sheet(_sequence[at])


## Shows only the monsters of `element` ("" for all) in `tab` (TAB_OWNED or TAB_ALL).
func filter_by(element: String, tab: String) -> void:
	_element_filter.select(element)
	_tabs.select(tab)
	_apply_filters()


func get_shown_ids() -> Array:
	return get_cell_ids().filter(func(id: String) -> bool: return _cells[id].visible)


func get_rare_count_text() -> String:
	return _rare_count.text


func _choose_colours(monster_id: String, rare: bool) -> void:
	if _state.set_rare_shown(monster_id, rare, clock.call()):
		_redraw_monster(monster_id)


func _choose_form(monster_id: String, shown: bool) -> void:
	if _state.set_awakened_shown(monster_id, shown, clock.call()):
		_redraw_monster(monster_id)


func _redraw_monster(monster_id: String) -> void:
	var definition := _catalog.get_def(monster_id)
	(_cells[monster_id] as MonsterCard).show_monster(monster_id, definition.element,
			definition.rarity, _state.get_monster(monster_id))
	_show_sheet(monster_id)


func get_regions_button() -> Button:
	return _regions_button


## True while a page over the grid is open: the regions or the duos.
func is_completion_shown() -> bool:
	return _region_page.visible or _duos_page.visible


func open_duos() -> void:
	_duos_page.show_duos(_links, _catalog, _state)
	_duos_page.move_to_front()
	_duos_page.show()


func get_duos_button() -> Button:
	return _duos_button


func get_duos_page() -> DuosPage:
	return _duos_page


func open_regions() -> void:
	_region_page.show_regions(_rewards, _state, _regions, _open_regions(_state))
	_regions.show()
	_region_page.move_to_front()
	_region_page.show()


func get_region_page() -> RegionRewards:
	return _region_page


func _claim_reward(region: String, percent: int) -> void:
	if not _rewards.claim(_state, region, percent, clock.call()):
		return
	_region_page.show_regions(_rewards, _state, _regions, _open_regions(_state))
	_region_page.celebrate(region, percent)
	_show_souls()
	_regions_alert.visible = _rewards.has_ready(_state, _open_regions(_state))
	reward_claimed.emit()



func get_regions_text() -> String:
	return _regions.text


## Fills the upgrades of the sheet's stats tab with the progression screen of an owned monster.
func open_upgrade(monster_id: String) -> void:
	if _sheet.get_tab() != "stats":
		_sheet.show_tab("stats")
		return
	_fill_upgrades(monster_id)


## The same without changing tab: the pinned buttons follow the sheet's monster on every tab.
func _fill_upgrades(monster_id: String) -> void:
	# Refreshed after an upgrade: an open relic or talent panel stays.
	if _upgrade.visible and _upgrade_id == monster_id:
		return
	_upgrade_id = monster_id
	_upgrade.clock = clock
	_upgrade.cap_source = cap_source
	_upgrade.show_monster(_catalog.get_def(monster_id), _state)
	_mark_short()


func _mark_short() -> void:
	if _upgrade_id == _sheet.get_monster_id() and _state.owns(_upgrade_id) and _upgrade.visible:
		_sheet.mark_short(_upgrade.get_short_currencies())


## Closes what is on top: a relic or talent panel or the recap, otherwise the sheet.
func go_back() -> void:
	if _sort_menu.visible:
		_sort_menu.hide()
		return
	if _region_page.visible or _duos_page.visible:
		_region_page.hide()
		_duos_page.hide()
		return
	if _sheet.close_friendship() or _sheet.close_recap():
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
		_refresh_grid()
		sheet_closed.emit()


## True when the card of `monster_id` shows the "upgrade available" mark of the team screen.
func has_upgrade_badge(monster_id: String) -> bool:
	return (_cells[monster_id] as MonsterCard).has_alert()


func is_sheet_open() -> bool:
	return _sheet.visible


func get_upgrade_screen() -> MonsterScreen:
	return _upgrade


func get_sheet() -> MonsterSheet:
	return _sheet


func get_cell(monster_id: String) -> Button:
	return _cells.get(monster_id)


## Monster ids in grid order, the section of the ready ones first.
func get_cell_ids() -> Array:
	return (_ready_grid.get_children() + _grid.get_children()).map(func(cell: MonsterCard) -> String: return cell.monster_id)


func get_count_text() -> String:
	return _count.text


func _apply_filters() -> void:
	var element := _element_filter.get_selected()
	var all := _tabs.get_selected() == TAB_ALL
	for id: String in _cells:
		_cells[id].visible = element in ["", _catalog.get_def(id).element] \
				and (all or _state.owns(id))
	var shown := get_shown_ids()
	var ready := shown.filter(func(id: String) -> bool: return _ready_levels.has(id)).size()
	var others := shown.size() - ready
	# Under headers, a short row keeps to the columns of the others instead of centring.
	var width := 0.0 if ready == 0 else float(COLUMNS * CELL_SIZE.x
			+ (COLUMNS - 1) * _grid.get_theme_constant(&"h_separation"))
	for grid: GridContainer in [_ready_grid, _grid]:
		grid.custom_minimum_size.x = width
	_ready_grid.visible = ready > 0
	_ready_header.visible = ready > 0
	_others_header.visible = ready > 0 and others > 0
	(_ready_header.get_meta(&"count") as Label).text = str(ready)
	(_others_header.get_meta(&"count") as Label).text = str(others)
	_empty.visible = shown.is_empty()
	_scroll.visible = not shown.is_empty()


func get_element_chips() -> FilterChips:
	return _element_filter


func get_tab_chips() -> FilterChips:
	return _tabs


func get_empty_state() -> EmptyState:
	return _empty


## Reorders the grid: "rarity" (rarest first, then element), "level" (highest first) or "name"; the
## monsters never met always come last.
func _build_sort_menu() -> void:
	_sort_menu.hide()
	_sort_menu.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_sort_menu.hide())
	add_child(_sort_menu)
	_sort_menu.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sort_panel.theme_type_variation = &"Card"
	_sort_menu.add_child(_sort_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	_sort_panel.add_child(rows)
	for order in SORTS:
		var row := Button.new()
		row.custom_minimum_size = Vector2(180, 48)
		row.pressed.connect(func() -> void:
			set_sort(order)
			_sort_menu.hide())
		rows.add_child(row)
		_sort_rows[order] = row


func open_sort_menu() -> void:
	for order: String in _sort_rows:
		var row: Button = _sort_rows[order]
		var current := order == _sort
		row.text = ("• %s" if current else "%s") % tr("ui.grimoire.sort.%s" % order)
		row.theme_type_variation = &"SelectedButton" if current else &""
	_sort_menu.move_to_front()
	_sort_menu.show()
	_sort_panel.reset_size()
	var button := _sort_button.get_global_rect()
	var size_needed := _sort_panel.get_combined_minimum_size()
	_sort_panel.position = Vector2(button.get_center().x - size_needed.x / 2.0,
			button.position.y - size_needed.y - 4.0) - _sort_menu.global_position


func is_sort_menu_open() -> bool:
	return _sort_menu.visible


func get_sort_row(order: String) -> Button:
	return _sort_rows[order]


func set_sort(order: String) -> void:
	_sort = order
	_sort_button.text = tr("ui.grimoire.sort") % tr("ui.grimoire.sort.%s" % order)
	var keys := {}
	for id: String in _cells:
		keys[id] = _sort_key(id)
		var card: MonsterCard = _cells[id]
		if _state.owns(id):
			# The figure of the order takes the place of the level.
			card.set_level_line(tr("ui.grimoire.card_power") % -keys[id][1] if order == "power"
					else tr("ui.team.level") % _state.get_monster(id)["level"])
	var ids := _cells.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return keys[a] < keys[b])
	# Each card goes to the end of its own section: the order holds in both.
	for id: String in ids:
		_cells[id].get_parent().move_child(_cells[id], -1)


func get_sort() -> String:
	return _sort


func get_sort_button() -> Button:
	return _sort_button


func _sort_key(id: String) -> Array:
	var definition := _catalog.get_def(id)
	var rarity := -MonsterDef.RARITIES.find(definition.rarity)
	var element := MonsterDef.ELEMENTS.find(definition.element)
	var unknown := int(Grimoire.status(_state, id) == Grimoire.UNKNOWN)
	match _sort:
		"power":
			var owned := _state.owns(id)
			return [int(not owned), -_insight.power(_state, id) if owned else 0, rarity, element, id]
		"level":
			var level: int = _state.get_monster(id)["level"] if _state.owns(id) else 0
			return [unknown, -level, rarity, element, id]
		"name":
			return [unknown, "" if unknown else tr("monster.%s.name" % id), id]
	return [unknown, rarity, element, id]


## True when the card of `monster_id` shows the golden outline of a max awakening.
func has_max_outline(monster_id: String) -> bool:
	return (_cells[monster_id] as MonsterCard).has_max_outline()


## The width a name wraps at: NAME_ROOM, or its longest word if wider.
func _name_width(text: String) -> float:
	var font := get_theme_font(&"font", &"SmallLabel")
	var font_size := get_theme_font_size(&"font_size", &"SmallLabel")
	var widest := 0.0
	for word in text.split(" "):
		widest = maxf(widest, font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	return minf(maxf(NAME_ROOM, ceilf(widest)), CELL_SIZE.x - 2.0 * CELL_MARGIN)


func _make_cell(id: String) -> Button:
	var cell := MonsterCard.new()
	cell.custom_minimum_size = CELL_SIZE
	cell.monster_id = id
	cell.get_portrait().custom_minimum_size = PORTRAIT
	# The element is the colour of the whole card.
	cell.get_backdrop().top_only = false
	cell.get_backdrop().motif_alpha = FAINT_MOTIF
	var label := cell.add_line(tr("monster.%s.name" % id))
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Lines wrap a few px inside the frame; only a word longer than that gets the full width.
	label.size_flags_horizontal = SIZE_SHRINK_CENTER
	label.custom_minimum_size.x = _name_width(label.text)
	label.max_lines_visible = NAME_LINES
	label.add_theme_constant_override("line_spacing", 0)
	label.add_theme_color_override("font_color", UiPalette.TEXT)
	# The name comes first, then the level.
	label.get_parent().move_child(label, cell.get_portrait().get_index() + 1)
	cell.set_meta(&"portrait", cell.get_portrait())
	cell.set_meta(&"label", label)
	var source := cell.add_line("", UiPalette.GOLD)
	source.clip_text = true
	source.hide()
	cell.set_meta(&"source", source)
	cell.pressed.connect(open_sheet.bind(id))
	return cell

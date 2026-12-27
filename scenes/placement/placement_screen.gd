class_name PlacementScreen
extends Control
## Placement screen (E2-2, E10-64): the player puts 5 monsters on the 2×3 grid one-handed (GDD §8 Mobile).
## The ground of the fight to come fills the screen (#874): the enemies stand on red rings at the top,
## the six cells are rings below them. Drag & drop moves or swaps (the cells glow while a monster is
## dragged); a tap on a monster opens its orders sheet; a tap on an empty cell ("+") picks one of the
## owned monsters in a small sheet; a tap on an enemy shows its skills. There is no bench. Auto
## arranges by role and fills the empty cells, never touching orders. A hidden link between two
## monsters side by side shows as a thread with a card; apart, as a dotted hint. Display only: the state lives in PlacementBoard, the rules in the core.

## Emitted on Confirm with the C1 `teams.player` units (5 units, one empty cell).
signal team_confirmed(team: Array[Dictionary])
## The player tapped "Retour".
signal back_requested
## Saved teams (#748): store `units` under `team_name` in saved slot `slot`; no unit frees it.
signal saved_team_changed(slot: int, team_name: String, units: Array)
## "Monter l'équipe" (#898) for the monsters on the grid, in team order.
signal team_level_requested(ids: Array)

## Touch targets (GDD §8: ≥ 48 × 48 dp, ≥ 8 dp apart).
const CELL_WIDTH := 104.0
const GAP := 8
const COMPACT_GAP := 4
## Below this height the screen goes compact (E10-23): narrow margins and gaps.
const FULL_HEIGHT := 660.0
## A row of the ground at 640 high; a taller screen spreads the four rows over its free height.
const ROW_HEIGHT := 80.0
const MAX_ROW_HEIGHT := 128.0
const BASE_HEIGHT := 640.0
## Alagard at 4/3 of its grid, for the titles of the card and the sheets.
const TITLE_SIZE := 21
const MARGIN := 16
const COMPACT_MARGIN := 8
const GLOW := Color(1.35, 1.25, 0.9)
## The "+" sheet: its rows and the list height.
const PICKER_ROW_HEIGHT := 64
const PICKER_LIST_HEIGHT := 330
const TIRED_TINT := Color(1, 1, 1, 0.4)

var board := PlacementBoard.new()
## True when the screen only saves the main team (E16-11): no fight follows.
var save_mode := false

var _backdrop := FightBackdrop.new()
## Power and active synergies of the team on the grid, as chips at the top.
var _chips := HFlowContainer.new()
## Which saved team is shown, for the modes that keep their own (#651).
var _team_title := Label.new()
var _insight: TeamInsight

var _block_reasons := {}
var _elements := {}
var _cells := {}  # Vector2i(row, col) -> PlacementSlot
var _selected := -1  # roster index of the monster whose panel is open, or -1
var _orders := OrderPanel.new()
var _powers := {}
## monster_id -> {hp, atk, def, spd}, for the panel.
var _stats := {}
var _stats_row := HBoxContainer.new()
var _stats_text := PackedStringArray()
var _row_height := ROW_HEIGHT
var _back_margin := StyleBoxEmpty.new()
var _replace_button := Button.new()
var _catalog: MonsterCatalog
var _panel_name := Label.new()
var _remove_button := Button.new()
var _close_button := Button.new()
var _picker := ColorRect.new()
var _picker_list := VBoxContainer.new()
var _picker_cell := Vector2i(-1, -1)
## The element chips of the "+" sheet; "" is every element.
var _picker_filter: FilterChips
var _picker_column: VBoxContainer
## "Mes équipes": the standard and name of the team on the grid, opening the saved ones.
var _teams_button := Button.new()
var _team_standard := Control.new()
var _team_name := Label.new()
var _foe_power := Label.new()
var _foe_area := Control.new()
## Where the tutorial bubble goes: over the enemies, clear of the top bar and the orders sheet.
var _guide_slot := Control.new()
var _foes: Array = []  # {monster_id, row, col, level}
var _foe_slots: Array[PlacementSlot] = []
var _foe_sheet := EnemySheet.new()
var _link_layer := LinkLayer.new()
var _link_card := LinkCard.new()
## The link the card shows, "" for none.
var _link := ""
var _known_links: Array = []
var _power_card := PanelContainer.new()
var _power_value := Label.new()
var _power_shown := ""
var _teams := SavedTeamsSheet.new()
## The saved teams as the player state holds them.
var _saved_teams: Array = []
## False where the team is imposed: no "Mes équipes".
var _teams_offered := true

@onready var _front_row: HBoxContainer = %FrontRow
@onready var _back_row: HBoxContainer = %BackRow
@onready var _auto_button: Button = %AutoButton
@onready var _confirm_button: Button = %ConfirmButton
var _level_button := Button.new()
var _level_badge: Badge
## Whether a level can be paid for one of `ids`, for the dot of the button; given by the owner.
var can_level: Callable = func(_ids: Array) -> bool: return false


func _ready() -> void:
	%FrontLabel.text = tr("ui.placement.front")
	%BackLabel.text = tr("ui.placement.back")
	_auto_button.text = tr("ui.placement.auto")
	_confirm_button.text = tr("ui.placement.confirm")
	%BackButton.pressed.connect(func() -> void: back_requested.emit())
	_catalog = MonsterCatalog.load_from(DataLoader.new())
	_insight = TeamInsight.load_from(DataLoader.new())
	_backdrop.set_reduce_motion(true)
	_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_backdrop)
	move_child(_backdrop, $Background.get_index() + 1)
	_chips.alignment = FlowContainer.ALIGNMENT_CENTER
	_chips.add_theme_constant_override(&"h_separation", 6)
	_chips.add_theme_constant_override(&"v_separation", 4)
	$Margin/Layout.add_child(_chips)
	$Margin/Layout.move_child(_chips, 0)
	_team_title.theme_type_variation = &"SmallLabel"
	_team_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_team_title.add_theme_color_override(&"font_color", UiPalette.GOLD)
	_team_title.hide()
	$Margin/Layout.add_child(_team_title)
	_build_team_bar()
	$Margin/Layout.move_child(_team_title, 0)
	for row_box: HBoxContainer in [_front_row, _back_row]:
		row_box.add_theme_constant_override("separation", GAP)
	for row in CombatLogValidator.ROWS:
		for col in CombatLogValidator.COLS:
			var cell := _make_slot(row, col, Vector2(CELL_WIDTH, ROW_HEIGHT))
			(_front_row if row == 0 else _back_row).add_child(cell)
			_cells[Vector2i(row, col)] = cell
	_build_stage()
	_build_panel()
	_build_picker()
	add_child(_foe_sheet)
	add_child(_teams)
	_teams.slot_changed.connect(func(slot: int, team_name: String, units: Array) -> void:
		saved_team_changed.emit(slot, team_name, units))
	_teams.load_requested.connect(load_saved_team)
	_orders.order_chosen.connect(set_order)
	_auto_button.pressed.connect(auto)
	_confirm_button.pressed.connect(confirm)
	_level_button.text = tr("ui.team_level.button")
	_level_button.custom_minimum_size = Vector2(112, _auto_button.custom_minimum_size.y)
	_auto_button.custom_minimum_size.x = 72
	# Two short lines: the three buttons share the width.
	_level_button.add_theme_font_size_override(&"font_size", UiThemeBuilder.FONT_SIZE_SMALL)
	_level_button.add_theme_constant_override(&"line_spacing", -4)
	_level_button.pressed.connect(func() -> void: team_level_requested.emit(placed_ids()))
	_auto_button.add_sibling(_level_button)
	_level_badge = Badge.attach_alert(_level_button)
	resized.connect(_fit)
	_fit()
	_refresh()


## Starts a placement with `roster` (C1 units without a cell, e.g. {"monster_id", "level"}).
## `elements` maps monster_id -> element id, for the badges. The `exhausted` monsters (E6-11) cannot
## be placed. `others` are the owned monsters outside the roster (the "+" sheet offers them), and
## `powers` maps monster_id -> power, for Auto.
func setup(roster: Array[Dictionary], elements: Dictionary = {},
		exhausted: PackedStringArray = [], others: Array[Dictionary] = [], powers: Dictionary = {},
		stats: Dictionary = {}) -> void:
	var everyone: Array[Dictionary] = roster.duplicate()
	everyone.append_array(others)
	board = PlacementBoard.new(everyone, exhausted)
	_block_reasons = {}
	_elements = elements
	_powers = powers
	_stats = stats
	_selected = -1
	_picker.hide()
	_teams.hide()
	_foe_sheet.hide()
	_link = ""
	_known_links = []
	set_enemies([])
	_build_filter()
	var tired := range(everyone.size()).any(board.is_blocked)
	%Notice.visible = tired
	%Notice.text = tr("ui.placement.exhausted") if tired else ""
	_fit()
	_refresh()


## Blocked monsters for another reason than tiredness: `notice` above the grid ("" hides it) and
## `reasons` (monster id -> text of its row in the "+" sheet). Call after `setup`.
func set_block_reasons(notice: String, reasons: Dictionary) -> void:
	_block_reasons = reasons
	set_notice(notice)


## The enemy team in its places, C3 units with their `level`; [] shows none.
func set_enemies(units: Array) -> void:
	_foes = units
	for slot in _foe_slots:
		_foe_area.remove_child(slot)
		slot.queue_free()
	_foe_slots.clear()
	for unit: Dictionary in units:
		var slot := PlacementSlot.new(int(unit["row"]), int(unit["col"]),
				Vector2(CELL_WIDTH, _row_height))
		slot.foe = true
		var id: String = unit["monster_id"]
		_foe_area.add_child(slot)
		slot.show_monster(0, _elements.get(id, ""), id, int(unit.get("level", 1)))
		slot.pressed.connect(show_enemy.bind(unit))
		_foe_slots.append(slot)
	# The front row stands lower: its sprites draw over the back one.
	for slot in _foe_slots:
		if slot.row == 0:
			_foe_area.move_child(slot, -1)
	var power := _insight.team_power().of_units(units.map(
			func(unit: Dictionary) -> Dictionary: return unit.merged({"stars": 1, "relics": []}))) if _insight and not units.is_empty() else 0
	_foe_power.text = tr("ui.placement.power_enemy") % NumberFormat.compact(power)
	_foe_power.visible = power > 0
	_place_foes()


## The skills of one enemy.
func show_enemy(unit: Dictionary) -> void:
	deselect()
	_foe_sheet.show_enemy(unit["monster_id"], int(unit.get("level", 1)))


func get_guide_slot() -> Control:
	return _guide_slot


func get_enemy_slots() -> Array[PlacementSlot]:
	return _foe_slots


func get_enemy_sheet() -> EnemySheet:
	return _foe_sheet


func get_link_card() -> LinkCard:
	return _link_card


func get_link_layer() -> LinkLayer:
	return _link_layer


## The columns of the grid, the enemy back row above its front row; one row takes one line.
func _place_foes() -> void:
	var rows := {}
	for slot in _foe_slots:
		rows[slot.row] = true
	_foe_area.custom_minimum_size.y = _row_height * rows.size()
	for slot in _foe_slots:
		slot.custom_minimum_size.y = _row_height
		slot.size = Vector2(CELL_WIDTH, _row_height)
		slot.position = Vector2(
				_foe_area.size.x / 2.0 + (slot.col - 1) * (CELL_WIDTH + GAP) - CELL_WIDTH / 2.0,
				(1 - slot.row) * _row_height if rows.size() > 1 else 0.0)


## The saved slots (`PlayerState.get_saved_teams`); `shown` false where the team is imposed.
## The open sheet follows.
func set_saved_teams(slots: Array, shown := true) -> void:
	_saved_teams = slots
	_teams_offered = shown
	_teams_button.visible = shown
	_refresh_team_bar()
	if _teams.visible:
		open_saved_teams()


func open_saved_teams() -> void:
	deselect()
	_teams.show_slots(_saved_teams, board.to_saved_units(), _elements, _powers)


func get_saved_teams_button() -> Button:
	return _teams_button


func get_saved_teams_sheet() -> SavedTeamsSheet:
	return _teams


## The team name shown on the "Mes équipes" card.
func get_team_card_text() -> String:
	return _team_name.text


## True when "back" only had to close something of the saved teams.
func close_saved_teams() -> bool:
	if not _teams.visible:
		return false
	_teams.close()
	return true


## Puts a saved team on the grid; the monsters that may not fight here stay out, and are named.
func load_saved_team(units: Array) -> void:
	_selected = -1
	var left_out := board.load_team(units)
	var names := PackedStringArray(Array(left_out).map(
			func(id: String) -> String: return tr("monster.%s.name" % id)))
	set_notice("" if names.is_empty() else tr("ui.teams.left_out") % ", ".join(names))
	_refresh()
	# The team hops into its cells (nothing moves with "reduce motion").
	for slot: PlacementSlot in _cells.values():
		if slot.index >= 0:
			slot.get_portrait().jump()


## The line telling why a monster or the team is refused, "" for none.
func set_notice(text: String) -> void:
	%Notice.text = text
	%Notice.visible = text != ""


func get_notice() -> String:
	return %Notice.text if %Notice.visible else ""


## The line above the chips, "" for none.
func set_team_title(text: String) -> void:
	_team_title.text = text
	_team_title.visible = text != ""


func get_team_title() -> String:
	return _team_title.text


## The ground behind the stage: the place of the fight (a `FightBackdrop` place; the Echo takes its
## element).
func set_place(place: String, element := "") -> void:
	_backdrop.set_place(place, element)


func get_backdrop() -> FightBackdrop:
	return _backdrop


## The power of the grid, "" when nothing shows.
func get_power_text() -> String:
	return _power_shown if _power_card.visible else ""


## The chips at the top: the texts, in order.
func get_chip_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for chip in _chips.get_children():
		texts.append((chip.get_child(0) as Label).text)
	return texts


func get_cell(row: int, col: int) -> PlacementSlot:
	return _cells.get(Vector2i(row, col))


func get_notice_text() -> String:
	return %Notice.text


func get_auto_button() -> Button:
	return _auto_button


## True while the "+" sheet is open.
func is_picking() -> bool:
	return _picker.visible


## The roster indexes the "+" sheet offers: owned, not placed, not tired.
func get_picker_choices() -> Array[int]:
	return _free_indexes()


func get_remove_button() -> Button:
	return _remove_button


func get_back_button() -> Button:
	return %BackButton


func get_confirm_button() -> Button:
	return _confirm_button


## Roster index picked by a first tap, or -1.
func get_selected() -> int:
	return _selected


func get_order_panel() -> OrderPanel:
	return _orders


## Everything a first placement uses: the grid, the panel of a monster tapped, the "+" sheet, Retour,
## Auto and Combattre (the guide leaves all of them reachable).
func get_play_area() -> Array[Control]:
	var area: Array[Control] = [_front_row, _back_row, _confirm_button, %BackButton, _auto_button,
			_teams_button]
	if _teams.visible:
		area.append(_teams)
	if _foe_sheet.visible:
		area.append(_foe_sheet)
	if _orders.visible:
		area.append(%OrdersArea)
	if _picker.visible:
		area.append(_picker)
	return area


## Closes the monster panel and the "+" sheet.
func deselect() -> void:
	_selected = -1
	_picker.hide()
	_foe_sheet.hide()
	_refresh()


## Gives the selected monster an order; it stays selected.
func set_order(key: String, value: String) -> void:
	if _selected == -1:
		return
	board.set_order(_selected, key, value)
	_refresh()


## A tap: a monster opens its panel (a second tap closes it); an empty cell moves the monster of the
## open panel there, or, with none open, opens the "+" sheet for that cell.
func tap(slot: PlacementSlot) -> void:
	_picker.hide()
	if slot.index >= 0:
		_selected = -1 if slot.index == _selected else slot.index
	elif _selected >= 0:
		board.place(_selected, slot.row, slot.col)
		_selected = -1
	elif not board.is_complete():
		open_picker(slot.row, slot.col)
		return
	_refresh()


## Drag & drop: monster `index` dropped on `slot`; a monster there swaps with it.
func drop(slot: PlacementSlot, index: int) -> void:
	_selected = -1
	board.place(index, slot.row, slot.col)
	_refresh()


## Opens the sheet of the monsters that can fill cell `row` / `col`.
func open_picker(row: int, col: int) -> void:
	_picker_cell = Vector2i(row, col)
	_fill_picker()
	_picker.show()


func get_picker_filter() -> FilterChips:
	return _picker_filter


func _fill_picker() -> void:
	for child in _picker_list.get_children():
		_picker_list.remove_child(child)
		child.queue_free()
	var shown := _picker_filter.get_selected()
	for index in _picker_order():
		if shown == "" or _element_of(index) == shown:
			_picker_list.add_child(_picker_row(index))
	if _picker_list.get_child_count() == 0:
		var none := Label.new()
		none.text = tr("ui.placement.pick_none")
		none.theme_type_variation = &"SmallLabel"
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_picker_list.add_child(none)


## The monsters of the "+" sheet: those off the grid, by element, then highest level first, then
## by name; the exhausted ones too, greyed.
func _picker_order() -> Array[int]:
	var result: Array[int] = []
	for i in board.roster.size():
		if not board.is_placed(i):
			result.append(i)
	result.sort_custom(func(a: int, b: int) -> bool:
		var element_a := MonsterDef.ELEMENTS.find(_element_of(a))
		var element_b := MonsterDef.ELEMENTS.find(_element_of(b))
		if element_a != element_b:
			return element_a < element_b
		var level_a: int = board.roster[a].get("level", 1)
		var level_b: int = board.roster[b].get("level", 1)
		if level_a != level_b:
			return level_a > level_b
		return _name_of(a).naturalnocasecmp_to(_name_of(b)) < 0)
	return result


func _element_of(index: int) -> String:
	return _elements.get(board.roster[index].get("monster_id", ""), "")


## "Tous" and the elements of the roster, in the fixed order.
func _build_filter() -> void:
	if _picker_filter:
		_picker_filter.free()
	_picker_filter = FilterChips.new()
	_picker_filter.add_icon_chip("", _all_icon(), tr("ui.team.filter_all"), UiPalette.GOLD)
	var owned := range(board.roster.size()).map(_element_of)
	for element: String in MonsterDef.ELEMENTS:
		if element in owned:
			_picker_filter.add_icon_chip(element, ElementBadge.icon(element),
					tr("element.%s.name" % element), UiPalette.element(element))
	_picker_filter.chosen.connect(func(_id: String) -> void: _fill_picker())
	_picker_column.add_child(_picker_filter)
	_picker_column.move_child(_picker_filter, 1)


## Four dots: every element.
static func _all_icon() -> Texture2D:
	var image := Image.create_empty(16, 16, false, Image.FORMAT_RGBA8)
	for at: Vector2i in [Vector2i(2, 2), Vector2i(9, 2), Vector2i(2, 9), Vector2i(9, 9)]:
		image.fill_rect(Rect2i(at, Vector2i(5, 5)), UiPalette.TEXT)
	return ImageTexture.create_from_image(image)


func _name_of(index: int) -> String:
	return tr("monster.%s.name" % board.roster[index].get("monster_id", ""))


## A full-width card: the sprite (as on the grid), the name and the level under it.
func _picker_row(index: int) -> Button:
	var entry := board.roster[index]
	var id: String = entry.get("monster_id", "")
	var tired := board.is_blocked(index)
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, PICKER_ROW_HEIGHT)
	button.disabled = tired
	button.mouse_filter = Control.MOUSE_FILTER_PASS  # a drag on a row scrolls the list
	button.set_meta(&"index", index)
	button.pressed.connect(pick.bind(index))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 6)
	line.add_theme_constant_override(&"separation", 12)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.modulate = TIRED_TINT if tired else Color.WHITE
	button.add_child(line)
	var portrait := MonsterPortrait.new()
	if not PlacementSlot._show_sprite(portrait, id, _elements.get(id, "")):
		portrait.show_monster(id, _elements.get(id, ""), true)
	line.add_child(portrait)
	var words := VBoxContainer.new()
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	words.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(words)
	var name_label := Label.new()
	name_label.name = "Name"
	name_label.text = _name_of(index)
	words.add_child(name_label)
	var level := Label.new()
	level.name = "Level"
	level.theme_type_variation = &"SmallLabel"
	level.text = tr("ui.placement.level") % entry.get("level", 1)
	if tired:
		level.text += " · " + _block_reasons.get(id, tr("ui.placement.tired"))
	words.add_child(level)
	return button


## The rows of the "+" sheet, in order (empty when it offers nothing).
func get_picker_rows() -> Array[Button]:
	var rows: Array[Button] = []
	for child in _picker_list.get_children():
		if child is Button:
			rows.append(child)
	return rows


## A monster of the "+" sheet goes to the cell it was opened for.
func pick(index: int) -> void:
	_picker.hide()
	if _picker_cell.x >= 0:
		board.place(index, _picker_cell.x, _picker_cell.y)
	_picker_cell = Vector2i(-1, -1)
	_refresh()


## "Remplacer" of the open panel: the same sheet, for the cell of that monster; the one picked takes
## its place and it leaves the grid.
func replace_selected() -> void:
	if _selected < 0:
		return
	var cell := board.cell_of(_selected)
	_selected = -1
	open_picker(cell.x, cell.y)
	_refresh()


func get_replace_button() -> Button:
	return _replace_button


## "Retirer" of the open panel: the monster leaves the grid.
func remove_selected() -> void:
	if _selected >= 0:
		board.remove(_selected)
		_selected = -1
	_refresh()


## Auto (E10-64): arranges the team by role and fills the empty cells with the strongest free
## monsters (`PlacementAuto`). Orders are not touched.
func auto() -> void:
	_selected = -1
	var placed: Array = []
	var free: Array = []
	for i in board.roster.size():
		if board.is_blocked(i):
			continue
		var id: String = board.roster[i].get("monster_id", "")
		if not _catalog.has(id):
			continue
		var definition := _catalog.get_def(id)
		var info := {"index": i, "monster_id": id, "power": _powers.get(id, board.roster[i].get("level", 1)),
				"role": definition.role, "lineage": definition.lineage}
		(placed if board.is_placed(i) else free).append(info)
	var arranged := PlacementAuto.arrange(placed, free, CombatLogValidator.PLAYER_TEAM_SIZE,
			CombatLogValidator.ROWS, CombatLogValidator.COLS)
	board.arrange(arranged)
	_refresh()


## The monsters on the grid, in team order.
func placed_ids() -> Array:
	return board.to_team().map(func(unit: Dictionary) -> String: return unit["monster_id"])


## Hidden while the team is imposed.
func set_level_shown(shown: bool) -> void:
	_level_button.visible = shown


func get_level_button() -> Button:
	return _level_button


## The new levels, powers and stats of monsters already there; the board stays as it is (#898).
func refresh_levels(levels: Dictionary, powers: Dictionary, stats: Dictionary) -> void:
	for unit in board.roster:
		var id: String = unit.get("monster_id", "")
		if levels.has(id):
			unit["level"] = levels[id]
	_powers = powers
	_stats = stats
	_refresh()


## "Enregistrer" instead of "Combattre": the main team is edited outside any fight.
func set_save_mode(on: bool) -> void:
	save_mode = on
	_confirm_button.text = tr("ui.placement.save" if on else "ui.placement.confirm")


func confirm() -> void:
	if board.is_complete():
		team_confirmed.emit(board.to_team())


## Everything stays on the screen, however short.
func _fit() -> void:
	if not is_node_ready():
		return
	var compact := size.y < FULL_HEIGHT
	_row_height = clampf(ROW_HEIGHT + (size.y - BASE_HEIGHT) / 4.0, ROW_HEIGHT, MAX_ROW_HEIGHT)
	for cell: PlacementSlot in _cells.values():
		cell.custom_minimum_size.y = _row_height
	_place_foes()
	for side: String in ["margin_top", "margin_bottom"]:
		$Margin.add_theme_constant_override(side, COMPACT_MARGIN if compact else MARGIN)
	$Margin/Layout.add_theme_constant_override(&"separation", COMPACT_GAP if compact else GAP)
	# The two rows of cells stay a full gap apart (GDD §8).
	_back_margin.content_margin_top = GAP - COMPACT_GAP if compact else 0.0


func _make_slot(row: int, col: int, min_size: Vector2) -> PlacementSlot:
	var slot := PlacementSlot.new(row, col, min_size)
	slot.tapped.connect(tap)
	slot.dropped.connect(drop)
	slot.ghost_shown.connect(func(shown: PlacementSlot) -> void:
		for other: PlacementSlot in _cells.values():
			if other != shown:
				other.hide_ghost())
	return slot


func _refresh() -> void:
	if not is_node_ready():
		return
	for cell: Vector2i in _cells:
		var index := board.monster_at(cell.x, cell.y)
		_show(_cells[cell], index)
	%OrdersArea.visible = _selected >= 0
	_orders.visible = _selected >= 0
	_panel_name.visible = _selected >= 0
	_stats_row.visible = _selected >= 0
	_remove_button.visible = _selected >= 0
	_replace_button.visible = _selected >= 0 and not _free_indexes().is_empty()
	if _selected >= 0:
		var entry := board.roster[_selected]
		_panel_name.text = "%s · %s" % [tr("monster.%s.name" % entry.get("monster_id", "")),
				tr("ui.placement.level") % entry.get("level", 1)]
		var id: String = entry.get("monster_id", "")
		_show_stats(_stats.get(id, {}))
		_orders.show_orders(board.order_of(_selected, "target"), board.order_of(_selected, "ultimate"))
	_confirm_button.disabled = not board.is_complete()
	var ids := placed_ids()
	_level_button.disabled = ids.is_empty()
	_level_badge.visible = not ids.is_empty() and can_level.call(ids)
	# The sprite of the front middle cell reaches over "Avant".
	%FrontLabel.self_modulate.a = 0.0 if board.monster_at(0, 1) >= 0 else 1.0
	_refresh_chips()
	_refresh_links()


## The thread of each link and hint, and the card: the link of the selected monster, else the one
## just woken, else the one shown; without any, the first hint.
func _refresh_links() -> void:
	var units: Array = []
	var cells: Array[PlacementSlot] = []
	var indexes: Array[int] = []
	for i in board.roster.size():
		if board.is_placed(i):
			var cell := board.cell_of(i)
			units.append({"monster_id": board.roster[i].get("monster_id", ""), "row": cell.x, "col": cell.y})
			cells.append(_cells[cell])
			indexes.append(i)
	var found := _insight.links(units)
	var threads: Array = []
	var ids: Array = []
	var shown := ""
	for link: Dictionary in found["active"]:
		ids.append(link["id"])
		threads.append({"from": cells[link["units"][0]], "to": cells[link["units"][1]], "hint": false,
				"id": link["id"]})
		if not link["id"] in _known_links or indexes[link["units"][0]] == _selected \
				or indexes[link["units"][1]] == _selected:
			shown = link["id"]
	for link: Dictionary in found["separated"]:
		threads.append({"from": cells[link["units"][0]], "to": cells[link["units"][1]], "hint": true})
	if shown == "":
		shown = _link if _link in ids else ("" if ids.is_empty() else ids[0])
	_link = shown
	_known_links = ids
	_link_layer.set_threads(threads)
	if _link != "":
		_link_card.show_link(_link, _insight.link_effect(_link))
	elif not found["separated"].is_empty():
		var pair: Array = found["separated"][0]["units"]
		_link_card.show_hint(tr("monster.%s.name" % units[pair[0]]["monster_id"]),
				tr("monster.%s.name" % units[pair[1]]["monster_id"]))
	else:
		_link_card.hide()


## A tap on a thread: the card names that duo.
func _show_tapped_link(id: String) -> void:
	_link = id
	_link_card.show_link(id, _insight.link_effect(id))


func _show(slot: PlacementSlot, index: int) -> void:
	var id := ""
	if index >= 0:
		id = board.roster[index].get("monster_id", "")
	slot.show_monster(index, _elements.get(id, ""), id, board.roster[index].get("level", 1) if index >= 0 else 0)
	slot.set_selected(index >= 0 and index == _selected)
	# "+" only while the team has room: with 5 on the grid the sixth cell is just a place to move to.
	if index < 0:
		slot.text = "" if board.is_complete() else "+"


## The stats of the monster of the sheet, each behind its icon.
func _show_stats(stats: Dictionary) -> void:
	for child in _stats_row.get_children():
		_stats_row.remove_child(child)
		child.queue_free()
	_stats_text.clear()
	for key: String in ["hp", "atk", "def", "spd"]:
		if not stats.has(key):
			continue
		var value := NumberFormat.compact(stats[key])
		_stats_text.append(tr("ui.grimoire.%s" % key) % value)
		var pair := HBoxContainer.new()
		pair.add_theme_constant_override(&"separation", 3)
		pair.tooltip_text = tr("ui.monster.stat_%s" % key)
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture("stat_%s" % key)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		pair.add_child(icon)
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.text = value
		pair.add_child(label)
		_stats_row.add_child(pair)


func get_stats_text() -> String:
	return "  ".join(_stats_text)


func get_panel_title() -> Label:
	return _panel_name


## The roster indexes not on the grid and able to fight.
func _free_indexes() -> Array[int]:
	var result: Array[int] = []
	for i in board.roster.size():
		if not board.is_placed(i) and not board.is_blocked(i):
			result.append(i)
	return result


## The sheet of the monster tapped: name, stats, orders, then "Remplacer", "Retirer" and close.
func _build_panel() -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 6)
	%OrdersArea.add_child(box)
	_panel_name.theme_type_variation = &"TitleLabel"
	_panel_name.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	_panel_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_panel_name)
	_stats_row.alignment = BoxContainer.ALIGNMENT_CENTER
	_stats_row.add_theme_constant_override(&"separation", 12)
	box.add_child(_stats_row)
	box.add_child(_orders)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override(&"separation", 8)
	box.add_child(actions)
	_replace_button.text = tr("ui.placement.replace")
	_replace_button.pressed.connect(replace_selected)
	_remove_button.text = tr("ui.placement.remove")
	_remove_button.pressed.connect(remove_selected)
	_close_button.text = tr("ui.letter.close")
	_close_button.pressed.connect(deselect)
	for button: Button in [_replace_button, _remove_button, _close_button]:
		button.custom_minimum_size = Vector2(96, 48)
		actions.add_child(button)


## The enemies, the "Avant" line and the player's rows from top to bottom, then the link card and
## the buttons; the threads are drawn over the cells.
func _build_stage() -> void:
	var layout: VBoxContainer = $Margin/Layout
	_foe_area.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foe_area.resized.connect(_place_foes)
	_guide_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_foe_area.add_child(_guide_slot)
	layout.add_child(_foe_area)
	layout.move_child(_foe_area, %FrontLabel.get_index())
	%BackLabel.hide()
	for band: PanelContainer in [_front_row.get_parent(), _back_row.get_parent()]:
		band.add_theme_stylebox_override(&"panel",
				_back_margin if band == _back_row.get_parent() else StyleBoxEmpty.new())
		band.self_modulate = Color.WHITE
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layout.add_child(spacer)
	layout.move_child(spacer, %Notice.get_index())
	_link_card.hide()
	layout.add_child(_link_card)
	layout.move_child(_link_card, %Notice.get_index())
	_link_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_link_layer)
	_link_layer.link_tapped.connect(_show_tapped_link)
	move_child(_link_layer, $Margin.get_index() + 1)
	for row_box: HBoxContainer in [_front_row, _back_row]:
		row_box.sort_children.connect(_link_layer.queue_redraw)
	move_child(%OrdersArea, -1)


## The top row: the "Mes équipes" card and the power of the grid; the bonus chips go under it.
func _build_team_bar() -> void:
	var bar := HBoxContainer.new()
	bar.alignment = BoxContainer.ALIGNMENT_CENTER
	bar.add_theme_constant_override(&"separation", GAP)
	$Margin/Layout.add_child(bar)
	$Margin/Layout.move_child(bar, 0)
	%BackButton.reparent(bar, false)
	%BackButton.text = "‹"
	%BackButton.add_theme_font_size_override(&"font_size", 28)
	%BackButton.tooltip_text = tr("ui.campaign.back")
	%BackButton.custom_minimum_size = Vector2(48, 52)
	_teams_button.custom_minimum_size = Vector2(0, 52)
	_teams_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_teams_button.pressed.connect(open_saved_teams)
	bar.add_child(_teams_button)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 10
	row.offset_right = -10
	row.add_theme_constant_override(&"separation", GAP)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_teams_button.add_child(row)
	_team_standard.custom_minimum_size = SavedTeamsSheet.PENNANT_SIZE
	_team_standard.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_team_standard.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(_team_standard)
	var names := VBoxContainer.new()
	names.alignment = BoxContainer.ALIGNMENT_CENTER
	names.add_theme_constant_override(&"separation", 0)
	names.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	names.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(names)
	var heading := Label.new()
	heading.text = tr("ui.teams.title")
	heading.theme_type_variation = &"SmallLabel"
	names.add_child(heading)
	_team_name.clip_text = true
	names.add_child(_team_name)
	var arrow := Label.new()
	arrow.text = "›"
	row.add_child(arrow)
	_power_card.theme_type_variation = &"Card"
	_power_card.custom_minimum_size = Vector2(104, 52)
	bar.add_child(_power_card)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 0)
	_power_card.add_child(column)
	_power_value.theme_type_variation = &"SmallLabel"
	column.add_child(_power_value)
	_foe_power.theme_type_variation = &"SmallLabel"
	_foe_power.add_theme_color_override(&"font_color", PlacementSlot.RING_FOE)
	column.add_child(_foe_power)


func _refresh_team_bar() -> void:
	var units := board.to_saved_units()
	var slot := SavedTeamsSheet.slot_in_place(_saved_teams, units)
	_team_name.text = tr("ui.teams.unsaved") if slot < 0 \
			else SavedTeamsSheet.name_in(_saved_teams, slot)
	for child in _team_standard.get_children():
		_team_standard.remove_child(child)
		child.queue_free()
	var standard := SavedTeamsSheet.pennant(maxi(slot, 0), 1)
	standard.modulate.a = 1.0 if slot >= 0 else 0.4
	_team_standard.add_child(standard)


## The "+" sheet: a dim layer over the screen with the choices in a card.
func _build_picker() -> void:
	_picker.color = Color(0, 0, 0, 0.6)
	_picker.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_picker.mouse_filter = Control.MOUSE_FILTER_STOP
	_picker.hide()
	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE, Control.PRESET_MODE_MINSIZE, MARGIN)
	card.theme_type_variation = &"Card"
	card.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 8)
	card.add_child(column)
	_picker_column = column
	var title := Label.new()
	title.text = tr("ui.placement.pick")
	title.theme_type_variation = &"SectionLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, PICKER_LIST_HEIGHT - FilterChips.CHIP_SIZE.y - 8)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	_picker_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_picker_list.add_theme_constant_override(&"separation", 6)
	scroll.add_child(_picker_list)
	var close := Button.new()
	close.text = tr("ui.letter.close")
	close.custom_minimum_size = Vector2(0, 48)
	close.pressed.connect(func() -> void: _picker.hide())
	column.add_child(close)
	_picker.add_child(card)
	add_child(_picker)


## The cells glow while a monster is dragged: any of them takes it.
func _notification(what: int) -> void:
	# The filter lasts while the screen stays open.
	if what == NOTIFICATION_VISIBILITY_CHANGED and not visible and _picker_filter:
		_picker_filter.select("")
	if what == NOTIFICATION_DRAG_BEGIN or what == NOTIFICATION_DRAG_END:
		for cell: PlacementSlot in _cells.values():
			cell.self_modulate = GLOW if what == NOTIFICATION_DRAG_BEGIN else Color.WHITE


## Power of the monsters on the grid, then the lineage bonuses they wake.
func _refresh_chips() -> void:
	for chip in _chips.get_children():
		_chips.remove_child(chip)
		chip.queue_free()
	var units: Array = []
	var power := 0
	for i in board.roster.size():
		if board.is_placed(i):
			var id: String = board.roster[i].get("monster_id", "")
			var cell := board.cell_of(i)
			units.append({"monster_id": id, "row": cell.x, "col": cell.y})
			power += int(_powers.get(id, 0))
	_power_shown = NumberFormat.compact(power)
	_power_card.visible = power > 0 or _foe_power.visible
	_power_value.text = tr("ui.placement.power_you") % _power_shown
	_refresh_team_bar()
	if units.is_empty():
		return
	var synergies := _insight.synergies(units)
	for entry: Dictionary in synergies["lineages"]:
		_add_chip("%s ×%d" % [tr("lineage.%s.name" % entry["lineage"]), entry["count"]])


func _add_chip(text: String) -> void:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"Card"
	chip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	chip.add_child(label)
	_chips.add_child(chip)

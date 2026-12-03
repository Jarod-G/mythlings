class_name TeamScreen
extends Control
## The Team tab (E7-5, E10-4, E10-33): the team on its 2x3 grid, where a tap sends a monster back to
## the bench and a long press then a tap moves or swaps it, over
## every owned monster as a card, to put in the team or send to the bench, where it goes
## on expedition. A tap on a card opens its quick panel; cards and cells can be dragged (E10-4b).
## Under the grid, a button unfolds what the team brings together; a "!" marks an upgradable monster. Cards are sorted
## and filtered by element or role. Each change is saved through the
## core at once.

## The player asked for the Grimoire sheet of a monster.
signal details_requested(monster_id: String)

const COLUMNS := 4
## A card is held this long before a drag takes it: a quicker swipe scrolls the list.
const CARD_HOLD_MSEC := 250
const NO_CELL := Vector2i(-1, -1)
## A team is only replaced by the second press of Auto, within this time.
const AUTO_CONFIRM_SECONDS := 3.0
## Four columns and the scroll bar fit between the screen margins.
const CARD_SIZE := Vector2(78, 128)
const CELL_SIZE := Vector2(104, 64)
const PULSE_ALPHA := 0.55
const PULSE_SECONDS := 0.5
const SORTS: Array[String] = ["level", "power", "element", "role"]

## Current Unix time in seconds, given by the owner (the state records when it changed).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## The level cap of the week given by the server, 0 if unknown; set by the owner.
var cap_source: Callable = func() -> int: return 0

var _catalog: MonsterCatalog
var _state: PlayerState
var _power: TeamPower
var _rows := {}  # monster id -> card
var _powers := {}  # monster id -> int
var _cells := {}  # Vector2i(row, col) -> Button
var _selected := Vector2i(-1, -1)
var _sort := SORTS[0]
var _filter := ""  # "" for all, else an element or a role id
var _filters := PackedStringArray([""])
var _sort_button := OptionButton.new()
var _filter_button := OptionButton.new()
var _glossary := GlossaryRow.new()
var _insight: TeamInsight
var _skill_info: SkillInfo
var _panel := TeamPanel.new()
var _synergies := Label.new()
## Opens `_details`: what the team brings and its glossary buttons.
var _synergy_button := Button.new()
## Fills the team with the most powerful monsters (E10-49); asks twice to replace a team.
var _auto_button := Button.new()
var _auto_timer := Timer.new()
var _auto_confirming := false
var _details := VBoxContainer.new()
## When the card under the finger was pressed.
var _pressed_at := 0
## The cell a dragged monster would drop on, NO_CELL outside a drag.
var _drop_target := NO_CELL
var _pulse: Tween

@onready var _title: Label = %Title
@onready var _count: Label = %Count
@onready var _list: GridContainer = %List
@onready var _total: Label = %Power
@onready var _body: VBoxContainer = %Body
@onready var _hint: Label = %Hint


func _ready() -> void:
	_title.text = tr("ui.nav.team")
	ScreenTemplate.apply(_title.get_parent(), _title)
	_list.columns = COLUMNS
	_build_stage()
	set_process(false)
	_build_choices()
	_synergies.theme_type_variation = &"SmallLabel"
	_synergies.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_synergies.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_synergy_button.text = tr("ui.team.synergies")
	_synergy_button.toggle_mode = true
	_synergy_button.custom_minimum_size = Vector2(160, 48)
	_synergy_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_synergy_button.mouse_filter = Control.MOUSE_FILTER_PASS
	_synergy_button.toggled.connect(func(on: bool) -> void: _details.visible = on)
	_auto_button.text = tr("ui.team.auto")
	_auto_button.custom_minimum_size = Vector2(96, 48)
	_auto_button.mouse_filter = Control.MOUSE_FILTER_PASS
	_auto_button.pressed.connect(_on_auto_pressed)
	_auto_timer.one_shot = true
	_auto_timer.wait_time = AUTO_CONFIRM_SECONDS
	_auto_timer.timeout.connect(_end_auto_confirmation)
	add_child(_auto_timer)
	var actions := HBoxContainer.new()
	actions.alignment = BoxContainer.ALIGNMENT_CENTER
	actions.add_theme_constant_override("separation", 8)
	actions.add_child(_synergy_button)
	actions.add_child(_auto_button)
	_body.add_child(actions)
	_body.move_child(actions, 1)
	_details.hide()
	_details.add_child(_synergies)
	_details.add_child(_glossary)
	_body.add_child(_details)
	_body.move_child(_details, 2)
	_list.set_drag_forwarding(Callable(), _can_drop_on_bench, _drop_on_bench)
	add_child(_panel)
	_panel.toggle_requested.connect(_on_panel_toggle)
	_panel.details_requested.connect(func(id: String) -> void:
		_panel.hide()
		details_requested.emit(id))


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_catalog = MonsterCatalog.load_from(loader)
	var tables := {}
	for table: String in ["monsters", "skills", "balance", "awakening", "relic_stats"]:
		tables[table] = loader.load_table(table)
	_power = TeamPower.new(loader, tables)
	_insight = TeamInsight.load_from(loader)
	_skill_info = SkillInfo.load_from(loader)


## Shows the team of `state` and the monsters it owns.
func show_state(state: PlayerState) -> void:
	_panel.hide()
	_state = state
	_deselect()
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_rows.clear()
	_powers.clear()
	for id: String in Array(state.get_monster_ids()).filter(_catalog.has):
		_powers[id] = _power.of(state, [{"monster_id": id}])
		var card := _make_card(id)
		_list.add_child(card)
		_rows[id] = card
	_arrange()
	_refresh()


## Orders the cards by one of SORTS: highest level or power first, or grouped by element or role.
func sort_by(sort: String) -> void:
	_sort = sort
	_sort_button.select(SORTS.find(sort))
	_arrange()


## Shows only the cards of an element or a role; "" shows all.
func filter_by(filter: String) -> void:
	_filter = filter
	_filter_button.select(_filters.find(filter))
	_arrange()


## A tap on a cell of the grid (E10-33): with nothing picked up, it sends the monster there back
## to the bench; with a monster picked up by `hold_cell`, it puts it on the cell tapped, swapping
## with the monster there. A tap on the picked cell itself cancels.
func tap_cell(cell: Vector2i) -> void:
	if _selected.x >= 0:
		if cell != _selected:
			_save(TeamPicks.moved(_state.get_team(), _selected, cell))
		_deselect()
	else:
		var id := get_cell_monster(cell)
		if id != "":
			toggle(id)
			return
	_refresh()


## A long press on a cell of the grid: picks its monster up to move it; the slots pulse.
func hold_cell(cell: Vector2i) -> void:
	if get_cell_monster(cell) == "":
		return
	_selected = cell
	_refresh()
	_start_pulse()


## Puts a picked-up monster down without moving it.
func cancel_move() -> void:
	if _selected.x >= 0:
		_deselect()
		_refresh()


## True while the slots pulse, waiting for where the picked-up monster goes.
func is_pulsing() -> bool:
	return _pulse != null and _pulse.is_valid()


## Fills the team with the most powerful monsters, a guardian and a support kept when owned
## (`TeamBuilder`). Orders of the old team are lost.
func auto_fill() -> void:
	var catalog := _catalog
	var owned: Array = []
	for id: String in _rows:
		owned.append({"monster_id": id, "power": _powers[id], "role": catalog.get_def(id).role})
	_end_auto_confirmation()
	_deselect()
	_save(TeamBuilder.auto_fill(owned))
	_refresh()


func get_auto_button() -> Button:
	return _auto_button


## True while Auto waits for its second press.
func is_auto_confirming() -> bool:
	return _auto_confirming


func _on_auto_pressed() -> void:
	if _auto_confirming or _state.get_team().is_empty():
		auto_fill()
		return
	_auto_confirming = true
	_auto_button.text = tr("ui.team.auto_confirm")
	_auto_timer.start()


func _end_auto_confirmation() -> void:
	_auto_confirming = false
	_auto_timer.stop()
	_auto_button.text = tr("ui.team.auto")


## The quick panel of an owned monster.
func open_panel(monster_id: String) -> void:
	var team := _state.get_team()
	_panel.show_monster(_insight.stats(_state, monster_id), _state.get_monster(monster_id)["level"],
			TeamPicks.has(team, monster_id), team.size() >= PlayerState.TEAM_SIZE_MAX,
			_skill_info)
	# The card shows whether it is in the team, not whether it was tapped.
	_refresh()


## What dragging a card, or the monster of a cell, carries: {monster, from (cell or NO_CELL)}.
func card_drag(monster_id: String) -> Dictionary:
	return {"monster": monster_id, "from": NO_CELL}


## {} for an empty cell.
func cell_drag(cell: Vector2i) -> Dictionary:
	var id := get_cell_monster(cell)
	return {} if id == "" else {"monster": id, "from": cell}


## Drops what is dragged on a cell of the grid.
func drop_on_cell(cell: Vector2i, data: Dictionary) -> void:
	var team := _state.get_team()
	var result := TeamPicks.placed(team, data["monster"], cell)
	_deselect()
	if result != team:
		_save(result)
	_refresh()
	if not TeamPicks.has(_state.get_team(), data["monster"]):
		_hint.text = tr("ui.team.full")


## Drops what is dragged on the cards: a monster of the grid goes to the bench.
func drop_on_bench(data: Dictionary) -> void:
	if data["from"] != NO_CELL:
		toggle(data["monster"])


func get_panel() -> TeamPanel:
	return _panel


func get_synergies_text() -> String:
	return _synergies.text


func has_upgrade_badge(monster_id: String) -> bool:
	return _rows[monster_id].get_meta(&"badge").visible


## Adds `monster_id` to the team, or sends it to the bench.
func toggle(monster_id: String) -> void:
	var team := _state.get_team()
	var full := team.size() >= PlayerState.TEAM_SIZE_MAX and not TeamPicks.has(team, monster_id)
	if not full:
		_deselect()
		_save(TeamPicks.toggled(_state.get_team(), monster_id))
	_refresh()
	if full:
		_hint.text = tr("ui.team.full")


func get_row(monster_id: String) -> Button:
	return _rows.get(monster_id)


## Monster ids of the cards shown, in order.
func get_row_ids() -> Array:
	return _list.get_children().filter(func(card: Control) -> bool: return card.visible).map(
			func(card: Control) -> String: return card.get_meta(&"id"))


func get_cell(cell: Vector2i) -> Button:
	return _cells.get(cell)


## The monster standing on `cell`, "" on an empty one.
func get_cell_monster(cell: Vector2i) -> String:
	return TeamPicks.unit_at(_state.get_team(), cell).get("monster_id", "")


func get_selected_cell() -> Vector2i:
	return _selected


func get_power_text() -> String:
	return _total.text


func get_power_of(monster_id: String) -> int:
	return _powers.get(monster_id, 0)


func get_sort_button() -> OptionButton:
	return _sort_button


func get_filter_button() -> OptionButton:
	return _filter_button


func get_status_text(monster_id: String) -> String:
	return _rows[monster_id].get_meta(&"status").text


func get_synergy_button() -> Button:
	return _synergy_button


## True once the synergies and glossary are unfolded.
func are_details_shown() -> bool:
	return _details.visible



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
	_synergies.text = _synergy_text(team)
	_synergy_button.visible = not team.is_empty()
	if team.is_empty():
		_synergy_button.button_pressed = false
	_total.text = tr("ui.team.power") % NumberFormat.compact(_power.of(_state, team))
	# A line only when there is something to do.
	_hint.text = tr("ui.team.empty") if _rows.is_empty() \
			else "" if _selected.x < 0 else tr("ui.team.move_hint")
	for cell: Vector2i in _cells:
		_show_cell(cell, TeamPicks.unit_at(team, cell).get("monster_id", ""))


func _deselect() -> void:
	_selected = NO_CELL
	if _pulse != null:
		_pulse.kill()
		_pulse = null
	for cell: Button in _cells.values():
		cell.modulate = Color.WHITE


## Every slot but the picked one fades in and out, unless motion is reduced.
func _start_pulse() -> void:
	if Motion.is_reduced() or not is_inside_tree():
		return
	_pulse = create_tween().set_loops()
	for cell: Vector2i in _cells:
		if cell != _selected:
			_pulse.parallel().tween_property(_cells[cell], "modulate:a", PULSE_ALPHA,
					PULSE_SECONDS).set_trans(Tween.TRANS_SINE)
	_pulse.chain()
	for cell: Vector2i in _cells:
		if cell != _selected:
			_pulse.parallel().tween_property(_cells[cell], "modulate:a", 1.0,
					PULSE_SECONDS).set_trans(Tween.TRANS_SINE)


## A press outside the slots puts the picked-up monster down.
func _input(event: InputEvent) -> void:
	if _selected.x < 0 or not (event is InputEventMouseButton or event is InputEventScreenTouch):
		return
	if not event.is_pressed():
		return
	var at: Vector2 = event.position
	if cell_at(at) == NO_CELL and is_visible_in_tree():
		cancel_move()


func _save(team: Array) -> void:
	var errors := _state.set_team(team, clock.call())
	if not errors.is_empty():
		push_warning("team: %s" % "; ".join(errors))


## The two rows of the grid, front first, each under what it means.
func _build_stage() -> void:
	var stage := VBoxContainer.new()
	stage.add_theme_constant_override("separation", 8)
	for row in PlayerState.GRID_ROWS:
		var caption := Label.new()
		caption.text = tr("ui.team.front" if row == 0 else "ui.team.back")
		caption.theme_type_variation = &"SmallLabel"
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stage.add_child(caption)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		stage.add_child(line)
		for col in PlayerState.GRID_COLS:
			var cell := LongPressButton.new()
			cell.theme_type_variation = &"CardButton"
			cell.toggle_mode = true
			cell.custom_minimum_size = CELL_SIZE
			cell.mouse_filter = Control.MOUSE_FILTER_PASS
			var portrait := MonsterPortrait.new()
			portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
			cell.add_child(portrait)
			cell.set_meta(&"portrait", portrait)
			cell.tapped.connect(tap_cell.bind(Vector2i(row, col)))
			cell.long_pressed.connect(hold_cell.bind(Vector2i(row, col)))
			cell.set_drag_forwarding(_get_cell_drag.bind(Vector2i(row, col)),
					_can_drop_on_cell, _drop_on_cell.bind(Vector2i(row, col)))
			cell.draw.connect(_draw_drop_target.bind(Vector2i(row, col)))
			line.add_child(cell)
			_cells[Vector2i(row, col)] = cell
	_body.add_child(stage)
	_body.move_child(stage, 0)


func _show_cell(cell: Vector2i, id: String) -> void:
	var button: Button = _cells[cell]
	var portrait: MonsterPortrait = button.get_meta(&"portrait")
	portrait.visible = not id.is_empty() and _catalog.has(id)
	if portrait.visible:
		portrait.show_monster(id, _catalog.get_def(id).element, true)
	button.text = "" if portrait.visible else tr("ui.team.empty_cell")
	button.set_pressed_no_signal(cell == _selected)


## The sort and filter choices, above the cards.
func _build_choices() -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	for button: OptionButton in [_sort_button, _filter_button]:
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		line.add_child(button)
	for sort in SORTS:
		_sort_button.add_item(tr("ui.team.sort.%s" % sort))
	_filter_button.add_item(tr("ui.team.filter_all"))
	for element in MonsterDef.ELEMENTS:
		_add_filter(element, "element.%s.name" % element)
	for role in MonsterDef.ROLES:
		_add_filter(role, "role.%s.name" % role)
	_sort_button.item_selected.connect(func(index: int) -> void: sort_by(SORTS[index]))
	_filter_button.item_selected.connect(
			func(index: int) -> void: filter_by(_filters[index]))
	_body.add_child(line)
	_body.move_child(line, _list.get_index())


func _add_filter(id: String, key: String) -> void:
	_filters.append(id)
	_filter_button.add_item(tr(key))


func _arrange() -> void:
	var ids := _rows.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return _rank(a) < _rank(b))
	for i in ids.size():
		_list.move_child(_rows[ids[i]], i)
		var definition := _catalog.get_def(ids[i])
		_rows[ids[i]].visible = _filter in ["", definition.element, definition.role]


## The sort key of a card: smaller comes first.
func _rank(id: String) -> Array:
	var level: int = _state.get_monster(id)["level"]
	var definition := _catalog.get_def(id)
	match _sort:
		"power":
			return [-_powers[id], id]
		"element":
			return [MonsterDef.ELEMENTS.find(definition.element), -level, id]
		"role":
			return [MonsterDef.ROLES.find(definition.role), -level, id]
	return [-level, id]


## A card: sprite, level and stars, element and role, power and where the monster is.
func _make_card(id: String) -> Button:
	var definition := _catalog.get_def(id)
	var owned := _state.get_monster(id)
	var card := Button.new()
	card.theme_type_variation = &"CardButton"
	card.toggle_mode = true
	card.custom_minimum_size = CARD_SIZE
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.tooltip_text = tr("monster.%s.name" % id)
	# Lets a finger drag scroll the list.
	card.mouse_filter = Control.MOUSE_FILTER_PASS
	var box := VBoxContainer.new()
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	card.add_child(box)
	var portrait := MonsterPortrait.new()
	portrait.show_monster(id, definition.element, true)
	box.add_child(portrait)
	var traits := HBoxContainer.new()
	traits.mouse_filter = Control.MOUSE_FILTER_IGNORE
	traits.alignment = BoxContainer.ALIGNMENT_CENTER
	var element := ElementBadge.new()
	element.element_id = definition.element
	element.custom_minimum_size = Vector2(16, 16)
	element.mouse_filter = Control.MOUSE_FILTER_IGNORE
	traits.add_child(element)
	var role := TextureRect.new()
	role.texture = UiIcons.texture("role_%s" % definition.role)
	role.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	role.mouse_filter = Control.MOUSE_FILTER_IGNORE
	traits.add_child(role)
	box.add_child(traits)
	_add_level(box, owned)
	card.set_meta(&"power", _small(box, NumberFormat.compact(_powers[id])))
	card.set_meta(&"status", _small(box, ""))
	card.set_meta(&"id", id)
	card.pressed.connect(open_panel.bind(id))
	card.button_down.connect(func() -> void: _pressed_at = Time.get_ticks_msec())
	card.set_drag_forwarding(_get_card_drag.bind(id), _can_drop_on_bench, _drop_on_bench)
	var badge := Badge.new()
	card.add_child(badge)
	badge.show_alert()
	badge.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	badge.offset_left = -24.0
	badge.offset_right = 0.0
	badge.visible = _insight.is_upgradable(_state, id, cap_source.call())
	card.set_meta(&"badge", badge)
	return card


## "Niv. n", then a star and the number of awakening stars, if any.
func _add_level(box: Container, owned: Dictionary) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 2)
	box.add_child(line)
	_small(line, tr("ui.team.level") % owned["level"])
	if owned["stars"] == 0:
		return
	var star := TextureRect.new()
	star.texture = UiIcons.texture("currency_awakening_shards")
	star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	star.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_child(star)
	_small(line, str(owned["stars"]))


func _small(box: Container, text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(label)
	return label


## Elements covered, lineage bonuses and hidden links of the team.
func _synergy_text(team: Array) -> String:
	var synergies := _insight.synergies(team)
	if synergies["elements"].is_empty():
		return ""
	var names := func(ids: Array, key: String) -> String:
		return ", ".join(PackedStringArray(ids.map(
				func(id: String) -> String: return tr(key % id))))
	var lines := PackedStringArray([
			tr("ui.team.elements") % names.call(synergies["elements"], "element.%s.name")])
	if not synergies["strong_against"].is_empty():
		lines.append(tr("ui.grimoire.strong")
				% names.call(synergies["strong_against"], "element.%s.name"))
	var lineages := PackedStringArray(synergies["lineages"].map(
			func(entry: Dictionary) -> String:
				return "%s (%d)" % [tr("lineage.%s.name" % entry["lineage"]), entry["count"]]))
	lines.append(tr("ui.team.lineages") % ", ".join(lineages) if not lineages.is_empty()
			else tr("ui.team.no_lineage"))
	if not synergies["links"].is_empty():
		lines.append(tr("ui.team.links") % names.call(synergies["links"], "link.%s.name"))
	return "\n".join(lines)


func _on_panel_toggle(monster_id: String) -> void:
	_panel.hide()
	toggle(monster_id)


func _get_card_drag(_at: Vector2, monster_id: String) -> Variant:
	if Time.get_ticks_msec() - _pressed_at < CARD_HOLD_MSEC:
		return null
	_show_drag(monster_id)
	return card_drag(monster_id)


func _get_cell_drag(_at: Vector2, cell: Vector2i) -> Variant:
	var data := cell_drag(cell)
	if data.is_empty():
		return null
	_show_drag(data["monster"])
	return data


## The monster follows the finger, above it, and the cell under the finger lights up.
func _show_drag(monster_id: String) -> void:
	set_drag_preview(DragPreview.new(monster_id, _catalog.get_def(monster_id).element))
	set_process(true)


func _process(_delta: float) -> void:
	highlight_drop_at(get_global_mouse_position())


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END and is_node_ready():
		set_process(false)
		_set_drop_target(NO_CELL)


## The cell of the lineup under the global point `at`, NO_CELL if none.
func cell_at(at: Vector2) -> Vector2i:
	for cell: Vector2i in _cells:
		if (_cells[cell] as Button).get_global_rect().has_point(at):
			return cell
	return NO_CELL


## Lights up the cell a drop at `at` would go to.
func highlight_drop_at(at: Vector2) -> void:
	_set_drop_target(cell_at(at))


func get_drop_target() -> Vector2i:
	return _drop_target


func _set_drop_target(cell: Vector2i) -> void:
	if cell == _drop_target:
		return
	var old := _drop_target
	_drop_target = cell
	for changed: Vector2i in [old, cell]:
		if _cells.has(changed):
			_cells[changed].queue_redraw()


func _draw_drop_target(cell: Vector2i) -> void:
	if cell != _drop_target:
		return
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color(UiPalette.GOLD, 0.2)
	frame.border_color = UiPalette.GOLD
	frame.set_border_width_all(UiThemeBuilder.BORDER + 1)
	frame.set_corner_radius_all(UiThemeBuilder.RADIUS)
	var button: Button = _cells[cell]
	button.draw_style_box(frame, Rect2(Vector2.ZERO, button.size))


func _can_drop_on_cell(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.has("monster")


func _drop_on_cell(_at: Vector2, data: Variant, cell: Vector2i) -> void:
	drop_on_cell(cell, data)


func _can_drop_on_bench(_at: Vector2, data: Variant) -> bool:
	return data is Dictionary and data.get("from", NO_CELL) != NO_CELL


func _drop_on_bench(_at: Vector2, data: Variant) -> void:
	drop_on_bench(data)

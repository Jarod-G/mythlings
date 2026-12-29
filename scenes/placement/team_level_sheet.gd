class_name TeamLevelSheet
extends Control
## The bottom sheet of "Monter l'équipe" (#898): Souls and gold owned, one row per monster with its
## level now and after, the steps +1 / +5 / maximum, the power and the one button that pays. The
## plan and the payment are `TeamLeveling`'s. Display only.

## The levels of the plan were paid and saved.
signal leveled

const ROW_HEIGHT := 50.0
const FILL_SECONDS := 0.5
const STEP_KEYS := {1: "ui.team_level.step_1", 5: "ui.team_level.step_5",
		TeamLeveling.MAX: "ui.team_level.step_max"}

var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## The level cap of the server, 0 if unknown.
var cap_source: Callable = func() -> int: return 0

var _rules: TeamLeveling
var _catalog: MonsterCatalog
var _state: PlayerState
var _ids := []
var _step := 1
var _plan := {}
var _chips := {}  # currency -> CurrencyChip
var _cap := Label.new()
var _rows := VBoxContainer.new()
var _bars := {}  # id -> ProgressBar
var _texts := {}  # id -> [level now Label, level after Label]
var _steps := {}  # step -> Button
var _power := Label.new()
var _reason := Label.new()
var _title := Label.new()
var _confirm := Button.new()
var _cost := CostLabel.new()
var _count := Label.new()
var _tween: Tween


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.6)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and not event.pressed:
			close())
	add_child(dim)
	var layout := VBoxContainer.new()
	layout.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	layout.alignment = BoxContainer.ALIGNMENT_END
	layout.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_theme_constant_override(&"separation", 8)
	add_child(layout)
	var plates := HBoxContainer.new()
	plates.alignment = BoxContainer.ALIGNMENT_CENTER
	plates.add_theme_constant_override(&"separation", 16)
	plates.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(plates)
	for currency: String in ["souls", "gold"]:
		var chip := CurrencyChip.new()
		plates.add_child(chip)
		_chips[currency] = chip
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	layout.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 6)
	card.add_child(column)
	var head := HBoxContainer.new()
	column.add_child(head)
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override(&"font_size", 24)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_title)
	_cap.theme_type_variation = &"SmallLabel"
	head.add_child(_cap)
	var steps := HBoxContainer.new()
	steps.add_theme_constant_override(&"separation", 8)
	column.add_child(steps)
	for step: int in TeamLeveling.STEPS:
		var button := Button.new()
		button.toggle_mode = true
		button.custom_minimum_size = Vector2(0, 48)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(choose.bind(step))
		steps.add_child(button)
		_steps[step] = button
	_rows.add_theme_constant_override(&"separation", 4)
	column.add_child(_rows)
	_power.theme_type_variation = &"SmallLabel"
	_power.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(_power)
	_reason.theme_type_variation = &"SmallLabel"
	_reason.add_theme_color_override(&"font_color", UiPalette.DANGER.lightened(0.4))
	_reason.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	column.add_child(_reason)
	_confirm.theme_type_variation = &"PrimaryButton"
	_confirm.custom_minimum_size = Vector2(0, 64)
	_confirm.pressed.connect(confirm)
	column.add_child(_confirm)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	_confirm.add_child(texts)
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_count.add_theme_color_override(&"font_color", UiPalette.PRIMARY_TEXT)
	_count.add_theme_constant_override(&"outline_size", 0)
	texts.add_child(_count)
	_cost.add_theme_font_size_override(&"normal_font_size", UiThemeBuilder.FONT_SIZE_SMALL)
	_cost.add_theme_color_override(&"default_color", UiPalette.PRIMARY_TEXT)
	_cost.mouse_filter = MOUSE_FILTER_IGNORE
	texts.add_child(_cost)
	hide()


func setup(rules: TeamLeveling, catalog: MonsterCatalog) -> void:
	_rules = rules
	_catalog = catalog
	_title.text = tr("ui.team_level.title")
	for step: int in _steps:
		_steps[step].text = tr(STEP_KEYS[step])


## Shows the sheet for the monsters `ids` of `state`, in team order, on the +1 step.
func open(state: PlayerState, ids: Array) -> void:
	_state = state
	_ids = ids.filter(func(id: String) -> bool: return state.owns(id))
	_step = 1
	for child in _rows.get_children():
		_rows.remove_child(child)
		child.queue_free()
	_bars.clear()
	_texts.clear()
	for id: String in _ids:
		_rows.add_child(_row(id))
	_refresh()
	show()


func close() -> void:
	hide()


func choose(step: int) -> void:
	_step = step
	_refresh()


## Pays the plan shown; the bars then fill from the old levels.
func confirm() -> void:
	var plan := _plan
	if _rules.apply(_state, plan, cap_source.call(), clock.call()).size() > 0:
		_refresh()
		return
	AudioDirector.of(self).play_sfx(&"level_up")
	_refresh()
	if not Motion.is_reduced() and is_visible_in_tree():
		_fill(plan["levels"])
	leveled.emit()


func get_plan() -> Dictionary:
	return _plan


func get_confirm_button() -> Button:
	return _confirm


func get_reason_text() -> String:
	return _reason.text if _reason.visible else ""


## "30" or "30 36" (now, after) or "Niveau max", as the row of `id` reads.
func get_row_text(id: String) -> String:
	var now: Label = _texts[id][0]
	var after: Label = _texts[id][1]
	return "%s %s" % [now.text, after.text] if after.visible else now.text


func _row(id: String) -> Control:
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Card"
	panel.custom_minimum_size.y = ROW_HEIGHT
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	panel.add_child(line)
	var element := _catalog.get_def(id).element
	var portrait := MonsterPortrait.new()
	portrait.custom_minimum_size = Vector2(40, 40)
	line.add_child(portrait)
	portrait.show_monster(id, element, true)
	var middle := VBoxContainer.new()
	middle.alignment = BoxContainer.ALIGNMENT_CENTER
	middle.size_flags_horizontal = SIZE_EXPAND_FILL
	middle.add_theme_constant_override(&"separation", 2)
	line.add_child(middle)
	var named := HBoxContainer.new()
	named.add_theme_constant_override(&"separation", 4)
	middle.add_child(named)
	var badge := ElementBadge.new()
	badge.custom_minimum_size = Vector2(16, 16)
	badge.element_id = element
	named.add_child(badge)
	var monster_name := Label.new()
	monster_name.text = tr("monster.%s.name" % id)
	monster_name.theme_type_variation = &"SmallLabel"
	monster_name.clip_text = true
	monster_name.size_flags_horizontal = SIZE_EXPAND_FILL
	named.add_child(monster_name)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.theme_type_variation = &"EnergyBar"
	bar.custom_minimum_size.y = 8
	middle.add_child(bar)
	_bars[id] = bar
	var now := Label.new()
	now.theme_type_variation = &"SmallLabel"
	line.add_child(now)
	var arrow := Label.new()
	arrow.text = "›"
	line.add_child(arrow)
	var after := Label.new()
	after.theme_type_variation = &"TitleLabel"
	after.add_theme_font_size_override(&"font_size", 20)
	after.add_theme_color_override(&"font_color", UiPalette.CONFIRM.lightened(0.45))
	line.add_child(after)
	_texts[id] = [now, after, arrow]
	return panel


func _refresh() -> void:
	var server_cap: int = cap_source.call()
	_plan = _rules.plan(_state, _ids, _step, server_cap)
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))
	_cap.text = tr("ui.team_level.cap") % _plan["cap"]
	for step: int in _steps:
		_steps[step].set_pressed_no_signal(step == _step)
		_steps[step].theme_type_variation = &"SelectedButton" if step == _step else &""
	for id: String in _ids:
		var levels: Dictionary = _plan["levels"][id]
		var now: Label = _texts[id][0]
		var after: Label = _texts[id][1]
		var maxed: bool = levels["from"] >= _plan["cap"]
		now.text = tr("ui.team_level.maxed") if maxed else str(levels["from"])
		after.visible = levels["to"] > levels["from"]
		(_texts[id][2] as Label).visible = after.visible
		after.text = str(levels["to"])
		_bars[id].max_value = _plan["cap"]
		_bars[id].value = levels["from"]
	_power.text = tr("ui.team_level.power") % [NumberFormat.compact(_plan["power_before"]),
			NumberFormat.compact(_plan["power_after"])]
	var count: int = _plan["count"]
	_reason.text = _why(_plan)
	_reason.visible = _reason.text != ""
	_confirm.disabled = count == 0
	_count.text = tr("ui.team_level.confirm_one") if count == 1 \
			else tr("ui.team_level.confirm") % count
	_cost.visible = count > 0
	_cost.show_cost("{souls} %s   {gold} %s" % [NumberFormat.compact(_plan["souls"]),
			NumberFormat.compact(_plan["gold"])])


## Why nothing, or not all, can be paid; "" when the plan is whole.
func _why(plan: Dictionary) -> String:
	if plan["missing"] != "":
		return tr("ui.team_level.short_%s" % plan["missing"])
	if plan["count"] == 0:
		return tr("ui.team_level.all_max")
	return ""


## The bars run from the levels before the payment to the new ones.
func _fill(levels: Dictionary) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween().set_parallel()
	for id: String in levels:
		var bar: ProgressBar = _bars[id]
		bar.value = levels[id]["from"]
		_tween.tween_property(bar, "value", float(levels[id]["to"]), FILL_SECONDS)

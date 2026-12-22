class_name MineScreen
extends Control
## The mine "Les Galeries oubliées" (E17-4): a grid of rock to dig downward, the picks left and the
## three tools on top. A tap digs a cell next to an open one; a tool is armed first, then used on
## a cell. All rules and rewards are the core `Mine`'s. Display only.

## "Back": to the Événements tab.
signal back_requested

const CURRENCIES: Array[String] = ["gold", "cloth", "mist_thread", "awakening_shards"]
const GAP := 2
const TOOL_SIZE := Vector2(0, 48)
const DEBRIS := 6
const DEBRIS_COLOR := Color("8e8b9c")
const SHAKE_PIXELS := 6.0
const SHAKE_SECONDS := 0.05
const STAGGER_SECONDS := 0.05
const FLOAT_SECONDS := 0.9
const FLOAT_PIXELS := 36.0
const BANNER_SECONDS := 2.5

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _mine: Mine
var _state: PlayerState
var _entry := {}
var _week := ""
var _layout: Array[Dictionary] = []
var _cells: Array[MineCell] = []
var _tool := ""
var _chips := {}  # currency -> CurrencyChip
var _tools := {}  # tool id -> Button
var _picks := Label.new()
var _hint := Label.new()
var _back := Button.new()
var _scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _fx := Control.new()
var _banner := PanelContainer.new()
var _banner_label := Label.new()
var _banner_tween: Tween
var _popup: GamePopup


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.mine.title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ScreenTemplate.apply(layout, title, _back)
	_back.pressed.connect(func() -> void: back_requested.emit())
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override(&"separation", 4)
	layout.add_child(chips)
	for currency in CURRENCIES:
		var chip := CurrencyChip.new()
		chips.add_child(chip)
		_chips[currency] = chip
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 4)
	layout.add_child(bar)
	_picks.theme_type_variation = &"SectionLabel"
	_picks.size_flags_horizontal = SIZE_EXPAND_FILL
	_picks.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bar.add_child(_picks)
	for id in Mine.TOOLS:
		var button := Button.new()
		button.toggle_mode = true
		button.focus_mode = FOCUS_NONE
		button.name = id.capitalize()
		button.custom_minimum_size = Vector2(64, TOOL_SIZE.y)
		button.icon = UiIcons.texture("tool_" + id, 24)
		button.toggled.connect(func(on: bool) -> void: _arm(id if on else ""))
		bar.add_child(button)
		_tools[id] = button
	_hint.theme_type_variation = &"SmallLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 32)
	layout.add_child(_hint)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_scroll)
	var holder := CenterContainer.new()
	holder.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(holder)
	_grid.add_theme_constant_override(&"h_separation", GAP)
	_grid.add_theme_constant_override(&"v_separation", GAP)
	holder.add_child(_grid)
	_fx.set_anchors_preset(PRESET_FULL_RECT)
	_fx.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fx)
	_banner.theme_type_variation = &"Card"
	_banner.mouse_filter = MOUSE_FILTER_IGNORE
	_banner_label.theme_type_variation = &"SectionLabel"
	_banner.add_child(_banner_label)
	_banner.set_anchors_preset(PRESET_CENTER_TOP)
	_banner.grow_horizontal = GROW_DIRECTION_BOTH
	_banner.offset_top = 112
	_banner.hide()
	_fx.add_child(_banner)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_mine = Mine.load_from(loader)
	_grid.columns = _mine.width()
	for i in _mine.width() * _mine.height():
		var cell := MineCell.new()
		cell.index = i
		cell.pressed.connect(_on_cell.bind(i))
		_grid.add_child(cell)
		_cells.append(cell)


## Redraws the mine for `state` at the current time and scrolls to the deepest open row.
func show_state(state: PlayerState) -> void:
	_state = state
	_arm("")
	_close_popup()
	_refresh()
	var row := maxi(_mine.row_reached(_entry) - 2, 0)
	_scroll.set_deferred(&"scroll_vertical", row * (MineCell.SIZE + GAP))


func get_cell(index: int) -> MineCell:
	return _cells[index]


func get_cells() -> Array[MineCell]:
	return _cells


func get_tool_button(tool_id: String) -> Button:
	return _tools[tool_id]


func get_picks_text() -> String:
	return _picks.text


func get_hint_text() -> String:
	return _hint.text


func get_chip(currency: String) -> CurrencyChip:
	return _chips[currency]


func get_armed_tool() -> String:
	return _tool


func get_back_button() -> Button:
	return _back


func get_chest_popup() -> GamePopup:
	return _popup


func is_banner_shown() -> bool:
	return _banner.visible


func get_banner_text() -> String:
	return _banner_label.text


## Arms `tool_id` for the next tap on a cell, "" puts it down.
func _arm(tool_id: String) -> void:
	_tool = tool_id
	for id: String in _tools:
		_tools[id].set_pressed_no_signal(id == tool_id)
	_hint.text = tr("ui.mine.hint_" + tool_id) if tool_id != "" else _default_hint()


func _default_hint() -> String:
	if _entry.is_empty():
		return ""
	if _entry["chest_taken"]:
		return tr("ui.mine.done")
	return tr("ui.mine.hint" if _entry["picks"] > 0 else "ui.mine.no_picks")


func _refresh() -> void:
	var now: int = clock.call()
	_entry = _mine.view(_state, GameDay.of(now))
	if _entry["week"] != _week:
		_week = _entry["week"]
		_layout = _mine.layout(_week)
	_picks.text = tr("ui.mine.picks") % [_entry["picks"], _mine.pick_cap()]
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))
	for id: String in _tools:
		var count: int = _entry["tools"][id]
		var button: Button = _tools[id]
		button.text = "×%d" % count
		button.disabled = count == 0
	for cell in _cells:
		var i := cell.index
		var open: bool = i in _entry["opened"]
		var info := _layout[i]
		cell.show_cell(open, info["hard"], info["content"], i in _entry["revealed"],
				not open and _mine.is_diggable(_entry, i))
		cell.disabled = false
	if _tool == "":
		_hint.text = _default_hint()


func _on_cell(index: int) -> void:
	var cell := _cells[index]
	var now: int = clock.call()
	var result: Dictionary
	if _tool == "":
		if cell.is_open():
			return
		var problem := _problem(index)
		if problem != "":
			_refuse(cell, problem)
			return
		result = _mine.dig(_state, index, now)
	else:
		if cell.is_open() and _tool != "lantern":
			return
		result = _mine.use_tool(_state, _tool, index, now)
	if not result["errors"].is_empty():
		_refuse(cell, tr("ui.mine.refused"))
		return
	var used := _tool
	_arm("")
	_refresh()
	_celebrate(index, used, result)


## Why `index` cannot be dug now, "" when it can.
func _problem(index: int) -> String:
	if _entry["picks"] < _mine.cost(_week, index):
		return tr("ui.mine.no_picks")
	if index == _mine.chest_cell() and _entry["opened"].size() < _mine.chest_seal():
		return tr("ui.mine.chest_sealed") % (_mine.chest_seal() - _entry["opened"].size())
	if not _mine.is_diggable(_entry, index):
		return tr("ui.mine.unreachable")
	return ""


func _refuse(cell: MineCell, text: String) -> void:
	_hint.text = text
	Motion.wiggle(cell)


## What the dig shows: crack and debris, the loot floating up, a shake for dynamite, a banner for a
## page, the chest's reveal.
func _celebrate(index: int, used: String, result: Dictionary) -> void:
	var opened: Array = result["opened"]
	var order := opened.duplicate()
	order.sort_custom(func(a: int, b: int) -> bool: return a < b)
	for step in order.size():
		var cell := _cells[order[step]]
		if Motion.is_reduced():
			continue
		var tween := create_tween()
		tween.tween_interval(step * STAGGER_SECONDS)
		tween.tween_callback(func() -> void:
			Motion.pop_in(cell)
			_debris(cell))
	if used == "dynamite":
		_shake()
	elif used == "lantern":
		for cell in _cells:
			if cell.index in _entry["revealed"]:
				Motion.sparkle(cell)
	var shown := 0
	# The chest's own reveal lists its rewards.
	for currency: String in ([] if result["found"].has(Mine.CHEST) else result["rewards"].keys()):
		_float(_cells[index], "currency_" + currency, "+%d" % result["rewards"][currency], shown)
		shown += 1
	for tool_id: String in Mine.TOOLS:
		if result["found"].has(tool_id):
			_float(_cells[index], "tool_" + tool_id, "+%d" % result["found"][tool_id], shown)
			shown += 1
	if result["found"].has(Mine.PAGE):
		_show_banner(tr("ui.mine.page"))
	if result["found"].has(Mine.CHEST):
		_open_chest(result["rewards"])


func _debris(cell: MineCell) -> void:
	if Motion.is_reduced() or not is_inside_tree():
		return
	var middle := cell.get_global_rect().get_center()
	for i in DEBRIS:
		var piece := ColorRect.new()
		piece.color = DEBRIS_COLOR
		piece.size = Vector2(4, 4)
		piece.mouse_filter = MOUSE_FILTER_IGNORE
		piece.top_level = true
		_fx.add_child(piece)
		piece.global_position = middle
		var target := middle + Vector2.from_angle(TAU * i / DEBRIS + 0.3) * 20.0 + Vector2(0, 10)
		var tween := piece.create_tween().set_parallel()
		tween.tween_property(piece, "global_position", target, 0.35).set_ease(Tween.EASE_OUT)
		tween.tween_property(piece, "modulate:a", 0.0, 0.35)
		tween.chain().tween_callback(piece.queue_free)


func _shake() -> void:
	if Motion.is_reduced():
		return
	var tween := create_tween()
	for offset: float in [SHAKE_PIXELS, -SHAKE_PIXELS, SHAKE_PIXELS / 2.0, 0.0]:
		tween.tween_property(_scroll, "offset_transform_position", Vector2(offset, 0), SHAKE_SECONDS)


## An icon and an amount rising from `cell`, `slot` places apart.
func _float(cell: MineCell, icon_id: String, text: String, slot: int) -> void:
	var line := _amount_line(icon_id, text)
	line.top_level = true
	_fx.add_child(line)
	line.global_position = cell.get_global_rect().get_center() + Vector2(-20, -16 - 24 * slot)
	if Motion.is_reduced():
		get_tree().create_timer(FLOAT_SECONDS).timeout.connect(line.queue_free)
		return
	var tween := line.create_tween().set_parallel()
	tween.tween_property(line, "global_position:y", line.global_position.y - FLOAT_PIXELS,
			FLOAT_SECONDS).set_ease(Tween.EASE_OUT)
	tween.tween_property(line, "modulate:a", 0.0, FLOAT_SECONDS).set_delay(FLOAT_SECONDS / 2.0)
	tween.chain().tween_callback(line.queue_free)


func _amount_line(icon_id: String, text: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(icon_id, 24)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	line.add_child(icon)
	var label := Label.new()
	label.text = text
	line.add_child(label)
	return line


func _show_banner(text: String) -> void:
	_banner_label.text = text
	_banner.show()
	if _banner_tween:
		_banner_tween.kill()
	_banner.modulate.a = 1.0
	_banner_tween = create_tween()
	_banner_tween.tween_interval(BANNER_SECONDS)
	if not Motion.is_reduced():
		_banner_tween.tween_property(_banner, "modulate:a", 0.0, 0.3)
	_banner_tween.tween_callback(_banner.hide)


func _open_chest(rewards: Dictionary) -> void:
	_close_popup()
	_popup = GamePopup.new()
	_popup.set_title(tr("ui.mine.chest_title"))
	var picture := TextureRect.new()
	picture.texture = UiIcons.texture("mine_chest", 24)
	picture.custom_minimum_size = Vector2(96, 96)
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_popup.add_content(picture)
	for currency: String in rewards:
		var line := _amount_line("currency_" + currency, "+%s" % NumberFormat.compact(rewards[currency]))
		line.alignment = BoxContainer.ALIGNMENT_CENTER
		_popup.add_content(line)
	_popup.add_button(tr("ui.mine.chest_ok"), true).pressed.connect(_close_popup)
	add_child(_popup)
	Motion.pop_in(picture)
	Motion.sparkle(picture)


func _close_popup() -> void:
	if _popup:
		_popup.queue_free()
		_popup = null

class_name PurchaseSheet
extends Control
## The one sheet of a purchase (#764): the target when the goods need one (a scrolling grid), the
## number of packs, what it changes, the balance after and one amber "Acheter" button. A tap on the
## dim layer or the cross closes it. Display only: the owner prices, checks and buys.

signal closed

const COLUMNS := 4
const CELL := Vector2(78, 88)
const GRID_HEIGHT := 184.0
const DIM := Color(0, 0, 0, 0.65)

var _icon := TextureRect.new()
var _title := Label.new()
var _subtitle := Label.new()
var _scroll := ScrollContainer.new()
var _grid := GridContainer.new()
var _name := Label.new()
var _change := Label.new()
var _minus := Button.new()
var _plus := Button.new()
var _count := Label.new()
var _stepper := HBoxContainer.new()
var _buy := Button.new()
var _price := CostLabel.new()
var _left := Label.new()
var _close := Button.new()
var _cells := {}  # target id -> Button
var _spec := {}
var _target := ""
var _packs := 1


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = DIM
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			close())
	add_child(dim)
	var panel := PanelContainer.new()
	panel.set_anchors_preset(PRESET_BOTTOM_WIDE)
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 8)
	panel.add_child(box)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	_picture(_icon, 48)
	head.add_child(_icon)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 0)
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override(&"font_size", 22)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_subtitle.theme_type_variation = &"SmallLabel"
	_subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(_title)
	titles.add_child(_subtitle)
	head.add_child(titles)
	_close.text = "×"
	_close.custom_minimum_size = Vector2(48, 48)
	_close.size_flags_vertical = SIZE_SHRINK_CENTER
	_close.pressed.connect(close)
	head.add_child(_close)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_grid.columns = COLUMNS
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 6)
	_grid.add_theme_constant_override("v_separation", 6)
	_scroll.add_child(_grid)
	box.add_child(_scroll)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_change.theme_type_variation = &"SmallLabel"
	_change.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	texts.add_child(_name)
	texts.add_child(_change)
	row.add_child(texts)
	for button: Button in [_minus, _plus]:
		button.custom_minimum_size = Vector2(48, 48)
		button.size_flags_vertical = SIZE_SHRINK_CENTER
	_minus.text = "−"
	_plus.text = "+"
	_minus.pressed.connect(step.bind(-1))
	_plus.pressed.connect(step.bind(1))
	_count.custom_minimum_size.x = 36
	_count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_stepper.add_child(_minus)
	_stepper.add_child(_count)
	_stepper.add_child(_plus)
	row.add_child(_stepper)
	_buy.theme_type_variation = &"PrimaryButton"
	_buy.custom_minimum_size = Vector2(0, 52)
	_buy.pressed.connect(_on_buy)
	box.add_child(_buy)
	_price.mouse_filter = MOUSE_FILTER_IGNORE
	_price.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_price.add_theme_color_override(&"default_color", UiPalette.PRIMARY_TEXT)
	_price.add_theme_constant_override(&"outline_size", 0)
	_price.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_buy.add_child(_price)
	_left.theme_type_variation = &"SmallLabel"
	_left.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_left)
	hide()


## `spec`: {title, subtitle, icon, targets ([{id, caption, art (a Control for the cell)}], [] when
## the goods need none), max (Callable(target) -> packs), price, currency (token), currency_name,
## balance, describe (Callable(target, packs) -> {name, change, ready}), buy (Callable(target,
## packs)), stepper (bool)}.
func open(spec: Dictionary) -> void:
	_spec = spec
	_title.text = spec["title"]
	_subtitle.text = spec["subtitle"]
	_icon.texture = spec["icon"]
	for child in _grid.get_children():
		_grid.remove_child(child)
		child.queue_free()
	_cells.clear()
	_target = ""
	_packs = 1
	var targets: Array = spec["targets"]
	for target: Dictionary in targets:
		_grid.add_child(_build_cell(target))
	_scroll.visible = not targets.is_empty()
	_scroll.custom_minimum_size.y = minf(GRID_HEIGHT,
			ceilf(targets.size() / float(COLUMNS)) * (CELL.y + 6.0))
	_stepper.visible = spec.get("stepper", true)
	if not targets.is_empty():
		_target = targets[0]["id"]
	show()
	_refresh()


func close() -> void:
	if visible:
		hide()
		closed.emit()


func choose(target: String) -> void:
	_target = target
	_packs = 1
	_refresh()


## `delta` packs more or fewer, within 1 and what may be bought.
func step(delta: int) -> void:
	_packs = clampi(_packs + delta, 1, maxi(_max(), 1))
	_refresh()


func get_title_text() -> String:
	return _title.text


func get_target_choices() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(_cells.keys())
	return ids


func get_target_button(target: String) -> Button:
	return _cells[target]


func get_target() -> String:
	return _target


func get_packs() -> int:
	return _packs


func get_change_text() -> String:
	return "%s\n%s" % [_name.text, _change.text]


func get_price_text() -> String:
	return _price.get_plain()


func get_left_text() -> String:
	return _left.text


func get_buy_button() -> Button:
	return _buy


func get_step_button(delta: int) -> Button:
	return _minus if delta < 0 else _plus


func _max() -> int:
	return _spec["max"].call(_target)


func _refresh() -> void:
	for id: String in _cells:
		_cells[id].set_pressed_no_signal(id == _target)
	var text: Dictionary = _spec["describe"].call(_target, _packs)
	_name.text = text["name"]
	_change.text = text["change"]
	_change.add_theme_color_override(&"font_color",
			UiPalette.HP.lightened(0.35) if text.get("ready", false) else UiPalette.TEXT_DIM)
	_count.text = "×%d" % _packs
	var most := _max()
	_minus.disabled = _packs <= 1
	_plus.disabled = _packs >= most
	var total: int = _spec["price"] * _packs
	_buy.disabled = most < _packs
	_price.show_cost(tr("ui.shop.buy") % ("%s %d" % [_spec["currency"], total]))
	_left.text = tr("ui.shop.left_after") % [_spec["balance"] - total, _spec["currency_name"]]
	_left.visible = not _buy.disabled


func _on_buy() -> void:
	var target := _target
	var packs := _packs
	close()
	_spec["buy"].call(target, packs)


func _build_cell(target: Dictionary) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"CardButton"
	button.toggle_mode = true
	button.custom_minimum_size = CELL
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.mouse_filter = MOUSE_FILTER_PASS
	button.pressed.connect(choose.bind(target["id"]))
	var art: Control = target["art"]
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.size = Vector2(48, 48)
	art.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_KEEP_SIZE)
	art.position.y = 6.0
	button.add_child(art)
	var caption := Label.new()
	caption.theme_type_variation = &"SmallLabel"
	caption.text = target["caption"]
	caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	caption.mouse_filter = MOUSE_FILTER_IGNORE
	caption.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	caption.offset_top = -26.0
	caption.offset_bottom = -4.0
	button.add_child(caption)
	_cells[target["id"]] = button
	return button


static func _picture(rect: TextureRect, side: int) -> void:
	rect.custom_minimum_size = Vector2(side, side)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

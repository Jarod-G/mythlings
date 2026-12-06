class_name CatchUpScreen
extends Control
## The catch-up shop (E13-7, E10-63), "Comptoir des Écailles", opened from the Marché: a grid of tiles
## (the goods' icon, the quantity in large type, packs left this week, the price in Scales). A tap on
## a tile asks for a target when the pack needs one (a sheet of monster portraits or element icons),
## then for a confirmation that says what is given and received; a reward pop follows. Display only:
## every buy is `Shop.buy`.

signal back_requested

const TILE_SIZE := Vector2(152, 172)
const ICON_SIZE := 48
const SHEET_COLUMNS := 3

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _shop: Shop
var _state: PlayerState
var _scales := CurrencyChip.new()
var _grid := GridContainer.new()
var _message := Label.new()
var _back := Button.new()
var _help := Button.new()
var _popup := ShopPopup.new()
var _tiles := {}  # item id -> {button, left, price, stamp, name, icon}
## The pack being bought, and the target picked for it ("" when it has none).
var _pending := ""
var _choices := {}  # target id -> Button, of the sheet being shown


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.catch_up.name"
	layout.add_child(title)
	_back.pressed.connect(func() -> void: back_requested.emit())
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	_scales.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(_scales)
	_help.text = "?"
	_help.custom_minimum_size = Vector2(48, 48)
	_help.pressed.connect(func() -> void:
		InfoTooltip.show_text(_help, tr("shop.catch_up.name"), tr("ui.shop.help")))
	header.add_child(_help)
	layout.add_child(header)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_grid.columns = 2
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	scroll.add_child(_grid)
	_message.theme_type_variation = &"SmallLabel"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_message)
	ScreenTemplate.apply(layout, title, _back)
	add_child(_popup)


## Call once.
func setup(loader: DataLoader) -> void:
	_shop = Shop.load_from(loader)
	for item in _shop.items():
		_grid.add_child(_build_tile(item))


## Redraws the balance and the tiles for `state`.
func show_state(state: PlayerState) -> void:
	_state = state
	var now: int = clock.call()
	_scales.show_amount("scales", state.get_currency("scales"))
	for item in _shop.items():
		var tile: Dictionary = _tiles[item["id"]]
		var left := _shop.left(state, item["id"], now)
		var poor: bool = state.get_currency("scales") < item["price"]
		var needs_target := _shop.target_kind(item["id"]) != ""
		var no_target := needs_target and _targets(_shop.target_kind(item["id"])).is_empty()
		tile["left"].text = tr("ui.shop.stock") % [left, item["weekly_limit"]]
		tile["stamp"].visible = left <= 0
		tile["price"].show_cost(CostLabel.danger(tr("ui.shop.price") % item["price"], poor and left > 0))
		tile["button"].disabled = left <= 0 or poor or no_target
		tile["button"].modulate = Color(0.7, 0.7, 0.7) if left <= 0 or poor else Color.WHITE


func get_back_button() -> Button:
	return _back


func get_help_button() -> Button:
	return _help


func get_popup() -> ShopPopup:
	return _popup


func get_tile(item_id: String) -> Button:
	return _tiles[item_id]["button"]


## What a tile says: quantity, goods, packs left, price.
func get_tile_text(item_id: String) -> String:
	var tile: Dictionary = _tiles[item_id]
	return "\n".join(PackedStringArray([tile["quantity"].text, tile["name"].text, tile["left"].text,
			tile["price"].get_plain()]))


func is_sold_out(item_id: String) -> bool:
	return _tiles[item_id]["stamp"].visible


func get_message_text() -> String:
	return _message.text


## The targets the open sheet offers.
func get_target_choices() -> Array[String]:
	var ids: Array[String] = []
	ids.assign(_choices.keys())
	return ids


func get_target_button(target: String) -> Button:
	return _choices[target]


## A tap on a tile: the sheet of targets for a pack that needs one, else the confirmation.
func tap(item_id: String) -> void:
	if _tiles[item_id]["button"].disabled:
		return
	_pending = item_id
	var kind := _shop.target_kind(item_id)
	if kind == "":
		_confirm("")
		return
	_choices.clear()
	_popup.open(tr("ui.shop.pick_monster" if kind == "monster" else "ui.shop.pick_element"), "",
			[{"text": tr("ui.shop.cancel")}], _build_sheet(kind))


## A target picked in the sheet: the confirmation follows.
func choose(target: String) -> void:
	_popup.close()
	_confirm(target)


func _confirm(target: String) -> void:
	var item := _item(_pending)
	_popup.open(tr("ui.shop.confirm_title"), tr("ui.shop.confirm_body") % [item["price"], _goods(item, target)],
			[{"text": tr("ui.shop.cancel")}, {"text": tr("ui.shop.confirm"), "call": _buy.bind(_pending, target)}])


func _buy(item_id: String, target: String) -> void:
	var errors := _shop.buy(_state, item_id, target, clock.call())
	_message.text = "" if errors.is_empty() else tr("ui.shop.refused")
	show_state(_state)
	if errors.is_empty():
		var item := _item(item_id)
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture("currency_%s" % item["kind"], 24)
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		_popup.open(tr("ui.shop.done"), _goods(item, target), [{"text": tr("ui.shop.ok")}], icon)


## "+10 Fragments (Renard de Braise)", the goods of a pack for a target.
func _goods(item: Dictionary, target: String) -> String:
	var kind: String = item["kind"]
	var goods: String = tr("ui.shop.goods") % [item["amount"], tr("shop.kind.%s" % kind)]
	if target == "":
		return goods
	var named := tr("monster.%s.name" % target) if _shop.target_kind(item["id"]) == "monster" \
			else tr("element.%s.name" % target)
	return "%s (%s)" % [goods, named]


func _item(item_id: String) -> Dictionary:
	for item in _shop.items():
		if item["id"] == item_id:
			return item
	return {}


## The ids a pack of that target kind may be given to.
func _targets(kind: String) -> Array:
	return Array(_state.get_monster_ids()) if kind == "monster" else PlayerState.ELEMENTS


## Portraits (monsters) or element icons to tap, in a grid.
func _build_sheet(kind: String) -> Control:
	var catalog := MonsterCatalog.load_from(DataLoader.new())
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 240)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var grid := GridContainer.new()
	grid.columns = SHEET_COLUMNS
	grid.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	scroll.add_child(grid)
	for id: String in _targets(kind):
		var button := Button.new()
		button.custom_minimum_size = Vector2(88, 112)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.pressed.connect(choose.bind(id))
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		label.offset_top = -44.0
		label.offset_bottom = -2.0
		label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		button.add_child(label)
		if kind == "monster":
			label.text = tr("monster.%s.name" % id)
			var element: String = catalog.get_def(id).element if catalog.has(id) else ""
			var portrait := MonsterPortrait.new()
			portrait.mouse_filter = MOUSE_FILTER_IGNORE
			portrait.size = Vector2(48, 48)
			portrait.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_KEEP_SIZE)
			portrait.position.y = 4.0
			portrait.show_monster(id, element, true)
			button.add_child(portrait)
		else:
			label.text = tr("element.%s.name" % id)
			var badge := ElementBadge.new()
			badge.element_id = id
			badge.mouse_filter = MOUSE_FILTER_IGNORE
			badge.size = Vector2(40, 40)
			badge.set_anchors_and_offsets_preset(PRESET_CENTER_TOP, PRESET_MODE_KEEP_SIZE)
			badge.position.y = 8.0
			button.add_child(badge)
		_choices[id] = button
		grid.add_child(button)
	return scroll


func _build_tile(item: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size = TILE_SIZE
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(tap.bind(item["id"]))
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_top = 6.0
	box.offset_bottom = -6.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	button.add_child(box)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture("currency_%s" % item["kind"], 24)
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	icon.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE)
	icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var quantity := Label.new()
	quantity.theme_type_variation = &"TitleLabel"
	quantity.text = "+%s" % NumberFormat.compact(item["amount"])
	var item_name := Label.new()
	item_name.theme_type_variation = &"SmallLabel"
	item_name.text = tr("shop.kind.%s" % item["kind"])
	var left := Label.new()
	left.theme_type_variation = &"SmallLabel"
	var price := CostLabel.new()
	price.mouse_filter = MOUSE_FILTER_IGNORE
	for label: Label in [quantity, item_name, left]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(label)
	box.add_child(price)
	# A real stamp: a plate with its own outline, tilted, centred on the tile.
	var stamp := PanelContainer.new()
	var plate := StyleBoxFlat.new()
	plate.bg_color = Color(0.1, 0.05, 0.06, 0.92)
	plate.border_color = UiPalette.DANGER
	plate.set_border_width_all(3)
	plate.set_corner_radius_all(4)
	plate.content_margin_left = 12.0
	plate.content_margin_right = 12.0
	plate.content_margin_top = 4.0
	plate.content_margin_bottom = 4.0
	stamp.add_theme_stylebox_override("panel", plate)
	var stamp_text := Label.new()
	stamp_text.text = tr("ui.shop.stamp")
	stamp_text.theme_type_variation = &"TitleLabel"
	stamp_text.add_theme_font_size_override("font_size", 22)
	stamp_text.add_theme_color_override("font_color", Color("ff8a9a"))
	stamp.add_child(stamp_text)
	stamp.mouse_filter = MOUSE_FILTER_IGNORE
	stamp_text.mouse_filter = MOUSE_FILTER_IGNORE
	stamp.set_anchors_and_offsets_preset(PRESET_CENTER, PRESET_MODE_MINSIZE)
	stamp.grow_horizontal = Control.GROW_DIRECTION_BOTH
	stamp.grow_vertical = Control.GROW_DIRECTION_BOTH
	stamp.pivot_offset = Vector2(56, 18)
	stamp.rotation = -0.2
	stamp.visible = false
	button.add_child(stamp)
	_tiles[item["id"]] = {"button": button, "quantity": quantity, "name": item_name, "left": left,
			"price": price, "stamp": stamp}
	return button

class_name CatchUpScreen
extends Control
## The catch-up shop (E13-7, #764), "Comptoir des Écailles", opened from the Marché: its stall and
## merchant, the Scales held, and the four packs in two by two (icon, quantity, name, weekly stock as
## marks, price). A tap opens the purchase sheet: target, number of packs, what it changes, one
## "Acheter". Display only: every buy is `Shop.buy`.

signal back_requested

const TILE_HEIGHT := 138
const ICON_SIZE := 48
const COLUMNS := 2
const MARK := Vector2(16, 6)
## Room left under the header for the stall.
const STALL_GAP := 144
const TITLE_SIZE := 20

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _shop: Shop
var _upgrades: Upgrades
var _catalog: MonsterCatalog
var _state: PlayerState
var _stall := ShopStall.new("wisp")
var _scales := CurrencyChip.new()
var _restock := Label.new()
var _grid := GridContainer.new()
var _message := Label.new()
var _back := Button.new()
var _help := Button.new()
var _sheet := PurchaseSheet.new()
var _tiles := {}  # item id -> {button, quantity, name, left, marks, price, plate}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(_stall)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.catch_up.name"
	# The longest shop name holds on one line.
	title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	layout.add_child(title)
	_back.pressed.connect(func() -> void: back_requested.emit())
	_help.text = "?"
	_help.custom_minimum_size = Vector2(48, 48)
	_help.pressed.connect(func() -> void:
		InfoTooltip.show_text(_help, tr("shop.catch_up.name"), tr("ui.shop.help")))
	var gap := Control.new()
	gap.custom_minimum_size.y = STALL_GAP
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(gap)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override("h_separation", 8)
	_grid.add_theme_constant_override("v_separation", 8)
	layout.add_child(_grid)
	_message.theme_type_variation = &"SmallLabel"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_message.hide()
	layout.add_child(_message)
	ScreenTemplate.apply(layout, title, _back)
	# The "?" takes the room kept for it in the header.
	var header := ScreenTemplate.get_header(layout)
	var spacer := header.get_child(header.get_child_count() - 1)
	header.remove_child(spacer)
	spacer.queue_free()
	header.add_child(_help)
	_scales.set_named(true)
	_stall.side.add_child(_scales)
	_restock.theme_type_variation = &"SmallLabel"
	_stall.side.add_child(_restock)
	add_child(_sheet)


## Call once.
func setup(loader: DataLoader) -> void:
	_shop = Shop.load_from(loader)
	_upgrades = Upgrades.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)
	for item in _shop.items():
		_grid.add_child(_build_tile(item))


## Redraws the balance and the tiles for `state`.
func show_state(state: PlayerState) -> void:
	_state = state
	var now: int = clock.call()
	var scales := state.get_currency("scales")
	_scales.show_amount("scales", scales)
	_stall.say(tr("ui.shop.greeting"))
	var seconds := Shop.restock_in(now)
	_restock.text = tr("ui.shop.restock_days") % ceili(seconds / 86400.0) if seconds > 86400 \
			else tr("ui.shop.restock_hours") % ceili(seconds / 3600.0)
	for item in _shop.items():
		var tile: Dictionary = _tiles[item["id"]]
		var left := _shop.left(state, item["id"], now)
		var poor: bool = scales < item["price"]
		var kind := _shop.target_kind(item["id"])
		var no_target := kind != "" and _targets(kind).is_empty()
		tile["left"].text = tr("ui.shop.stock") % [left, item["weekly_limit"]]
		for i in tile["marks"].size():
			tile["marks"][i].color = UiPalette.SECONDARY if i < left else UiPalette.MUTED
		var text := tr("ui.shop.price") % item["price"]
		if left <= 0:
			text = tr("ui.shop.stamp")
		elif poor:
			text = "%s · %s" % [text, tr("ui.shop.missing") % (item["price"] - scales)]
		tile["price"].show_cost(text)
		var open: bool = left > 0 and not poor and not no_target
		tile["price"].add_theme_color_override(&"default_color",
				UiPalette.PRIMARY_TEXT if open else UiPalette.TEXT_DIM)
		tile["plate"].bg_color = UiPalette.PRIMARY if open else UiPalette.BACKGROUND
		tile["button"].disabled = not open


func get_back_button() -> Button:
	return _back


func get_help_button() -> Button:
	return _help


## The purchase sheet.
func get_popup() -> PurchaseSheet:
	return _sheet


func get_stall() -> ShopStall:
	return _stall


func get_balance_chip() -> CurrencyChip:
	return _scales


func get_restock_text() -> String:
	return _restock.text


func get_tile(item_id: String) -> Button:
	return _tiles[item_id]["button"]


## What a tile says: quantity, goods, packs left, price.
func get_tile_text(item_id: String) -> String:
	var tile: Dictionary = _tiles[item_id]
	return "\n".join(PackedStringArray([tile["quantity"].text, tile["name"].text, tile["left"].text,
			tile["price"].get_plain()]))


func is_sold_out(item_id: String) -> bool:
	return _tiles[item_id]["price"].get_plain() == tr("ui.shop.stamp")


func get_message_text() -> String:
	return _message.text


## A tap on a tile: the purchase sheet.
func tap(item_id: String) -> void:
	if _tiles[item_id]["button"].disabled:
		return
	var item := _item(item_id)
	var kind := _shop.target_kind(item_id)
	var targets := []
	for id: String in _targets(kind) if kind != "" else []:
		targets.append(_cell(item, kind, id))
	_sheet.open({"title": tr("shop.kind.%s" % item["kind"]),
			"subtitle": tr("ui.shop.pick_%s" % kind) if kind != "" else "",
			"icon": UiIcons.texture("currency_%s" % item["kind"], 24), "targets": targets,
			"max": func(_target: String) -> int: return _shop.max_packs(_state, item_id, clock.call()),
			"price": item["price"], "currency": "{scales}",
			"currency_name": tr("ui.shop.scales"), "balance": _state.get_currency("scales"),
			"describe": _describe.bind(item),
			"buy": func(target: String, packs: int) -> void: _buy(item_id, target, packs)})


## What `packs` packs of `item` change for `target`.
func _describe(target: String, packs: int, item: Dictionary) -> Dictionary:
	var gain: int = item["amount"] * packs
	var kind := _shop.target_kind(item["id"])
	if kind == "monster":
		var held := _state.get_fragments(target)
		var need := _needed(target)
		var name := tr("monster.%s.name" % target)
		if need == 0:
			return {"name": name, "change": tr("ui.shop.change") % [_number(held), _number(held + gain)]}
		var ready := held + gain >= need
		var change := tr("ui.shop.change_of") % [_number(held), _number(held + gain), _number(need)]
		if ready:
			change += ", " + tr("ui.shop.awakening_ready")
		return {"name": name, "change": change, "ready": ready}
	var before := _state.get_essence(target) if kind == "element" \
			else _state.get_currency(item["kind"])
	return {"name": tr("element.%s.name" % target) if kind == "element" \
			else tr("shop.kind.%s" % item["kind"]),
			"change": tr("ui.shop.change") % [_number(before), _number(before + gain)]}


## Fragments of the next awakening of `monster_id`, 0 at the last star.
func _needed(monster_id: String) -> int:
	var stars: int = _state.get_monster(monster_id)["stars"]
	return 0 if stars >= PlayerState.STARS_MAX else _upgrades.awakening_cost(stars + 1)["fragments"]


func _cell(item: Dictionary, kind: String, id: String) -> Dictionary:
	if kind == "monster":
		var portrait := MonsterPortrait.new()
		portrait.show_monster(id, _catalog.get_def(id).element if _catalog.has(id) else "", true)
		var need := _needed(id)
		var held := _state.get_fragments(id)
		return {"id": id, "art": portrait,
				"caption": "%d/%d" % [held, need] if need > 0 else str(held)}
	var badge := ElementBadge.new()
	badge.element_id = id
	return {"id": id, "art": badge, "caption": _number(_state.get_essence(id))}


func _buy(item_id: String, target: String, packs: int) -> void:
	var errors := _shop.buy(_state, item_id, target, clock.call(), packs)
	_message.text = "" if errors.is_empty() else tr("ui.shop.refused")
	_message.visible = not errors.is_empty()
	show_state(_state)
	if errors.is_empty():
		_stall.say(tr("ui.shop.thanks"))
		AudioDirector.of(self).play_sfx(&"coins")
		var item := _item(item_id)
		Motion.fly(UiIcons.texture("currency_%s" % item["kind"], 24),
				get_tile(item_id).get_global_rect().get_center(), _scales)


func _item(item_id: String) -> Dictionary:
	for item in _shop.items():
		if item["id"] == item_id:
			return item
	return {}


## The ids a pack of that target kind may be given to.
func _targets(kind: String) -> Array:
	return Array(_state.get_monster_ids()) if kind == "monster" else PlayerState.ELEMENTS


static func _number(value: int) -> String:
	return NumberFormat.compact(value)


func _build_tile(item: Dictionary) -> Button:
	var button := Button.new()
	button.theme_type_variation = &"CardButton"
	button.custom_minimum_size = Vector2(168, TILE_HEIGHT)
	button.size_flags_horizontal = SIZE_EXPAND_FILL
	button.pressed.connect(tap.bind(item["id"]))
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 8.0
	box.offset_right = -8.0
	box.offset_top = 8.0
	box.offset_bottom = -8.0
	box.add_theme_constant_override("separation", 6)
	button.add_child(box)
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_theme_constant_override("separation", 8)
	box.add_child(head)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture("currency_%s" % item["kind"], 24)
	PurchaseSheet._picture(icon, ICON_SIZE)
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	head.add_child(icon)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 0)
	head.add_child(texts)
	var quantity := Label.new()
	quantity.theme_type_variation = &"SectionLabel"
	quantity.text = "+%s" % NumberFormat.compact(item["amount"])
	var item_name := Label.new()
	item_name.theme_type_variation = &"SmallLabel"
	item_name.text = tr("shop.kind.%s" % item["kind"])
	for label: Label in [quantity, item_name]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		texts.add_child(label)
	var stock := HBoxContainer.new()
	stock.mouse_filter = MOUSE_FILTER_IGNORE
	stock.add_theme_constant_override("separation", 3)
	box.add_child(stock)
	var marks: Array[ColorRect] = []
	for i in int(item["weekly_limit"]):
		var mark := ColorRect.new()
		mark.custom_minimum_size = MARK
		mark.size_flags_vertical = SIZE_SHRINK_CENTER
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		stock.add_child(mark)
		marks.append(mark)
	var left := Label.new()
	left.theme_type_variation = &"SmallLabel"
	left.size_flags_horizontal = SIZE_EXPAND_FILL
	left.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	left.mouse_filter = MOUSE_FILTER_IGNORE
	stock.add_child(left)
	var plate := StyleBoxFlat.new()
	plate.set_corner_radius_all(8)
	var holder := PanelContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.size_flags_vertical = SIZE_EXPAND_FILL
	holder.add_theme_stylebox_override(&"panel", plate)
	box.add_child(holder)
	var price := CostLabel.new()
	price.mouse_filter = MOUSE_FILTER_IGNORE
	price.size_flags_vertical = SIZE_SHRINK_CENTER
	price.add_theme_constant_override(&"outline_size", 0)
	holder.add_child(price)
	_tiles[item["id"]] = {"button": button, "quantity": quantity, "name": item_name, "left": left,
			"marks": marks, "price": price, "plate": plate}
	return button

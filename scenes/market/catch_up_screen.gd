class_name CatchUpScreen
extends Control
## The catch-up shop (E13-7), opened from the Marché: one card per pack of `shop.csv`, its goods,
## price in Scales, packs left this week and, for a pack that needs one, the monster or element it is
## for. A long press buys (GDD §8: irreversible actions). Display only: every buy is `Shop.buy`.

signal back_requested

const CARD_HEIGHT := 112
const HOLD_SIZE := Vector2(0, 44)

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _shop: Shop
var _state: PlayerState
var _scales := CurrencyChip.new()
var _list := VBoxContainer.new()
var _message := Label.new()
var _back := Button.new()
var _cards := {}  # item id -> {name, left, price, picker, buy}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.catch_up.name"
	layout.add_child(title)
	_back.pressed.connect(func() -> void: back_requested.emit())
	layout.add_child(_scales)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_message.theme_type_variation = &"SmallLabel"
	_message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_message)
	ScreenTemplate.apply(layout, title, _back)


## Call once.
func setup(loader: DataLoader) -> void:
	_shop = Shop.load_from(loader)
	for item in _shop.items():
		_list.add_child(_build_card(item))


## Redraws the balance and the packs for `state`.
func show_state(state: PlayerState) -> void:
	_state = state
	var now: int = clock.call()
	_scales.show_amount("scales", state.get_currency("scales"))
	for item in _shop.items():
		var card: Dictionary = _cards[item["id"]]
		var left := _shop.left(state, item["id"], now)
		card["left"].text = tr("ui.shop.left") % [left, item["weekly_limit"]] if left > 0 \
				else tr("ui.shop.sold_out")
		var picker: OptionButton = card["picker"]
		if picker.visible:
			_fill_picker(picker, _shop.target_kind(item["id"]))
		card["buy"].disabled = left <= 0 or state.get_currency("scales") < item["price"] \
				or (picker.visible and picker.item_count == 0)


func get_back_button() -> Button:
	return _back


func get_buy_button(item_id: String) -> LongPressButton:
	return _cards[item_id]["buy"]


func get_picker(item_id: String) -> OptionButton:
	return _cards[item_id]["picker"]


func get_card_text(item_id: String) -> String:
	var card: Dictionary = _cards[item_id]
	return "\n".join(PackedStringArray([card["name"].text, card["left"].text, card["price"].get_plain()]))


func get_message_text() -> String:
	return _message.text


func _buy(item_id: String) -> void:
	var picker: OptionButton = _cards[item_id]["picker"]
	var target: String = picker.get_item_metadata(picker.selected) if picker.visible \
			and picker.selected >= 0 else ""
	var errors := _shop.buy(_state, item_id, target, clock.call())
	_message.text = tr("ui.shop.done") if errors.is_empty() else tr("ui.shop.refused")
	show_state(_state)


func _fill_picker(picker: OptionButton, kind: String) -> void:
	var keep: String = picker.get_item_metadata(picker.selected) if picker.selected >= 0 else ""
	picker.clear()
	var ids: Array = Array(_state.get_monster_ids()) if kind == "monster" \
			else PlayerState.ELEMENTS
	for id: String in ids:
		picker.add_item(tr("monster.%s.name" % id) if kind == "monster"
				else tr("element.%s.name" % id))
		picker.set_item_metadata(picker.item_count - 1, id)
		if id == keep:
			picker.select(picker.item_count - 1)


func _build_card(item: Dictionary) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 4)
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	var item_name := Label.new()
	item_name.size_flags_horizontal = SIZE_EXPAND_FILL
	item_name.text = tr("shop.item.%s" % item["kind"]) % item["amount"]
	head.add_child(item_name)
	var left := Label.new()
	left.theme_type_variation = &"SmallLabel"
	head.add_child(left)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	box.add_child(row)
	var picker := OptionButton.new()
	picker.size_flags_horizontal = SIZE_EXPAND_FILL
	picker.visible = _shop.target_kind(item["id"]) != ""
	row.add_child(picker)
	var price := CostLabel.new()
	price.size_flags_horizontal = Control.SIZE_SHRINK_END
	price.fit_content = true
	price.custom_minimum_size.x = 56
	price.show_cost(tr("ui.shop.price") % item["price"])
	row.add_child(price)
	var buy := LongPressButton.new()
	buy.text = tr("ui.shop.buy")
	buy.custom_minimum_size = HOLD_SIZE
	buy.long_pressed.connect(_buy.bind(item["id"]))
	buy.tapped.connect(func() -> void: _message.text = tr("ui.monster.hold"))
	box.add_child(buy)
	_cards[item["id"]] = {"name": item_name, "left": left, "price": price, "picker": picker,
			"buy": buy}
	return card

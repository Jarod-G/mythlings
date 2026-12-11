class_name UniqueShopScreen
extends Control
## The unique relics shop (E13-8), opened from the Marché: one card per relic with its effect and
## its price in Mist Shards. A tap asks for a confirmation. Display only: a buy is
## `UniqueRelics.buy`.

signal back_requested

const CARD_HEIGHT := 72

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _relics: UniqueRelics
var _state: PlayerState
var _shards := CurrencyChip.new()
var _list := VBoxContainer.new()
var _message := Label.new()
var _back := Button.new()
var _popup := ShopPopup.new()
var _cards := {}  # id -> {button, price}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.unique_relics.name"
	layout.add_child(title)
	_back.pressed.connect(func() -> void: back_requested.emit())
	layout.add_child(_shards)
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
	add_child(_popup)


## Call once.
func setup(loader: DataLoader) -> void:
	_relics = UniqueRelics.load_from(loader)
	for item in _relics.items():
		_list.add_child(_build_card(item))


## Redraws the balance and the cards for `state`.
func show_state(state: PlayerState) -> void:
	_state = state
	var shards := state.get_currency(UniqueRelics.CURRENCY)
	_shards.show_amount(UniqueRelics.CURRENCY, shards)
	for item in _relics.items():
		var card: Dictionary = _cards[item["id"]]
		var owned: bool = item["id"] in state.get_uniques()
		var poor: bool = shards < item["price"]
		card["price"].show_cost(tr("ui.unique.owned") if owned
				else CostLabel.danger(tr("ui.unique.price") % item["price"], poor))
		card["button"].disabled = owned or poor


func get_back_button() -> Button:
	return _back


func get_popup() -> ShopPopup:
	return _popup


func get_card(id: String) -> Button:
	return _cards[id]["button"]


## Name, effect and price (or that it is owned).
func get_card_text(id: String) -> String:
	return "\n".join(PackedStringArray([tr("relic.%s.name" % id), tr("relic.%s.desc" % id),
			_cards[id]["price"].get_plain()]))


## A tap on a card: the confirmation.
func tap(id: String) -> void:
	if _cards[id]["button"].disabled:
		return
	_popup.open(tr("ui.shop.confirm_title"),
			tr("ui.unique.confirm_body") % [_price(id), tr("relic.%s.name" % id)],
			[{"text": tr("ui.shop.cancel")}, {"text": tr("ui.shop.confirm"), "call": _buy.bind(id)}])


func _buy(id: String) -> void:
	var errors := _relics.buy(_state, id, clock.call())
	_message.text = "" if errors.is_empty() else tr("ui.shop.refused")
	show_state(_state)
	if errors.is_empty():
		_popup.open(tr("ui.shop.done"), tr("ui.unique.bought") % tr("relic.%s.name" % id),
				[{"text": tr("ui.shop.ok")}])


func _price(id: String) -> int:
	for item in _relics.items():
		if item["id"] == id:
			return item["price"]
	return 0


func _build_card(item: Dictionary) -> Button:
	var id: String = item["id"]
	var button := Button.new()
	button.theme_type_variation = &"CardButton"
	button.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	button.mouse_filter = MOUSE_FILTER_PASS
	button.pressed.connect(tap.bind(id))
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	button.add_child(box)
	# A Button does not size to its children: the card grows with them.
	box.minimum_size_changed.connect(func() -> void:
		button.custom_minimum_size.y = maxf(CARD_HEIGHT, box.get_combined_minimum_size().y + 16))
	var heading := Label.new()
	heading.text = "relic.%s.name" % id
	heading.theme_type_variation = &"SectionLabel"
	var effect := Label.new()
	effect.text = "relic.%s.desc" % id
	effect.theme_type_variation = &"SmallLabel"
	effect.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for label: Label in [heading, effect]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(label)
	var price := CostLabel.new()
	price.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(price)
	_cards[id] = {"button": button, "price": price}
	return button

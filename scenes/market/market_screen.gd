class_name MarketScreen
extends Control
## The Marché tab (E11-11): the currencies the shops take, then one card per shop of `shops.csv`.
## A shop that is not built yet is a "Bientôt" card with its teaser; a built one opens its screen.
## Display only.

## The player wants the screen `screen` of a shop.
signal screen_requested(screen: String)

const CARD_HEIGHT := 84

var _shops: ShopList
var _chips := {}  # currency -> CurrencyChip
var _cards := {}  # shop id -> {button, line}
var _chip_row := HBoxContainer.new()
var _list := VBoxContainer.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.nav.shop"
	layout.add_child(title)
	_chip_row.add_theme_constant_override("separation", 8)
	layout.add_child(_chip_row)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	ScreenTemplate.apply(layout, title)


## Call once.
func setup(loader: DataLoader) -> void:
	_shops = ShopList.load_from(loader)
	for currency in _shops.currencies():
		var chip := CurrencyChip.new()
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		_chip_row.add_child(chip)
		_chips[currency] = chip
	for shop in _shops.shops():
		_list.add_child(_build_card(shop))


## Redraws the balances and the cards for `state`.
func show_state(state: PlayerState) -> void:
	for currency: String in _chips:
		_chips[currency].show_amount(currency, state.get_currency(currency))
	for shop in _shops.shops():
		var card: Dictionary = _cards[shop["id"]]
		card["button"].disabled = not shop["open"]
		card["line"].text = tr("shop.%s.teaser" % shop["id"]) if shop["open"] else "%s\n%s" % [
				tr("ui.market.soon"), tr("shop.%s.teaser" % shop["id"])]


func get_card(id: String) -> Button:
	return _cards[id]["button"]


func get_chip(currency: String) -> CurrencyChip:
	return _chips[currency]


## The name and line of a shop card.
func get_card_text(id: String) -> String:
	return "%s\n%s" % [tr("shop.%s.name" % id), _cards[id]["line"].text]


## Every text of the screen, to look for "Bientôt".
func get_text() -> String:
	return "\n".join(PackedStringArray(_cards.keys().map(
			func(id: String) -> String: return get_card_text(id))))


func _build_card(shop: Dictionary) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	var screen: String = shop["screen"]
	button.pressed.connect(func() -> void: screen_requested.emit(screen))
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	button.add_child(box)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.%s.name" % shop["id"]
	title.add_theme_font_size_override("font_size", 22)
	var line := Label.new()
	line.theme_type_variation = &"SmallLabel"
	line.add_theme_color_override("font_color", UiPalette.TEXT)
	for label: Label in [title, line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.clip_text = true
		label.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(label)
	_cards[shop["id"]] = {"button": button, "line": line}
	return button

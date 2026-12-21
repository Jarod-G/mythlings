class_name MarketScreen
extends Control
## The Marché tab (E11-11): the currencies the shops take, then one card per shop of `shops.csv`.
## A shop that is not built yet is a "Bientôt" card with its teaser; a built one opens its screen.
## Display only.

## The player wants the screen `screen` of a shop.
signal screen_requested(screen: String)

const CARD_HEIGHT := 112
## The smallest locked tile: wide enough for its name, taller if the content asks.
const LOCKED_SIZE := Vector2(144, 96)
## Between a locked tile's frame and its content.
const LOCKED_PADDING := 8
const ICON_SIZE := 48
## Title sizes of the open card and of a locked tile; 16 is the smallest the title font reads at.
const OPEN_TITLE_SIZE := 22
const LOCKED_TITLE_SIZE := 16
## The currency whose icon stands for each shop, as a merchant's sign.
const SIGNS := {"catch_up": "scales", "unique_relics": "mist_shards", "season": "scales"}

var _shops: ShopList
var _chips := {}  # currency -> CurrencyChip
var _cards := {}  # shop id -> {button, line}
var _chip_row := HBoxContainer.new()
var _list := VBoxContainer.new()
## The shops not open yet, as small locked tiles under the open ones.
var _locked := HFlowContainer.new()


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
	_locked.alignment = FlowContainer.ALIGNMENT_CENTER
	_locked.add_theme_constant_override("h_separation", 8)
	_locked.add_theme_constant_override("v_separation", 8)
	ScreenTemplate.apply(layout, title)


## Call once.
func setup(loader: DataLoader) -> void:
	_shops = ShopList.load_from(loader)
	for currency in _shops.currencies():
		var chip := CurrencyChip.new()
		chip.set_named(true)
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		_chip_row.add_child(chip)
		_chips[currency] = chip
	for shop in _shops.shops():
		(_list if shop["open"] else _locked).add_child(_build_card(shop))
	_list.add_child(_locked)


## Redraws the balances and the cards for `state`.
func show_state(state: PlayerState) -> void:
	for currency: String in _chips:
		_chips[currency].show_amount(currency, state.get_currency(currency))
	for shop in _shops.shops():
		var card: Dictionary = _cards[shop["id"]]
		card["button"].disabled = not shop["open"]
		card["line"].text = tr("shop.%s.teaser" % shop["id"]) if shop["open"] else tr("ui.market.soon")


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


## A big inviting card for an open shop (its sign, name, one line), a small locked tile for the others.
func _build_card(shop: Dictionary) -> Button:
	var button := Button.new()
	var open: bool = shop["open"]
	button.custom_minimum_size = Vector2(0, CARD_HEIGHT) if open else LOCKED_SIZE
	var screen: String = shop["screen"]
	button.pressed.connect(func() -> void: screen_requested.emit(screen))
	var box: BoxContainer = HBoxContainer.new() if open else VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 10 if open else 0)
	button.add_child(box)
	if not open:
		box.offset_top = LOCKED_PADDING
		box.offset_bottom = -LOCKED_PADDING
		# A Button does not size to its children: the tile grows with them.
		box.minimum_size_changed.connect(func() -> void:
			button.custom_minimum_size.y = maxf(LOCKED_SIZE.y,
					box.get_combined_minimum_size().y + 2 * LOCKED_PADDING))
	var sign := TextureRect.new()
	sign.texture = UiIcons.texture("currency_%s" % SIGNS.get(shop["id"], "scales"), 24)
	sign.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sign.custom_minimum_size = Vector2(ICON_SIZE, ICON_SIZE) if open else Vector2(24, 24)
	sign.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	sign.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	sign.mouse_filter = MOUSE_FILTER_IGNORE
	sign.modulate = Color.WHITE if open else Color(0, 0, 0, 0.55)
	box.add_child(sign)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 2)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_child(texts)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.%s.name" % shop["id"]
	title.add_theme_font_size_override("font_size", OPEN_TITLE_SIZE if open else LOCKED_TITLE_SIZE)
	var line := Label.new()
	line.theme_type_variation = &"SmallLabel"
	line.add_theme_color_override("font_color", UiPalette.TEXT)
	for label: Label in [title, line]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if not open else HORIZONTAL_ALIGNMENT_LEFT
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(label)
	_cards[shop["id"]] = {"button": button, "line": line}
	return button

class_name MarketScreen
extends Control
## The Marché tab (E11-11): the currencies the shops take, then one card per shop of `shops.csv`.
## A shop that is not built yet is a "Bientôt" card with its teaser; a built one opens its screen.
## Display only.

## The player wants the screen `screen` of a shop.
signal screen_requested(screen: String)

const CARD_HEIGHT := 84
## Between a card's frame and its content.
const PADDING := 8
## The merchant at twice their 32 px frame.
const MERCHANT_SIZE := 64
const TITLE_SIZE := 20
## The currency each shop takes.
const SIGNS := {"catch_up": "scales", "unique_relics": "mist_shards", "season": "scales"}
## Who keeps each open stall, in the order of the picture; the others show a lock.
const MERCHANTS := {"catch_up": "res://assets/sprites/home_wisp.png",
		"unique_relics": "res://assets/sprites/home_bat.png"}
const BANNER := "res://assets/sprites/ambiance/market.png"
## Room left under the header for the stalls of the banner.
const STALLS_HEIGHT := 124
## The lanterns of the picture, in its own pixels.
const GLOWS := [{"at": Vector2(30, 26), "radius": 22, "color": Color("feae34")},
		{"at": Vector2(90, 26), "radius": 22, "color": Color("feae34")},
		{"at": Vector2(150, 26), "radius": 22, "color": Color("feae34")}]

var _shops: ShopList
var _chips := {}  # currency -> CurrencyChip
var _cards := {}  # shop id -> {button, line}
var _chip_row := HBoxContainer.new()
var _list := VBoxContainer.new()
var _banner := ScreenBanner.new(BANNER, 0.0, GLOWS)
## shop id -> the TextureRect of its merchant, filled when the screen shows.
var _merchants := {}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(_banner)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.nav.shop"
	layout.add_child(title)
	var stalls := Control.new()
	stalls.custom_minimum_size.y = STALLS_HEIGHT
	stalls.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(stalls)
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
		chip.set_named(true)
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		_chip_row.add_child(chip)
		_chips[currency] = chip
	for shop in _shops.shops():
		_list.add_child(_build_card(shop))


## Redraws the balances and the cards for `state`.
func show_state(state: PlayerState) -> void:
	for currency: String in _chips:
		_chips[currency].show_amount(currency, state.get_currency(currency))
	_load_merchants()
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


func get_banner() -> ScreenBanner:
	return _banner


func _notification(what: int) -> void:
	if what == NOTIFICATION_VISIBILITY_CHANGED:
		_load_merchants()


func _load_merchants() -> void:
	if not is_visible_in_tree():
		return
	for id: String in _merchants:
		if _merchants[id].texture == null:
			_merchants[id].texture = _picture_of(id)


## The first frame of the merchant's strip, or the lock.
func _picture_of(id: String) -> Texture2D:
	if not MERCHANTS.has(id):
		return UiIcons.texture("lock", 24)
	var frame := AtlasTexture.new()
	frame.atlas = load(MERCHANTS[id])
	var side := frame.atlas.get_height()
	frame.region = Rect2(0, 0, side, side)
	return frame


## A card: the merchant (or a lock), the shop's name, one line, its currency.
func _build_card(shop: Dictionary) -> Button:
	var button := Button.new()
	var id: String = shop["id"]
	var open: bool = shop["open"]
	button.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	var screen: String = shop["screen"]
	button.pressed.connect(func() -> void: screen_requested.emit(screen))
	var box := HBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.offset_left = PADDING
	box.offset_right = -PADDING
	box.offset_top = PADDING
	box.offset_bottom = -PADDING
	box.add_theme_constant_override("separation", PADDING)
	button.add_child(box)
	# A Button does not size to its children: the card grows with them.
	box.minimum_size_changed.connect(func() -> void:
		button.custom_minimum_size.y = maxf(CARD_HEIGHT,
				box.get_combined_minimum_size().y + 2 * PADDING))
	var merchant := _picture(MERCHANT_SIZE)
	box.add_child(merchant)
	_merchants[id] = merchant
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override("separation", 2)
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_child(texts)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.%s.name" % id
	title.add_theme_font_size_override("font_size", TITLE_SIZE)
	var line := Label.new()
	line.theme_type_variation = &"SmallLabel"
	line.add_theme_color_override("font_color", UiPalette.TEXT)
	for label: Label in [title, line]:
		label.mouse_filter = MOUSE_FILTER_IGNORE
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(label)
	var sign := _picture(24)
	sign.texture = UiIcons.texture("currency_%s" % SIGNS.get(id, "scales"), 24)
	sign.modulate = Color.WHITE if open else Color(0, 0, 0, 0.55)
	box.add_child(sign)
	_cards[id] = {"button": button, "line": line}
	return button


static func _picture(side: int) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.custom_minimum_size = Vector2(side, side)
	picture.size_flags_vertical = SIZE_SHRINK_CENTER
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	return picture

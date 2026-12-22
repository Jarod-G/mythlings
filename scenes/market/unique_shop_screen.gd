class_name UniqueShopScreen
extends Control
## The unique relics shop (E13-8, #764), opened from the Marché: its stall and merchant, the Mist
## Shards held, and one row per relic (icon, element colour, name, effect, price or "À vous"). A tap
## opens the purchase sheet. Display only: a buy is `UniqueRelics.buy`.

signal back_requested

const ROW_HEIGHT := 80
const ICON := "res://assets/sprites/relics/relic_%s.png"
const ICON_SIZE := 64
## Room left under the header for the stall.
const STALL_GAP := 144
const TITLE_SIZE := 20

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _relics: UniqueRelics
var _state: PlayerState
var _stall := ShopStall.new("bat")
var _shards := CurrencyChip.new()
var _list := VBoxContainer.new()
var _message := Label.new()
var _back := Button.new()
var _sheet := PurchaseSheet.new()
var _cards := {}  # id -> {button, price, plate, icon}


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(_stall)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "shop.unique_relics.name"
	# The longest shop name holds on one line.
	title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	layout.add_child(title)
	_back.pressed.connect(func() -> void: back_requested.emit())
	var gap := Control.new()
	gap.custom_minimum_size.y = STALL_GAP
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(gap)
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
	_message.hide()
	layout.add_child(_message)
	ScreenTemplate.apply(layout, title, _back)
	_shards.set_named(true)
	_stall.side.add_child(_shards)
	var one := Label.new()
	one.theme_type_variation = &"SmallLabel"
	one.text = "ui.shop.one_per_monster"
	_stall.side.add_child(one)
	add_child(_sheet)


## Call once.
func setup(loader: DataLoader) -> void:
	_relics = UniqueRelics.load_from(loader)
	for item in _relics.items():
		_list.add_child(_build_card(item))


## Redraws the balance and the rows for `state`.
func show_state(state: PlayerState) -> void:
	_state = state
	var shards := state.get_currency(UniqueRelics.CURRENCY)
	_shards.show_amount(UniqueRelics.CURRENCY, shards)
	_stall.say(tr("ui.shop.relic_greeting"))
	for item in _relics.items():
		var card: Dictionary = _cards[item["id"]]
		if card["icon"].texture == null and is_visible_in_tree():
			card["icon"].texture = load(ICON % item["id"])
		var owned: bool = item["id"] in state.get_uniques()
		var poor: bool = shards < item["price"]
		card["price"].show_cost(tr("ui.unique.owned") if owned else tr("ui.unique.price") % item["price"])
		card["price"].add_theme_color_override(&"default_color", UiPalette.TEXT if owned
				else UiPalette.TEXT_DIM if poor else UiPalette.PRIMARY_TEXT)
		card["plate"].bg_color = UiPalette.DEEP if owned \
				else UiPalette.BACKGROUND if poor else UiPalette.PRIMARY
		card["button"].disabled = owned or poor


func get_back_button() -> Button:
	return _back


## The purchase sheet.
func get_popup() -> PurchaseSheet:
	return _sheet


func get_stall() -> ShopStall:
	return _stall


func get_card(id: String) -> Button:
	return _cards[id]["button"]


func get_icon(id: String) -> Texture2D:
	return _cards[id]["icon"].texture


## Name, effect and price (or that it is owned).
func get_card_text(id: String) -> String:
	return "\n".join(PackedStringArray([tr("relic.%s.name" % id), tr("relic.%s.desc" % id),
			_cards[id]["price"].get_plain()]))


## A tap on a row: the purchase sheet.
func tap(id: String) -> void:
	if _cards[id]["button"].disabled:
		return
	var price := _price(id)
	_sheet.open({"title": tr("relic.%s.name" % id), "subtitle": "", "icon": load(ICON % id),
			"targets": [], "stepper": false, "price": price, "currency": "{mist_shards}",
			"currency_name": tr("ui.shop.shards"),
			"balance": _state.get_currency(UniqueRelics.CURRENCY),
			"max": func(_target: String) -> int:
				return 1 if _state.get_currency(UniqueRelics.CURRENCY) >= price else 0,
			"describe": func(_target: String, _packs: int) -> Dictionary:
				return {"name": tr("relic.%s.desc" % id), "change": tr("ui.shop.one_per_monster")},
			"buy": func(_target: String, _packs: int) -> void: _buy(id)})


func _buy(id: String) -> void:
	var errors := _relics.buy(_state, id, clock.call())
	_message.text = "" if errors.is_empty() else tr("ui.shop.refused")
	_message.visible = not errors.is_empty()
	show_state(_state)
	if errors.is_empty():
		_stall.say(tr("ui.shop.thanks"))
		AudioDirector.of(self).play_sfx(&"coins")
		Motion.fly(load(ICON % id), get_card(id).get_global_rect().get_center(), _shards)


func _price(id: String) -> int:
	for item in _relics.items():
		if item["id"] == id:
			return item["price"]
	return 0


func _build_card(item: Dictionary) -> Button:
	var id: String = item["id"]
	var button := Button.new()
	button.theme_type_variation = &"CardButton"
	button.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	button.mouse_filter = MOUSE_FILTER_PASS
	button.pressed.connect(tap.bind(id))
	var frame := StyleBoxFlat.new()
	frame.bg_color = UiPalette.PANEL_LIGHT
	frame.border_color = UiPalette.element(item["element"])
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(8)
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		button.add_theme_stylebox_override(state, frame)
	var box := HBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	box.offset_left = 8.0
	box.offset_right = -8.0
	box.offset_top = 8.0
	box.offset_bottom = -8.0
	box.add_theme_constant_override("separation", 8)
	button.add_child(box)
	# A Button does not size to its children: the row grows with them.
	box.minimum_size_changed.connect(func() -> void:
		button.custom_minimum_size.y = maxf(ROW_HEIGHT, box.get_combined_minimum_size().y + 16))
	var icon := TextureRect.new()
	PurchaseSheet._picture(icon, ICON_SIZE)
	icon.size_flags_vertical = SIZE_SHRINK_CENTER
	icon.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(icon)
	var texts := VBoxContainer.new()
	texts.mouse_filter = MOUSE_FILTER_IGNORE
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override("separation", 0)
	box.add_child(texts)
	var heading := Label.new()
	heading.text = "relic.%s.name" % id
	heading.theme_type_variation = &"TitleLabel"
	heading.add_theme_font_size_override(&"font_size", 18)
	var effect := Label.new()
	effect.text = "relic.%s.desc" % id
	effect.theme_type_variation = &"SmallLabel"
	for label: Label in [heading, effect]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = MOUSE_FILTER_IGNORE
		texts.add_child(label)
	var plate := StyleBoxFlat.new()
	plate.set_corner_radius_all(8)
	plate.content_margin_left = 8
	plate.content_margin_right = 8
	var holder := PanelContainer.new()
	holder.mouse_filter = MOUSE_FILTER_IGNORE
	holder.custom_minimum_size = Vector2(72, 44)
	holder.size_flags_vertical = SIZE_SHRINK_CENTER
	holder.add_theme_stylebox_override(&"panel", plate)
	box.add_child(holder)
	var price := CostLabel.new()
	price.mouse_filter = MOUSE_FILTER_IGNORE
	price.size_flags_vertical = SIZE_SHRINK_CENTER
	price.add_theme_constant_override(&"outline_size", 0)
	holder.add_child(price)
	_cards[id] = {"button": button, "price": price, "plate": plate, "icon": icon}
	return button

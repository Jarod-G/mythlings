class_name FishingScreen
extends Control
## Pêche dans la Brume (E17-8): a calm pond, the Conteur with his line, and a gauge. Hold the button
## to charge the line (the marker goes up and down), release in the target zone. What comes up
## rises from the Mist. All rules are the core `Fishing`'s. Display only.

## "Back": to the Événements tab.
signal back_requested

const CURRENCIES: Array[String] = ["gold", "cloth", "mist_thread", "awakening_shards"]
const FISH_SIDE := Vector2(24, 24)
const HINT_HEIGHT := 22.0
const RISE_PIXELS := 40.0
const RISE_SECONDS := 0.7
const HAPTIC_MS := 30

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## The player's id, part of the draw of each fish; given by the owner.
var player_id: Callable = func() -> String: return ""
## Milliseconds, swappable in tests.
var ticks: Callable = func() -> int: return Time.get_ticks_msec()

var _fishing: Fishing
var _state: PlayerState
var _view := {}
var _gauge_zones := {}
var _holding := false
var _started := 0
var _chips := {}  # currency -> CurrencyChip
var _casts := Label.new()
var _level := Label.new()
var _hint := Label.new()
var _back := Button.new()
var _gauge := FishingGauge.new()
var _hold := Button.new()
var _pond := PondScene.new()
var _bubble := PanelContainer.new()
var _fish := HBoxContainer.new()
var _reveal := VBoxContainer.new()
var _reveal_icon := TextureRect.new()
var _reveal_title := Label.new()
var _reveal_name := Label.new()
var _reveal_page := Label.new()
var _rise: Tween


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	_pond.set_anchors_preset(PRESET_FULL_RECT)
	add_child(_pond)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.fishing.title"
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
	# The pond shows between the chips and the panel; the catch bubble floats in it.
	# At the top of the water, above the Conteur's head.
	var water := VBoxContainer.new()
	water.size_flags_vertical = SIZE_EXPAND_FILL
	water.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(water)
	_bubble.theme_type_variation = &"Card"
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	_bubble.custom_minimum_size.x = 240
	_bubble.size_flags_horizontal = SIZE_SHRINK_CENTER
	water.add_child(_bubble)
	_reveal.alignment = BoxContainer.ALIGNMENT_CENTER
	_reveal.add_theme_constant_override(&"separation", 0)
	_reveal.mouse_filter = MOUSE_FILTER_IGNORE
	_bubble.add_child(_reveal)
	_reveal_icon.custom_minimum_size = Vector2(32, 32)
	_reveal_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_reveal_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_reveal_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_reveal.add_child(_reveal_icon)
	for label: Label in [_reveal_title, _reveal_name, _reveal_page]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_reveal.add_child(label)
	_reveal_title.theme_type_variation = &"SectionLabel"
	_reveal_page.theme_type_variation = &"SmallLabel"
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Card"
	layout.add_child(panel)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override(&"separation", 8)
	panel.add_child(controls)
	var casts_line := HBoxContainer.new()
	casts_line.add_theme_constant_override(&"separation", 4)
	controls.add_child(casts_line)
	_casts.theme_type_variation = &"SectionLabel"
	_casts.size_flags_horizontal = SIZE_EXPAND_FILL
	casts_line.add_child(_casts)
	_fish.add_theme_constant_override(&"separation", 4)
	casts_line.add_child(_fish)
	_level.theme_type_variation = &"SmallLabel"
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	controls.add_child(_level)
	controls.add_child(_gauge)
	_hint.theme_type_variation = &"SmallLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Its room is kept even when it says nothing, so the gauge never moves.
	_hint.custom_minimum_size = Vector2(0, HINT_HEIGHT)
	controls.add_child(_hint)
	_hold.custom_minimum_size = Vector2(0, 56)
	_hold.theme_type_variation = &"PrimaryButton"
	_hold.focus_mode = FOCUS_NONE
	_hold.button_down.connect(_on_down)
	_hold.button_up.connect(_on_up)
	controls.add_child(_hold)
	set_process(false)


## Call once.
func setup(loader: DataLoader) -> void:
	_fishing = Fishing.load_from(loader)


func show_state(state: PlayerState) -> void:
	_state = state
	_end_hold()
	_hide_catch()
	_refresh()
	_say(tr("ui.fishing.hold") if _view["casts_left"] > 0 else tr("ui.fishing.no_casts"))


func get_hold_button() -> Button:
	return _hold


func get_gauge() -> FishingGauge:
	return _gauge


func get_level_text() -> String:
	return _level.text


func get_casts_text() -> String:
	return _casts.text


func get_hint_text() -> String:
	return _hint.text


func get_chip(currency: String) -> CurrencyChip:
	return _chips[currency]


func get_back_button() -> Button:
	return _back


func get_pond() -> PondScene:
	return _pond


## The casts still to make, one lit fish each.
func get_lit_fish() -> int:
	return _fish.get_children().filter(
			func(fish: Control) -> bool: return fish.modulate == Color.WHITE).size()


func get_reveal_title() -> String:
	return _reveal_title.text


func get_reveal_name() -> String:
	return _reveal_name.text


func get_reveal_page_text() -> String:
	return _reveal_page.text


func get_reveal_icon() -> Texture2D:
	return _reveal_icon.texture


func is_revealed() -> bool:
	return _reveal.modulate.a > 0.0


func is_holding() -> bool:
	return _holding


## Releases the line after `hold_ms` of holding: the core casts at the gauge position.
func release(hold_ms: int) -> void:
	if _view["casts_left"] <= 0:
		return
	var position := _fishing.position_at(hold_ms)
	_gauge.set_marker(position)
	Input.vibrate_handheld(HAPTIC_MS)
	var result := _fishing.cast(_state, position, clock.call(), player_id.call())
	if not result["errors"].is_empty():
		_say(tr("ui.fishing.refused"))
		return
	_refresh()
	_show_catch(result)


## The hint is not shown while it only repeats the button.
func _say(text: String) -> void:
	_hint.text = text
	_hint.modulate.a = 0.0 if text == _hold.text else 1.0


func _process(_delta: float) -> void:
	if _holding:
		var at := _fishing.position_at(int(ticks.call()) - _started)
		_gauge.set_marker(at)
		_pond.set_tension(at)


func _on_down() -> void:
	if _view.is_empty() or _view["casts_left"] <= 0:
		return
	_holding = true
	_started = ticks.call()
	_hide_catch()
	_say(tr("ui.fishing.holding"))
	set_process(true)


func _on_up() -> void:
	if not _holding:
		return
	var held := int(ticks.call()) - _started
	_end_hold()
	release(held)


func _end_hold() -> void:
	_holding = false
	set_process(false)
	_pond.set_tension(0)


func _hide_catch() -> void:
	_reveal.modulate.a = 0.0
	_bubble.modulate.a = 0.0


func _refresh() -> void:
	var now: int = clock.call()
	_view = _fishing.view(_state, GameDay.of(now))
	var left: int = _view["casts_left"]
	_casts.text = tr("ui.fishing.casts") % [left, _fishing.casts_per_day()]
	_level.text = tr("ui.fishing.level") % _fishing.progress(_state)["level"]
	while _fish.get_child_count() < _fishing.casts_per_day():
		var fish := TextureRect.new()
		fish.texture = UiIcons.texture("mode_fishing", 24)
		fish.custom_minimum_size = FISH_SIDE
		fish.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		fish.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_fish.add_child(fish)
	for i in _fish.get_child_count():
		_fish.get_child(i).modulate = Color.WHITE if i < left else Color(1, 1, 1, 0.25)
	_hold.disabled = left <= 0
	_hold.text = tr("ui.fishing.hold") if left > 0 else tr("ui.fishing.no_casts")
	if left > 0:
		_gauge_zones = _fishing.gauge(_view["day"], _fishing.casts_per_day() - left)
		_gauge.set_zones(_gauge_zones)
	else:
		_gauge.set_zones({})
	_gauge.set_marker(0)
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))


func _show_catch(result: Dictionary) -> void:
	var caught: Dictionary = result["catch"]
	if caught.is_empty():
		_reveal_icon.texture = null
		_reveal_title.text = tr("ui.fishing.miss")
		_reveal_name.text = ""
		_reveal_page.text = ""
		_say("")
		_pond.splash()
	else:
		_reveal_icon.texture = UiIcons.texture("currency_" + caught["currency"], 24)
		_reveal_title.text = tr("ui.fishing.tier_" + result["tier"])
		_reveal_name.text = "%s +%d" % [tr("fishing.%s.name" % caught["id"]), caught["amount"]]
		var news := PackedStringArray()
		if result["new_fish"]:
			news.append(tr("ui.fishing.new_fish"))
		if result["level"] > 0:
			news.append(tr("ui.fishing.level_up") % result["level"])
		if result["page"] != "":
			news.append(tr("ui.fishing.page"))
		_reveal_page.text = "\n".join(news)
		# Once the bubble has its place.
		Motion.sparkle.call_deferred(_reveal_icon)
	_say(tr("ui.fishing.hold") if _view["casts_left"] > 0 else tr("ui.fishing.no_casts"))
	_reveal_icon.visible = _reveal_icon.texture != null
	_reveal_name.visible = _reveal_name.text != ""
	_reveal_page.visible = _reveal_page.text != ""
	_reveal.modulate.a = 1.0
	_bubble.modulate.a = 1.0
	if _rise:
		_rise.kill()
	if Motion.is_reduced():
		return
	# The catch comes up from the Mist.
	_bubble.modulate.a = 0.0
	_bubble.offset_transform_enabled = true
	_bubble.offset_transform_position = Vector2(0, RISE_PIXELS)
	_rise = create_tween().set_parallel()
	_rise.tween_property(_bubble, "modulate:a", 1.0, RISE_SECONDS)
	_rise.tween_property(_bubble, "offset_transform_position", Vector2.ZERO, RISE_SECONDS) \
			.set_ease(Tween.EASE_OUT)

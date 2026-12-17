class_name FishingScreen
extends Control
## Pêche dans la Brume (E17-8): a calm pond, the Conteur with his line, and a gauge. Hold the button
## to charge the line (the marker goes up and down), release in the target zone. What comes up
## rises from the Mist. All rules are the core `Fishing`'s. Display only.

## "Back": to the Événements tab.
signal back_requested

const CURRENCIES: Array[String] = ["gold", "cloth", "mist_thread", "awakening_shards"]
const SPRITE := "res://assets/sprites/storyteller/base_default_south.png"
const POND := Color("1d2c3f")
const RISE_PIXELS := 40.0
const RISE_SECONDS := 0.7
const HAPTIC_MS := 30

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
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
var _hint := Label.new()
var _back := Button.new()
var _gauge := FishingGauge.new()
var _hold := Button.new()
var _conteur := TextureRect.new()
var _reveal := VBoxContainer.new()
var _reveal_icon := TextureRect.new()
var _reveal_title := Label.new()
var _reveal_name := Label.new()
var _reveal_page := Label.new()
var _rise: Tween


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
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
	_casts.theme_type_variation = &"SectionLabel"
	_casts.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(_casts)
	var pond := PanelContainer.new()
	pond.size_flags_vertical = SIZE_EXPAND_FILL
	var style := StyleBoxFlat.new()
	style.bg_color = POND
	style.set_corner_radius_all(8)
	pond.add_theme_stylebox_override(&"panel", style)
	layout.add_child(pond)
	var scene := VBoxContainer.new()
	scene.alignment = BoxContainer.ALIGNMENT_CENTER
	scene.add_theme_constant_override(&"separation", 8)
	pond.add_child(scene)
	_reveal.alignment = BoxContainer.ALIGNMENT_CENTER
	_reveal.mouse_filter = MOUSE_FILTER_IGNORE
	_reveal_icon.custom_minimum_size = Vector2(56, 56)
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
	_reveal.custom_minimum_size = Vector2(0, 112)
	scene.add_child(_reveal)
	_conteur.texture = load(SPRITE)
	_conteur.custom_minimum_size = Vector2(96, 96)
	_conteur.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_conteur.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_conteur.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_conteur.size_flags_horizontal = SIZE_SHRINK_CENTER
	scene.add_child(_conteur)
	var padded := MarginContainer.new()
	for side in ["left", "right"]:
		padded.add_theme_constant_override("margin_" + side, 12)
	padded.add_child(_gauge)
	scene.add_child(padded)
	_hint.theme_type_variation = &"SmallLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 32)
	layout.add_child(_hint)
	_hold.custom_minimum_size = Vector2(0, 56)
	_hold.theme_type_variation = &"PrimaryButton"
	_hold.focus_mode = FOCUS_NONE
	_hold.button_down.connect(_on_down)
	_hold.button_up.connect(_on_up)
	layout.add_child(_hold)
	set_process(false)


## Call once.
func setup(loader: DataLoader) -> void:
	_fishing = Fishing.load_from(loader)


func show_state(state: PlayerState) -> void:
	_state = state
	_end_hold()
	_reveal.modulate.a = 0.0
	_refresh()
	_hint.text = tr("ui.fishing.hold") if _view["casts_left"] > 0 else tr("ui.fishing.no_casts")


func get_hold_button() -> Button:
	return _hold


func get_gauge() -> FishingGauge:
	return _gauge


func get_casts_text() -> String:
	return _casts.text


func get_hint_text() -> String:
	return _hint.text


func get_chip(currency: String) -> CurrencyChip:
	return _chips[currency]


func get_back_button() -> Button:
	return _back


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
	var result := _fishing.cast(_state, position, clock.call())
	if not result["errors"].is_empty():
		_hint.text = tr("ui.fishing.refused")
		return
	_refresh()
	_show_catch(result)


func _process(_delta: float) -> void:
	if _holding:
		_gauge.set_marker(_fishing.position_at(int(ticks.call()) - _started))


func _on_down() -> void:
	if _view.is_empty() or _view["casts_left"] <= 0:
		return
	_holding = true
	_started = ticks.call()
	_reveal.modulate.a = 0.0
	_hint.text = tr("ui.fishing.holding")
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


func _refresh() -> void:
	var now: int = clock.call()
	_view = _fishing.view(_state, GameDay.of(now))
	var left: int = _view["casts_left"]
	_casts.text = tr("ui.fishing.casts") % [left, _fishing.casts_per_day()]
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
		_hint.text = ""
	else:
		_reveal_icon.texture = UiIcons.texture("currency_" + caught["currency"], 24)
		_reveal_title.text = tr("ui.fishing.tier_" + result["tier"])
		_reveal_name.text = "%s +%d" % [tr("fishing.%s.name" % caught["id"]), caught["amount"]]
		_reveal_page.text = tr("ui.fishing.page") if result["page"] != "" else ""
		Motion.sparkle(_reveal_icon)
	_hint.text = tr("ui.fishing.hold") if _view["casts_left"] > 0 else tr("ui.fishing.no_casts")
	_reveal.modulate.a = 1.0
	if _rise:
		_rise.kill()
	if Motion.is_reduced():
		return
	# The catch comes up from the Mist.
	_reveal.modulate.a = 0.0
	_reveal.offset_transform_position = Vector2(0, RISE_PIXELS)
	_rise = create_tween().set_parallel()
	_rise.tween_property(_reveal, "modulate:a", 1.0, RISE_SECONDS)
	_rise.tween_property(_reveal, "offset_transform_position", Vector2.ZERO, RISE_SECONDS) \
			.set_ease(Tween.EASE_OUT)

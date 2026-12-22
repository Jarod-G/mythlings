class_name GardenScreen
extends Control
## The Jardin de Brume (E17-10): plots on a misty terrace. An empty plot opens the seed sheet (cost,
## time, yield), a growing one tells when it is ripe, a ripe one is harvested with a tap. All rules
## are the core `Garden`'s. Display only.

## "Back": to the Événements tab.
signal back_requested

const CURRENCIES: Array[String] = ["gold", "cloth", "mist_thread"]
const COLUMNS := 3
const REFRESH_SECONDS := 1.0

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _garden: Garden
var _state: PlayerState
var _plots: Array[GardenPlot] = []
var _chips := {}  # currency -> CurrencyChip
var _hint := Label.new()
var _back := Button.new()
var _grid := GridContainer.new()
var _fx := Control.new()
var _popup: GamePopup
var _seed_buttons := {}  # seed id -> Button
var _timer := Timer.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.garden.title"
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
	_hint.theme_type_variation = &"SmallLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_hint.custom_minimum_size = Vector2(0, 32)
	layout.add_child(_hint)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var holder := CenterContainer.new()
	holder.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(holder)
	_grid.columns = COLUMNS
	_grid.add_theme_constant_override(&"h_separation", 8)
	_grid.add_theme_constant_override(&"v_separation", 8)
	holder.add_child(_grid)
	_fx.set_anchors_preset(PRESET_FULL_RECT)
	_fx.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_fx)
	_timer.wait_time = REFRESH_SECONDS
	_timer.autostart = true
	_timer.timeout.connect(func() -> void:
		if is_visible_in_tree() and _state and _popup == null:
			_refresh())
	add_child(_timer)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_garden = Garden.load_from(loader)
	for i in _garden.view(PlayerState.new_game(0), 0).size():
		var plot := GardenPlot.new()
		plot.index = i
		plot.pressed.connect(_on_plot.bind(i))
		_grid.add_child(plot)
		_plots.append(plot)


func show_state(state: PlayerState) -> void:
	_state = state
	_close_popup()
	_refresh()


func get_plot(index: int) -> GardenPlot:
	return _plots[index]


func get_plots() -> Array[GardenPlot]:
	return _plots


func get_hint_text() -> String:
	return _hint.text


func get_chip(currency: String) -> CurrencyChip:
	return _chips[currency]


func get_back_button() -> Button:
	return _back


## The seed sheet, null while closed.
func get_sheet() -> GamePopup:
	return _popup


func get_seed_button(seed_id: String) -> Button:
	return _seed_buttons[seed_id]


## "1 h 20", "12 min": the time left, minutes rounded up.
func time_text(seconds: int) -> String:
	var minutes := ceili(seconds / 60.0)
	if minutes >= 60:
		return tr("ui.garden.time_hm") % [minutes / 60, minutes % 60]
	return tr("ui.garden.time_m") % maxi(minutes, 1)


func _refresh() -> void:
	var now: int = clock.call()
	var plots := _garden.view(_state, now)
	var seeds := {}
	for row: Dictionary in _garden.seeds():
		seeds[row["id"]] = row
	for i in plots.size():
		var plot := plots[i]
		var growth := 0.0
		var reward_icon := ""
		var text := ""
		if not plot["unlocked"]:
			text = tr("ui.garden.rank") % plot["rank"]
		elif plot["seed"] == "":
			text = tr("ui.garden.empty")
		else:
			var row: Dictionary = seeds[plot["seed"]]
			var total: int = row["hours"] * Garden.HOUR_SECONDS
			growth = 1.0 - float(plot["ready_in"]) / total
			reward_icon = "currency_" + row["reward_currency"]
			text = tr("ui.garden.ripe") if plot["ready"] else time_text(plot["ready_in"])
		_plots[i].show_plot(plot, growth, reward_icon, text)
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))


func _on_plot(index: int) -> void:
	var now: int = clock.call()
	var plot := _garden.view(_state, now)[index]
	if not plot["unlocked"]:
		_hint.text = tr("ui.garden.locked") % plot["rank"]
	elif plot["seed"] == "":
		_open_sheet(index)
	elif plot["ready"]:
		_harvest(index)
	else:
		_hint.text = tr("ui.garden.growing") % time_text(plot["ready_in"])
		Motion.wiggle(_plots[index])


func _harvest(index: int) -> void:
	var result := _garden.harvest(_state, index, clock.call())
	if not result["errors"].is_empty():
		_hint.text = tr("ui.garden.refused")
		return
	_hint.text = tr("ui.garden.harvested")
	_refresh()
	var plot := _plots[index]
	Motion.sparkle(plot)
	for currency: String in result["rewards"]:
		_float(plot, "currency_" + currency, "+%d" % result["rewards"][currency])


func _open_sheet(index: int) -> void:
	_close_popup()
	_popup = GamePopup.new(GamePopup.Place.BOTTOM)
	_popup.set_title(tr("ui.garden.sheet"))
	_seed_buttons.clear()
	for row: Dictionary in _garden.seeds():
		var affordable: bool = _state.get_currency(row["cost_currency"]) >= row["cost"]
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 64)
		button.disabled = not affordable
		var box := VBoxContainer.new()
		box.set_anchors_preset(PRESET_FULL_RECT)
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(box)
		var name_label := Label.new()
		name_label.text = "%s · %d h" % [tr("garden.%s.name" % row["id"]), row["hours"]]
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_label.mouse_filter = MOUSE_FILTER_IGNORE
		box.add_child(name_label)
		var cost := CostLabel.new()
		cost.mouse_filter = MOUSE_FILTER_IGNORE
		cost.show_cost(tr("ui.garden.seed_line") % [row["cost_currency"], row["cost"],
				row["reward_currency"], row["reward"]], not affordable)
		box.add_child(cost)
		button.pressed.connect(_plant.bind(index, row["id"]))
		_popup.add_content(button)
		_seed_buttons[row["id"]] = button
	_popup.add_button(tr("ui.garden.cancel")).pressed.connect(_close_popup)
	add_child(_popup)


func _plant(index: int, seed_id: String) -> void:
	var errors := _garden.plant(_state, index, seed_id, clock.call())
	_close_popup()
	if not errors.is_empty():
		_hint.text = tr("ui.garden.refused")
		return
	_hint.text = tr("ui.garden.planted")
	_refresh()
	Motion.pop_in(_plots[index].get_picture())


func _close_popup() -> void:
	if _popup:
		_popup.queue_free()
		_popup = null


## An icon and an amount rising from `plot`.
func _float(plot: Control, icon_id: String, text: String) -> void:
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(icon_id, 24)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	line.add_child(icon)
	var label := Label.new()
	label.text = text
	line.add_child(label)
	line.top_level = true
	_fx.add_child(line)
	line.global_position = plot.get_global_rect().get_center() + Vector2(-24, -24)
	if Motion.is_reduced():
		get_tree().create_timer(0.9).timeout.connect(line.queue_free)
		return
	var tween := line.create_tween().set_parallel()
	tween.tween_property(line, "global_position:y", line.global_position.y - 40.0, 0.9) \
			.set_ease(Tween.EASE_OUT)
	tween.tween_property(line, "modulate:a", 0.0, 0.9).set_delay(0.45)
	tween.chain().tween_callback(line.queue_free)

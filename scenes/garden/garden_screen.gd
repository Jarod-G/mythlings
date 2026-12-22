class_name GardenScreen
extends Control
## The Jardin de Brume (E17-10, #718): the five beds of a night garden. An empty plot opens the seed sheet (cost,
## time, yield), a growing one tells when it is ripe, a ripe one is harvested with a tap. All rules
## are the core `Garden`'s. Display only.

## "Back": to the Événements tab.
signal back_requested

const CURRENCIES: Array[String] = ["gold", "cloth", "mist_thread"]
const REFRESH_SECONDS := 1.0
const BACKGROUND := preload("res://assets/sprites/ambiance/garden_bg.png")
const CONTEUR := preload("res://assets/sprites/storyteller/base_default_south.png")
## The picture at 2x.
const WORLD := Vector2(360, 640)
## The five empty beds of the picture.
const BEDS: Array[Vector2] = [Vector2(16, 256), Vector2(128, 256), Vector2(240, 256),
		Vector2(16, 412), Vector2(132, 412)]
## By the watering can.
const CONTEUR_AT := Vector2(252, 394)
const CONTEUR_SIDE := 96.0
const FIREFLIES: Array[Vector2] = [Vector2(34, 196), Vector2(112, 226), Vector2(326, 236),
		Vector2(316, 342), Vector2(60, 366)]
const POP_SECONDS := 0.4

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _garden: Garden
var _state: PlayerState
var _plots: Array[GardenPlot] = []
var _chips := {}  # currency -> CurrencyChip
var _hint := Label.new()
var _back := Button.new()
var _world := Control.new()
var _bubble := PanelContainer.new()
var _reward := TextureRect.new()
var _fx := Control.new()
var _popup: GamePopup
var _seed_buttons := {}  # seed id -> Button
var _timer := Timer.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	clip_contents = true
	add_child(AmbiancePicture.new(BACKGROUND))
	_world.set_anchors_preset(PRESET_CENTER_TOP)
	_world.offset_left = -WORLD.x / 2.0
	_world.offset_right = WORLD.x / 2.0
	_world.offset_bottom = WORLD.y
	_world.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_world)
	var conteur := TextureRect.new()
	conteur.texture = CONTEUR
	conteur.position = CONTEUR_AT
	conteur.size = Vector2.ONE * CONTEUR_SIDE
	conteur.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	conteur.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	conteur.mouse_filter = MOUSE_FILTER_IGNORE
	_world.add_child(conteur)
	_world.add_child(Fireflies.new(FIREFLIES))
	var layout := VBoxContainer.new()
	layout.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.garden.title"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ScreenTemplate.apply(layout, title, _back)
	_back.pressed.connect(func() -> void: back_requested.emit())
	_bubble.add_theme_stylebox_override(&"panel", _parchment())
	_bubble.size_flags_horizontal = SIZE_SHRINK_CENTER
	_bubble.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(_bubble)
	_hint.theme_type_variation = &"SmallLabel"
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# Dark ink on parchment.
	_hint.add_theme_color_override(&"font_color", UiPalette.EDGE)
	_hint.add_theme_constant_override(&"outline_size", 0)
	_hint.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)
	var said := HBoxContainer.new()
	said.alignment = BoxContainer.ALIGNMENT_CENTER
	said.add_theme_constant_override(&"separation", 4)
	_bubble.add_child(said)
	said.add_child(_hint)
	_reward.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_reward.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	said.add_child(_reward)
	var room := Control.new()
	room.size_flags_vertical = SIZE_EXPAND_FILL
	room.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(room)
	var chips := HBoxContainer.new()
	chips.alignment = BoxContainer.ALIGNMENT_CENTER
	chips.add_theme_constant_override(&"separation", 4)
	layout.add_child(chips)
	for currency in CURRENCIES:
		var chip := CurrencyChip.new()
		chips.add_child(chip)
		_chips[currency] = chip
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
		plot.position = BEDS[i]
		plot.pressed.connect(_on_plot.bind(i))
		_world.add_child(plot)
		_plots.append(plot)


func show_state(state: PlayerState) -> void:
	_state = state
	_say("")
	_close_popup()
	_refresh()


func get_plot(index: int) -> GardenPlot:
	return _plots[index]


func get_plots() -> Array[GardenPlot]:
	return _plots


func get_reward_icon() -> Texture2D:
	return _reward.texture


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
		var text := ""
		if not plot["unlocked"]:
			text = tr("ui.garden.rank") % plot["rank"]
		elif plot["seed"] == "":
			text = tr("ui.garden.empty")
		else:
			var row: Dictionary = seeds[plot["seed"]]
			var total: int = row["hours"] * Garden.HOUR_SECONDS
			growth = 1.0 - float(plot["ready_in"]) / total
			text = tr("ui.garden.ripe") if plot["ready"] else time_text(plot["ready_in"])
		_plots[i].show_plot(plot, growth, text)
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))


func _on_plot(index: int) -> void:
	var now: int = clock.call()
	var plot := _garden.view(_state, now)[index]
	if not plot["unlocked"]:
		_say(tr("ui.garden.locked") % plot["rank"])
	elif plot["seed"] == "":
		_open_sheet(index)
	elif plot["ready"]:
		_harvest(index)
	else:
		_say(tr("ui.garden.growing") % time_text(plot["ready_in"]))
		Motion.wiggle(_plots[index])


func _harvest(index: int) -> void:
	var grown := _plots[index].get_picture().texture
	var result := _garden.harvest(_state, index, clock.call())
	if not result["errors"].is_empty():
		_say(tr("ui.garden.refused"))
		return
	_refresh()
	var plot := _plots[index]
	_pop_away(plot, grown)
	Motion.sparkle(plot)
	var amounts := PackedStringArray()
	var icon := ""
	for currency: String in result["rewards"]:
		amounts.append("+%d" % result["rewards"][currency])
		icon = "currency_" + currency
	_say("%s %s" % [tr("ui.garden.harvested"), " ".join(amounts)], icon)
	for currency: String in result["rewards"]:
		if _chips.has(currency):
			Motion.fly(UiIcons.texture("currency_" + currency, 24),
					plot.get_global_rect().get_center(), _chips[currency])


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
		_say(tr("ui.garden.refused"))
		return
	_say(tr("ui.garden.planted"))
	_refresh()
	Motion.pop_in(_plots[index].get_picture())


func _close_popup() -> void:
	if _popup:
		_popup.queue_free()
		_popup = null


## The harvested plant swells and fades where it stood.
func _pop_away(plot: GardenPlot, picture: Texture2D) -> void:
	if picture == null or Motion.is_reduced():
		return
	var ghost := TextureRect.new()
	ghost.texture = picture
	ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ghost.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	ghost.mouse_filter = MOUSE_FILTER_IGNORE
	ghost.size = GardenPlot.PLANT_SIZE
	ghost.pivot_offset = ghost.size / 2.0
	_fx.add_child(ghost)
	ghost.global_position = plot.global_position + GardenPlot.PLANT_AT
	var tween := ghost.create_tween().set_parallel()
	tween.tween_property(ghost, "scale", Vector2.ONE * 1.3, POP_SECONDS).set_ease(Tween.EASE_OUT)
	tween.tween_property(ghost, "modulate:a", 0.0, POP_SECONDS)
	tween.chain().tween_callback(ghost.queue_free)


## `icon_id` shows what was harvested beside the words.
func _say(text: String, icon_id := "") -> void:
	_hint.text = text
	_reward.texture = UiIcons.texture(icon_id, 24) if icon_id != "" else null
	_reward.visible = icon_id != ""
	_bubble.visible = text != ""


static func _parchment() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PARCHMENT
	box.border_color = UiPalette.FRAME
	box.set_border_width_all(3)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(8)
	return box

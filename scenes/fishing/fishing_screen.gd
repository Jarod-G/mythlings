class_name FishingScreen
extends Control
## Pêche dans la Brume (E17-8, #967): tap a shadow to cast, wait for the float to go under, strike,
## tap to pull, and the fish leaps out. The screen keeps the time and the taps; the core `Fishing`
## judges the strike and pays. Display only.

## "Back": to the Événements tab.
signal back_requested

const CURRENCIES: Array[String] = ["gold", "cloth", "mist_thread", "awakening_shards"]
const FISH_SIDE := Vector2(24, 24)
const HAPTIC_MS := 30
const CAST_MS := int(PondScene.CAST_SECONDS * 1000.0)
const LEAP_MS := int(PondScene.LEAP_SECONDS * 1000.0)
## A tap this soon after the catch is shown does not close it.
const SHOW_GUARD_MS := 500

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## The player's id, part of the draw of each fish; given by the owner.
var player_id: Callable = func() -> String: return ""
## Milliseconds, swappable in tests.
var ticks: Callable = func() -> int: return Time.get_ticks_msec()

var _fishing: Fishing
var _state: PlayerState
var _view := {}
var _since := 0  # ticks at the start of the phase
var _bite_at := 0
var _pulls := 0
var _result := {}
var _chips := {}  # currency -> CurrencyChip
var _casts := Label.new()
var _level := Label.new()
var _xp := ProgressBar.new()
var _hint: Label
var _back := Button.new()
var _action := Button.new()
var _open_book := Button.new()
var _pond := PondScene.new()
var _water := VBoxContainer.new()
var _words := VBoxContainer.new()
var _fish := HBoxContainer.new()
var _level_up: Label
var _word: Label
var _name: Label
var _rarity: Label
var _reward: Label
var _page: Label
var _book := FishingBook.new()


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
	var level_card := PanelContainer.new()
	level_card.theme_type_variation = &"Card"
	layout.add_child(level_card)
	var level_box := VBoxContainer.new()
	level_box.add_theme_constant_override(&"separation", 2)
	level_card.add_child(level_box)
	_level.theme_type_variation = &"SmallLabel"
	_level.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	level_box.add_child(_level)
	_xp.theme_type_variation = &"AmberBar"
	_xp.show_percentage = false
	_xp.custom_minimum_size = Vector2(0, 8)
	level_box.add_child(_xp)
	# The pond shows between the level and the panel: a tap there casts, strikes or pulls.
	_water.size_flags_vertical = SIZE_EXPAND_FILL
	_water.gui_input.connect(_on_water_input)
	layout.add_child(_water)
	_level_up = _caption(&"SectionLabel", 24, Color("9ff0a8"), _water)
	# The words sit under the pier of the picture, wherever the screen's height puts it.
	_words.mouse_filter = MOUSE_FILTER_IGNORE
	_pond.resized.connect(_place_words)
	_word = _caption(&"SectionLabel", 24, UiPalette.TEXT)
	_name = _caption(&"SectionLabel", 24, UiPalette.TEXT)
	_rarity = _caption(&"SectionLabel", 0, UiPalette.TEXT)
	_reward = _caption(&"SectionLabel", 0, UiPalette.TEXT)
	_page = _caption(&"SmallLabel", 0, UiPalette.TEXT)
	_hint = _caption(&"SmallLabel", 0, UiPalette.TEXT)
	# No card under the controls: the float stays in sight.
	var casts_line := HBoxContainer.new()
	casts_line.add_theme_constant_override(&"separation", 4)
	layout.add_child(casts_line)
	_casts.theme_type_variation = &"SectionLabel"
	_casts.size_flags_horizontal = SIZE_EXPAND_FILL
	_casts.add_theme_color_override(&"font_outline_color", UiPalette.OUTLINE)
	_casts.add_theme_constant_override(&"outline_size", 6)
	casts_line.add_child(_casts)
	_fish.add_theme_constant_override(&"separation", 4)
	casts_line.add_child(_fish)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override(&"separation", 6)
	layout.add_child(controls)
	_action.custom_minimum_size = Vector2(0, 56)
	_action.size_flags_horizontal = SIZE_EXPAND_FILL
	_action.theme_type_variation = &"PrimaryButton"
	_action.focus_mode = FOCUS_NONE
	# On the way down: the strike is timed, and the pull is a quick tapping.
	_action.button_down.connect(func() -> void: tap())
	controls.add_child(_action)
	_open_book.text = "ui.fishing.book"
	_open_book.custom_minimum_size = Vector2(80, 56)
	_open_book.pressed.connect(func() -> void: _book.show_log(_fishing, _state))
	controls.add_child(_open_book)
	add_child(_words)
	_book.hide()
	add_child(_book)
	set_process(false)


## Call once.
func setup(loader: DataLoader) -> void:
	_fishing = Fishing.load_from(loader)


func show_state(state: PlayerState) -> void:
	_state = state
	_book.hide()
	_pond.set_companion(_companion())
	_rest()


func get_action_button() -> Button:
	return _action


func get_book_button() -> Button:
	return _open_book


func get_book() -> FishingBook:
	return _book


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


## The word said over the water: the tier, or why the fish left.
func get_word() -> String:
	return _word.text


func get_reveal_name() -> String:
	return _name.text


func get_reveal_rarity() -> String:
	return _rarity.text


func get_reveal_reward() -> String:
	return _reward.text


func get_reveal_page_text() -> String:
	return _page.text


func get_level_up_text() -> String:
	return _level_up.text


## A tap on the button, or on the water at `point` (picture points): what it does depends on the
## moment.
func tap(point := Vector2.INF) -> void:
	if _view.is_empty() or _book.visible:
		return
	var now: int = ticks.call()
	match _pond.get_phase():
		PondScene.Phase.IDLE:
			_cast(PondScene.WATER.get_center() if point == Vector2.INF else point)
		PondScene.Phase.NIBBLE, PondScene.Phase.BITE:
			_strike(now - _bite_at)
		PondScene.Phase.PULL:
			_pull()
		PondScene.Phase.SHOW:
			if now - _since >= SHOW_GUARD_MS:
				_rest()


func _process(_delta: float) -> void:
	if not is_visible_in_tree():
		# Left in the middle of a cast: nothing was struck, nothing is spent.
		_rest()
		return
	var now: int = ticks.call()
	match _pond.get_phase():
		PondScene.Phase.CAST:
			if now - _since >= CAST_MS:
				_pond.nibble()
				_say(tr("ui.fishing.wait"), tr("ui.fishing.wait"))
		PondScene.Phase.NIBBLE:
			if now >= _bite_at:
				_pond.bite()
				_say(tr("ui.fishing.strike"), tr("ui.fishing.strike"))
				Input.vibrate_handheld(HAPTIC_MS)
		PondScene.Phase.BITE:
			if now - _bite_at > _fishing.strike_window_ms():
				_strike(now - _bite_at)
		PondScene.Phase.LEAP:
			if now - _since >= LEAP_MS:
				_reveal()


func _on_water_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		tap(_water.global_position + click.position - _pond.global_position - _pond.get_origin())


func _cast(point: Vector2) -> void:
	if _view["casts_left"] <= 0:
		return
	_clear_words()
	_since = ticks.call()
	_bite_at = _since + CAST_MS + _fishing.bite_delay_ms(_view["day"],
			_fishing.casts_per_day() - _view["casts_left"])
	_pond.cast_at(point)
	_say(tr("ui.fishing.wait"), tr("ui.fishing.wait"))
	_open_book.disabled = true
	set_process(true)


## `reaction_ms` after the bite, below 0 when the line was pulled before it.
func _strike(reaction_ms: int) -> void:
	_result = _fishing.cast(_state, reaction_ms, clock.call(), player_id.call())
	if not _result["errors"].is_empty():
		_rest()
		_say(_action.text, tr("ui.fishing.refused"))
		return
	if _result["catch"].is_empty():
		_rest(true)
		_word.text = tr("ui.fishing.too_early" if reaction_ms < 0 else "ui.fishing.gone")
		_word.show()
		return
	_pulls = 0
	_word.text = tr("ui.fishing.tier_" + _result["tier"])
	_word.show()
	_pond.pull(0, _fishing.pull_taps())
	_say(tr("ui.fishing.pull"), tr("ui.fishing.pull"))


func _pull() -> void:
	_pulls += 1
	_pond.pull(_pulls, _fishing.pull_taps())
	if _pulls < _fishing.pull_taps():
		return
	_word.hide()
	if Motion.is_reduced():
		_reveal()
		return
	_since = ticks.call()
	_pond.leap(FishArt.texture(_result["catch"]["id"]), _colour())
	_say("…", "")


func _reveal() -> void:
	var caught: Dictionary = _result["catch"]
	_since = ticks.call()
	_pond.show_catch(FishArt.texture(caught["id"]), _colour())
	_refresh()
	_name.text = "%s !" % tr("fishing.%s.name" % caught["id"])
	_rarity.text = tr("rarity.%s.name" % caught["rarity"])
	if _result["new_fish"]:
		_rarity.text += " · " + tr("ui.fishing.new")
	_reward.text = tr("ui.fishing.reward") % [caught["amount"],
			tr("glossary.%s.title" % caught["currency"]), _result["xp"]]
	_page.text = tr("ui.fishing.page") if _result["page"] != "" else ""
	_level_up.text = tr("ui.fishing.level_up") % _result["level"] if _result["level"] > 0 else ""
	for label: Label in [_name, _rarity]:
		label.add_theme_color_override(&"font_color", _colour())
	for label: Label in [_name, _rarity, _reward, _page, _level_up]:
		label.visible = label.text != ""
	_say(tr("ui.fishing.again"), "")


func _colour() -> Color:
	return FishingBook.COLOURS[_result["catch"]["rarity"]]


## Back to the quiet pond, ready for the next cast.
func _rest(fled := false) -> void:
	set_process(false)
	_pond.rest(fled)
	_clear_words()
	_refresh()
	var left: int = _view["casts_left"]
	_say(tr("ui.fishing.cast") if left > 0 else tr("ui.fishing.no_casts"),
			tr("ui.fishing.hint") if left > 0 else "")
	_action.disabled = left <= 0
	_open_book.disabled = false


func _say(action: String, hint: String) -> void:
	_action.text = action
	_hint.text = hint
	# Not shown while it only repeats the button.
	_hint.visible = hint != "" and hint != action


func _clear_words() -> void:
	for label: Label in [_level_up, _word, _name, _rarity, _reward, _page]:
		label.text = ""
		label.hide()


## The first monster of the team stands by the Conteur.
func _companion() -> Texture2D:
	var team := _state.get_team()
	if team.is_empty():
		return null
	var id: String = team[0]["monster_id"]
	return MonsterSprites.portrait_texture(id, MonsterSprites.SPRITES_DIR, false,
			MonsterSprites.shows_rare(id))


func _refresh() -> void:
	var now: int = clock.call()
	_view = _fishing.view(_state, GameDay.of(now))
	var left: int = _view["casts_left"]
	_casts.text = tr("ui.fishing.casts") % [left, _fishing.casts_per_day()]
	var progress := _fishing.progress(_state)
	_level.text = tr("ui.fishing.level") % progress["level"]
	_xp.max_value = maxi(progress["needed"], 1)
	_xp.value = progress["xp"] if progress["needed"] > 0 else 1
	while _fish.get_child_count() < _fishing.casts_per_day():
		var fish := TextureRect.new()
		fish.texture = UiIcons.texture("mode_fishing", 24)
		fish.custom_minimum_size = FISH_SIDE
		fish.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		fish.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		_fish.add_child(fish)
	for i in _fish.get_child_count():
		_fish.get_child(i).modulate = Color.WHITE if i < left else Color(1, 1, 1, 0.25)
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))


func _place_words() -> void:
	_words.position = Vector2(0, _pond.get_origin().y + PondScene.WORDS_TOP)
	_words.size = Vector2(_pond.size.x, 0)


## A centred line over the water, readable on the picture.
func _caption(variation: StringName, font_size: int, colour: Color,
		parent: Container = _words) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_color_override(&"font_color", colour)
	label.add_theme_color_override(&"font_outline_color", UiPalette.OUTLINE)
	label.add_theme_constant_override(&"outline_size", 6)
	if font_size > 0:
		label.add_theme_font_size_override(&"font_size", font_size)
	parent.add_child(label)
	return label

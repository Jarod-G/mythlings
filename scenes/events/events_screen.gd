class_name EventsScreen
extends Control
## The Événements tab (E11-10): one big card per event of `events.csv` (EventBoard) with its boss on
## a stage, its state, a "!" while an attempt is left and the time before it renews. A locked or not
## yet built one is a "Bientôt" card with its condition or a teaser. A tap asks to open the event's
## screen. Display only.

## The player wants the screen `screen` of an event ("well", "echo" or "titan").
signal screen_requested(screen: String)

const CARD_HEIGHT := 264
const SOON_HEIGHT := 84
## Smaller than the screen title, so that a whole card fits.
const CARD_TITLE_SIZE := 22
const BADGE_SIZE := 24.0
## Seconds between two redraws of the countdowns.
const REFRESH_SECONDS := 20.0

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _board: EventBoard
var _echo: Echo
var _titan: Titan
var _well: Well
var _campaign: Campaign
var _unlocks: UnlockRules
var _elements := {}  # monster id -> element
var _state: PlayerState
var _list := VBoxContainer.new()
var _cards := {}  # event id -> {button, stage, subject, line, countdown, badge}
var _refresh := Timer.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := _label(&"TitleLabel", "ui.nav.events")
	ScreenTemplate.apply(layout, title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	scroll.add_child(_list)
	_refresh.wait_time = REFRESH_SECONDS
	_refresh.autostart = true
	_refresh.timeout.connect(func() -> void:
		if is_visible_in_tree() and _state:
			show_state(_state))
	add_child(_refresh)


## Call once.
func setup(loader: DataLoader) -> void:
	_board = EventBoard.load_from(loader)
	_echo = Echo.load_from(loader)
	_titan = Titan.load_from(loader)
	_well = Well.load_from(loader)
	_campaign = Campaign.load_from(loader)
	_unlocks = UnlockRules.load_from(loader)
	var monsters := loader.load_table("monsters")
	for id: String in monsters:
		_elements[id] = monsters[id]["element"]
	for entry in _board.entries(0, 0, 0):
		_list.add_child(_build_card(entry["id"], entry["screen"]))


## Redraws the cards for `state` at the current time.
func show_state(state: PlayerState) -> void:
	_state = state
	var now: int = clock.call()
	var rank := state.get_storyteller_rank()
	var chapters := _campaign.chapters_done(state)
	for entry in _board.entries(rank, chapters, now):
		var card: Dictionary = _cards[entry["id"]]
		var condition := HomeScreen.lock_text(_unlocks, entry["mode"], rank, chapters) \
				if entry["locked"] else ""
		card["button"].disabled = not entry["open"]
		card["countdown"].visible = entry["reset_in"] > 0
		card["countdown"].text = countdown_text(entry["reset_in"])
		card["badge"].hide()
		if entry["screen"] == "":
			card["line"].text = "%s\n%s" % [tr("ui.events.soon"),
					condition if entry["locked"] else tr("event.%s.teaser" % entry["id"])]
			continue
		var left := _show_event(card, entry["screen"], state, GameDay.of(now), entry["open"])
		if not entry["open"]:
			card["line"].text = "%s · %s" % [tr("ui.events.soon"), condition]
		card["badge"].visible = entry["open"] and left > 0


## Days and hours from a day on, else hours and minutes; minutes are rounded up.
func countdown_text(seconds: int) -> String:
	var minutes := ceili(seconds / 60.0)
	var hours := floori(minutes / 60.0)
	if hours >= 24:
		return tr("ui.events.reset_days") % [floori(hours / 24.0), hours % 24]
	return tr("ui.events.reset_hours") % [hours, minutes % 60]


func get_card(id: String) -> Button:
	return _cards[id]["button"]


func get_stage(id: String) -> BossStage:
	return _cards[id]["stage"]


func has_badge(id: String) -> bool:
	return _cards[id]["badge"].visible


## The state line of a card, to check it stays on it.
func get_line(id: String) -> Label:
	return _cards[id]["line"]


func get_countdown(id: String) -> Label:
	return _cards[id]["countdown"]


## The name of the event, its boss, its state and its countdown.
func get_card_text(id: String) -> String:
	var card: Dictionary = _cards[id]
	var lines := PackedStringArray([tr("event.%s.name" % id)])
	for key: String in ["subject", "line", "countdown"]:
		var label: Label = card[key]
		if label != null and label.visible:
			lines.append(label.text)
	return "\n".join(lines)


## Fills the art, subject and state of a built event; returns the attempts left (0 without tries).
func _show_event(card: Dictionary, screen: String, state: PlayerState, day: String,
		open: bool) -> int:
	var stage: BossStage = card["stage"]
	match screen:
		"well":
			var number := _well.next_floor(state)
			var guardian := _guardian_from(number)
			var element: String = _elements.get(guardian, "")
			stage.show_boss(guardian, element, UiPalette.element(element), not open)
			card["subject"].text = tr("ui.well.guardian") % tr("monster.%s.name" % guardian)
			card["line"].text = tr("ui.well.done") if number == 0 else tr("ui.well.floor") % number
		BossScreen.ECHO:
			var today := _echo.of_day(day)
			var element: String = today["element"]
			stage.show_boss(today["boss_id"], element, UiPalette.element(element), not open)
			card["subject"].text = tr("monster.%s.name" % today["boss_id"])
			var left := _echo.attempts_left(state, day)
			card["line"].text = "%s · %s" % [tr("element.%s.name" % element),
					tr("ui.boss.attempts") % [left, _echo.daily_attempts()]]
			return left
		BossScreen.TITAN:
			var week := _titan.of_day(day)
			stage.show_boss(week["boss_id"], _titan.boss_element(week["boss_id"]),
					BossStage.affix_color(week["affix"]), not open)
			card["subject"].text = tr("monster.%s.name" % week["boss_id"])
			var left := _titan.attempts_left(state, day)
			card["line"].text = "%s · %s" % [tr("affix.%s.name" % week["affix"]),
					tr("ui.boss.attempts") % [left, _titan.attempt_limit()]]
			return left
	return 0


## The Guardian of the first floor from `number` that has one, else of the last one.
func _guardian_from(number: int) -> String:
	var last := ""
	for floor_number in range(1, _well.floor_count() + 1):
		var capture: String = _well.get_floor(floor_number)["capture"]
		if capture == "":
			continue
		last = capture
		if number > 0 and floor_number >= number:
			break
	return last


func _build_card(id: String, screen: String) -> Button:
	var button := Button.new()
	var built := screen != ""
	button.custom_minimum_size = Vector2(0, CARD_HEIGHT if built else SOON_HEIGHT)
	button.pressed.connect(func() -> void: screen_requested.emit(screen))
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.offset_top = 2.0
	box.offset_bottom = -4.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	button.add_child(box)
	var title := _label(&"TitleLabel", "event.%s.name" % id)
	title.add_theme_font_size_override("font_size", CARD_TITLE_SIZE)
	box.add_child(title)
	var card := {"button": button, "stage": null, "subject": null}
	if built:
		card["stage"] = BossStage.new()
		box.add_child(card["stage"])
		card["subject"] = _label(&"", "")
		box.add_child(card["subject"])
	for key: String in ["line", "countdown"]:
		card[key] = _label(&"SmallLabel", "")
		card[key].add_theme_color_override("font_color", UiPalette.TEXT)
		box.add_child(card[key])
	var badge := Badge.new()
	badge.show_alert()
	badge.hide()
	badge.set_anchors_preset(PRESET_TOP_RIGHT)
	badge.offset_left = -BADGE_SIZE - 4.0
	badge.offset_top = 4.0
	button.add_child(badge)
	card["badge"] = badge
	_cards[id] = card
	return button


## A centred line; `key` is translated by the label itself.
func _label(variation: StringName, key: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = key
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

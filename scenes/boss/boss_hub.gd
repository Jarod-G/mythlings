class_name BossHub
extends Control
## The Boss tab (E11-1): two big cards, the Daily Echo and the Titan of the week, each with its
## boss on a stage, its attempts, a "!" while one is left, or its lock. A tap asks to open the
## screen of that boss. Display only.

## The player wants the screen of `boss` (BossScreen.ECHO or TITAN).
signal boss_requested(boss: String)

const CARD_HEIGHT := 240
## Smaller than the screen title, so that a whole card fits.
const CARD_TITLE_SIZE := 22
const MARGIN := 16.0
const BADGE_SIZE := 24.0

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _echo: Echo
var _titan: Titan
var _unlocks: UnlockRules
var _cards := {}  # boss -> Button
var _stages := {}  # boss -> BossStage
var _names := {}  # boss -> Label
var _lines := {}  # boss -> Label
var _badges := {}  # boss -> Badge


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	var layout := VBoxContainer.new()
	layout.set_anchors_preset(PRESET_FULL_RECT)
	layout.offset_left = MARGIN
	layout.offset_right = -MARGIN
	layout.offset_top = 8.0
	layout.add_theme_constant_override("separation", 8)
	add_child(layout)
	var title := _label(&"TitleLabel", "ui.nav.boss")
	layout.add_child(title)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var cards := VBoxContainer.new()
	cards.size_flags_horizontal = SIZE_EXPAND_FILL
	cards.add_theme_constant_override("separation", 8)
	scroll.add_child(cards)
	for boss: String in [BossScreen.ECHO, BossScreen.TITAN]:
		cards.add_child(_build_card(boss))


## Call once.
func setup(loader: DataLoader) -> void:
	_echo = Echo.load_from(loader)
	_titan = Titan.load_from(loader)
	_unlocks = UnlockRules.load_from(loader)


## Redraws both cards for `state` at the current time.
func show_state(state: PlayerState) -> void:
	var day := GameDay.of(clock.call())
	var today := _echo.of_day(day)
	_show_card(state, BossScreen.ECHO, today["boss_id"], today["element"],
			UiPalette.element(today["element"]), _echo.attempts_left(state, day),
			_echo.daily_attempts())
	var week := _titan.of_day(day)
	_show_card(state, BossScreen.TITAN, week["boss_id"], _titan.boss_element(week["boss_id"]),
			BossStage.affix_color(week["affix"]), _titan.attempts_left(state, day),
			_titan.attempt_limit())


func get_card(boss: String) -> Button:
	return _cards[boss]


func get_stage(boss: String) -> BossStage:
	return _stages[boss]


func has_badge(boss: String) -> bool:
	return _badges[boss].visible


## The line under the boss, to check it stays on its card.
func get_line(boss: String) -> Label:
	return _lines[boss]


## The mode, the boss and the line under it.
func get_card_text(boss: String) -> String:
	return "\n".join(PackedStringArray([tr("ui.mode.%s" % boss), _names[boss].text,
			_lines[boss].text]))


func _show_card(state: PlayerState, boss: String, boss_id: String, element: String,
		color: Color, left: int, limit: int) -> void:
	var rank := state.get_storyteller_rank()
	var chapters := Campaign.load_from(DataLoader.new()).chapters_done(state)
	var open := _unlocks.is_unlocked(boss, rank, chapters)
	_cards[boss].disabled = not open
	_stages[boss].show_boss(boss_id, element, color, not open)
	_names[boss].text = tr("monster.%s.name" % boss_id)
	_lines[boss].text = tr("ui.boss.attempts") % [left, limit] if open \
			else HomeScreen.lock_text(_unlocks, boss, rank, chapters)
	_badges[boss].visible = open and left > 0


func _build_card(boss: String) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	card.size_flags_vertical = SIZE_EXPAND_FILL
	card.pressed.connect(func() -> void: boss_requested.emit(boss))
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.offset_top = 4.0
	box.offset_bottom = -8.0
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	var title := _label(&"TitleLabel", "ui.mode.%s" % boss)
	title.add_theme_font_size_override("font_size", CARD_TITLE_SIZE)
	box.add_child(title)
	var stage := BossStage.new()
	box.add_child(stage)
	var boss_name := _label(&"", "")
	box.add_child(boss_name)
	var line := _label(&"SmallLabel", "")
	line.add_theme_color_override("font_color", UiPalette.TEXT)
	box.add_child(line)
	var badge := Badge.new()
	badge.show_alert()
	badge.hide()
	badge.set_anchors_preset(PRESET_TOP_RIGHT)
	badge.offset_left = -BADGE_SIZE - 4.0
	badge.offset_top = 4.0
	card.add_child(badge)
	_cards[boss] = card
	_stages[boss] = stage
	_names[boss] = boss_name
	_lines[boss] = line
	_badges[boss] = badge
	return card


## A centred line; `key` is translated by the label itself.
func _label(variation: StringName, key: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = key
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

class_name LeaderboardScreen
extends Control
## The leaderboards (E6-3): one mode at a time, the top 100 of its current period and the player's
## own rank. Reads through `ScoreService`, which caches; display only.

signal back_requested
## "Modifier" on the player's own popup.
signal edit_requested

const MODES: Array[String] = ["well", "echo", "titan_free", "titan_balanced"]
const RANK_WIDTH := 40.0
const ROW_HEIGHT := 48
## A press that moved further than this was a scroll.
const TAP_SLOP := 10.0

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Null when the game has no server.
var service: ScoreService
## Null when the game has no server: rows then open nothing.
var profiles: PublicProfiles

var _mode := ""
## Answers of an earlier request are ignored.
var _request := 0
var _buttons := {}  # mode -> Button
var _popup := PlayerPopup.new()
## `ArenaSession.standing_of`, for the popup; no grade without it.
var grades: Callable
## The player the popup is about.
var _opened := ""
## Where the row being pressed was touched.
var _pressed_at := Vector2.INF
## Player ids of the rows shown, in order.
var _row_players: Array[Dictionary] = []

@onready var _title: Label = %Title
@onready var _modes: GridContainer = %Modes
@onready var _status: Label = %Status
@onready var _rows: VBoxContainer = %Rows
@onready var _scroll: ScrollContainer = %Scroll
@onready var _mine: Label = %Mine
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_title.text = tr("ui.leaderboard.title")
	_back_button.pressed.connect(func() -> void: back_requested.emit())
	ScreenTemplate.apply(_title.get_parent(), _title, _back_button)
	var group := ButtonGroup.new()
	for mode in MODES:
		var button := Button.new()
		button.text = tr("ui.leaderboard.%s" % mode)
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 48)
		button.pressed.connect(show_mode.bind(mode))
		_modes.add_child(button)
		_buttons[mode] = button
	add_child(_popup)
	_popup.edit_requested.connect(func() -> void: edit_requested.emit())


## The period of a mode at `now` (C4 §1).
static func period_of(mode: String, now: int) -> String:
	if mode == "well":
		return "all"
	var day := GameDay.of(now)
	return day if mode == "echo" else Titan.week_of(day)


## Shows `mode`, as soon as the cache or the server answers.
func show_mode(mode: String) -> void:
	_mode = mode
	_popup.hide()
	_request += 1
	var request := _request
	for other: String in _buttons:
		_buttons[other].set_pressed_no_signal(other == mode)
		_buttons[other].theme_type_variation = &"SelectedButton" if other == mode else &""
	_clear()
	if service == null:
		_status.text = tr("ui.leaderboard.unavailable")
		return
	_status.text = tr("ui.leaderboard.loading")
	var period := period_of(mode, clock.call())
	# My rank first: it signs in if needed, and its row is then recognised in the top.
	var mine: Dictionary = await service.fetch_my_rank(mode, period)
	if request != _request:
		return
	var top: Dictionary = await service.fetch_top(mode, period)
	if request != _request:
		return
	_show_top(top, mine)
	_show_mine(mine)


func get_mode() -> String:
	return _mode


func get_mode_button(mode: String) -> Button:
	return _buttons[mode]


func get_back_button() -> Button:
	return _back_button


func get_status_text() -> String:
	return _status.text


func get_mine_text() -> String:
	return _mine.text


## The text of each row of the top, in order.
func get_row_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for row in _rows.get_children():
		var labels := row.find_children("*", "Label", true, false)
		texts.append(" ".join(labels.map(func(label: Label) -> String: return label.text)))
	return texts


func get_player_popup() -> PlayerPopup:
	return _popup


## Opens the profile of the row `index` of the top.
func open_player(index: int) -> void:
	if profiles == null:
		return
	var row := _row_players[index]
	_popup.show_loading(row["name"], row["own"])
	_opened = row["id"]
	var request := _request
	var profile: Dictionary = await profiles.fetch(row["id"])
	# Closed, or another mode meanwhile: nothing to fill.
	if request == _request and _popup.visible:
		_popup.show_profile(profile)
		if grades.is_valid() and profile["ok"]:
			var standing: Dictionary = await grades.call(row["id"])
			if request == _request and _opened == row["id"] and _popup.visible:
				_popup.show_grade(standing)


func _on_row_input(event: InputEvent, index: int) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_pressed_at = button.global_position
	elif button.global_position.distance_to(_pressed_at) <= TAP_SLOP:
		open_player(index)


func _clear() -> void:
	_row_players.clear()
	for row in _rows.get_children():
		_rows.remove_child(row)
		row.queue_free()
	_scroll.scroll_vertical = 0
	_mine.text = ""


func _show_top(top: Dictionary, mine: Dictionary) -> void:
	if not top["ok"]:
		_status.text = tr("ui.leaderboard.unavailable")
		return
	var lines := PackedStringArray()
	if top["offline"]:
		lines.append(tr("ui.leaderboard.offline"))
	if top["from_cache"]:
		lines.append(_age(top["cached_at"]))
	if top["rows"].is_empty():
		lines.append(tr("ui.leaderboard.empty"))
	_status.text = " · ".join(lines)
	var own: String = mine["row"].get("player_id", "") if mine["row"] != null else ""
	for row: Dictionary in top["rows"]:
		_add_row(row, row.get("player_id", "") == own)


func _show_mine(mine: Dictionary) -> void:
	if not mine["ok"]:
		return
	var row: Variant = mine["row"]
	if row == null:
		_mine.text = tr("ui.leaderboard.unranked")
		return
	_mine.text = tr("ui.leaderboard.mine") % [row["rank"], row["total"], _score(row["score"])]


func _add_row(row: Dictionary, own: bool) -> void:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	line.custom_minimum_size.y = ROW_HEIGHT
	# PASS: a drag still scrolls the list.
	line.mouse_filter = MOUSE_FILTER_PASS
	line.gui_input.connect(_on_row_input.bind(_row_players.size()))
	_rows.add_child(line)
	var rank := _label(str(row["rank"]), own)
	rank.custom_minimum_size = Vector2(RANK_WIDTH, 0)
	line.add_child(rank)
	var names := VBoxContainer.new()
	names.size_flags_horizontal = SIZE_EXPAND_FILL
	names.add_theme_constant_override("separation", 0)
	line.add_child(names)
	var pseudo: Variant = row.get("pseudo")
	var player := _label(tr("ui.leaderboard.anonymous") if pseudo == null else str(pseudo), own)
	_row_players.append({"id": str(row.get("player_id", "")), "name": player.text, "own": own})
	# A name is the player's own text: never translated, cut if too long.
	player.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	player.clip_text = true
	player.add_to_group(ReportCapture.PRIVATE_GROUP)
	names.add_child(player)
	var under := HBoxContainer.new()
	under.add_theme_constant_override("separation", 6)
	names.add_child(under)
	var worn: Variant = row.get("title_id")
	if worn is String and TitleTag.is_known(worn):
		var title := _label("", false)
		title.theme_type_variation = &"SmallLabel"
		title.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
		TitleTag.apply(title, worn)
		under.add_child(title)
	var power := _label(tr("ui.leaderboard.power")
			% NumberFormat.compact(row["team_power"]), false)
	power.theme_type_variation = &"SmallLabel"
	under.add_child(power)
	line.add_child(_label(_score(row["score"]), own))


func _label(text: String, own: bool) -> Label:
	var label := Label.new()
	label.text = text
	if own:
		label.add_theme_color_override("font_color", UiPalette.GOLD)
	return label


func _score(score: int) -> String:
	return tr("ui.well.floor") % score if _mode == "well" else NumberFormat.compact(score)


@warning_ignore_start("integer_division")
## How old a cached leaderboard is. Whole minutes and hours: integer divisions are meant.
func _age(cached_at: int) -> String:
	var minutes := maxi(clock.call() - cached_at, 0) / 60
	if minutes < 1:
		return tr("ui.leaderboard.just_now")
	if minutes < 60:
		return tr("ui.leaderboard.minutes_ago") % minutes
	return tr("ui.leaderboard.hours_ago") % (minutes / 60)

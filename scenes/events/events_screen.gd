class_name EventsScreen
extends Control
## The Événements tab (E11-10, E17-1): three tabs (Jour, Semaine, Mois), each with its reset line
## and one `EventCard` per event of `events.csv`, sorted by EventBoard: playable, waiting, done,
## then not built and locked. A tap asks to open the event's screen. Display only.

## The player wants the screen `screen` of an event ("well", "echo", "titan", "mine", "garden", "fishing" or
## "challenge").
signal screen_requested(screen: String)
## The hunt card asks for this campaign level.
signal level_requested(level_id: String)
## A card locked by the Storyteller Rank was tapped (#937).
signal rank_requested(rank: int)

const TAB_HEIGHT := 48
const BANNER := "res://assets/sprites/ambiance/gate.png"
## Room left under the header for the gate of the banner.
const GATE_HEIGHT := 120
## The portal and the two lanterns of the picture, in its own pixels.
const GLOWS := [{"at": Vector2(90, 58), "radius": 30, "color": Color("f6757a")},
		{"at": Vector2(48, 40), "radius": 18, "color": Color("feae34")},
		{"at": Vector2(132, 40), "radius": 18, "color": Color("feae34")}]
## Seconds between two redraws of the countdowns.
const REFRESH_SECONDS := 20.0

## What the Arena card says, from the server's answer; "" before one.
var arena_line := ""
## The player's Arena grade, shown as the card's emblem; "" before the server's answer.
var arena_grade := ""
## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _board: EventBoard
var _unlocks: UnlockRules
var _campaign: Campaign
var _state: PlayerState
var _tabs := {}  # period -> Button
var _reset := Label.new()
var _list := VBoxContainer.new()
var _cards := {}  # event id -> EventCard
var _periods := {}  # event id -> period
var _tab := ""
## The level the hunt card leads to.
var _hunt_level := ""
var _refresh := Timer.new()
var _banner := ScreenBanner.new(BANNER, 0.0, GLOWS)


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	add_child(_banner)
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.nav.events"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ScreenTemplate.apply(layout, title)
	var gate := Control.new()
	gate.custom_minimum_size.y = GATE_HEIGHT
	gate.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(gate)
	var bar := HBoxContainer.new()
	layout.add_child(bar)
	var group := ButtonGroup.new()
	for period in EventBoard.PERIODS:
		var button := Button.new()
		button.toggle_mode = true
		# The open tab is amber, like the navigation bar.
		button.theme_type_variation = &"NavButton"
		button.button_group = group
		button.focus_mode = FOCUS_NONE
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, TAB_HEIGHT)
		button.pressed.connect(show_tab.bind(period))
		bar.add_child(button)
		_tabs[period] = button
	_reset.theme_type_variation = &"SmallLabel"
	_reset.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	layout.add_child(_reset)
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


func _on_card_input(event: InputEvent, card: EventCard, mode: String) -> void:
	var click := event as InputEventMouseButton
	if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT \
			and card.is_marked_locked() and _unlocks.required_chapter(mode) <= 0:
		rank_requested.emit(_unlocks.required_rank(mode))


## Call once.
func setup(loader: DataLoader) -> void:
	_board = EventBoard.load_from(loader)
	_unlocks = UnlockRules.load_from(loader)
	_campaign = Campaign.load_from(loader)
	for entry in _board.entries(0, 0, 0):
		var card := EventCard.new()
		if entry["screen"] == "rare_hunt":
			card.pressed.connect(func() -> void: level_requested.emit(_hunt_level))
		else:
			card.pressed.connect(screen_requested.emit.bind(entry["screen"]))
		# A disabled card still hears the tap.
		card.gui_input.connect(_on_card_input.bind(card, entry["unlock"]))
		_list.add_child(card)
		_cards[entry["id"]] = card
		_periods[entry["id"]] = entry["period"]


## Redraws the cards for `state` at the current time. The first time, opens the first tab with
## something waiting.
func show_state(state: PlayerState) -> void:
	_state = state
	var now: int = clock.call()
	var states := _board.states(state, now)
	var rank := state.get_storyteller_rank()
	var chapters := _campaign.chapters_done(state)
	for i in states.size():
		var entry := states[i]
		var card: EventCard = _cards[entry["id"]]
		_list.move_child(card, i)
		card.show_event(_info(entry, rank, chapters))
	for period: String in _tabs:
		var count := EventBoard.alerts(states, period)
		var text := tr("ui.events.tab_%s" % period)
		_tabs[period].text = "%s %d" % [text, count] if count > 0 else text
	if _tab == "":
		_tab = EventBoard.PERIODS[0]
		for period in EventBoard.PERIODS:
			if EventBoard.alerts(states, period) > 0:
				_tab = period
				break
	show_tab(_tab)


## Shows the events of `period` ("daily", "weekly" or "monthly").
func show_tab(period: String) -> void:
	_tab = period
	for other: String in _tabs:
		_tabs[other].set_pressed_no_signal(other == period)
	for id: String in _cards:
		_cards[id].visible = _periods[id] == period
	if _state:
		_reset.text = reset_text(period, _board.period_reset_in(period, clock.call()))


## The reset line of a tab, `seconds` before it starts over; minutes are rounded up.
func reset_text(period: String, seconds: int) -> String:
	var minutes := ceili(seconds / 60.0)
	var hours := floori(minutes / 60.0)
	var days := floori(hours / 24.0)
	match period:
		"daily":
			return tr("ui.events.reset_daily") % [hours, minutes % 60]
		"weekly":
			return tr("ui.events.reset_weekly") % [days, hours % 24]
	var left := ceili(seconds / 86400.0)
	return tr("ui.events.reset_monthly_one" if left == 1 else "ui.events.reset_monthly") % left


## "1 h 20", "12 min": the time left, minutes rounded up.
func time_text(seconds: int) -> String:
	var minutes := ceili(seconds / 60.0)
	if minutes >= 60:
		return tr("ui.garden.time_hm") % [minutes / 60, minutes % 60]
	return tr("ui.garden.time_m") % maxi(minutes, 1)


func get_banner() -> ScreenBanner:
	return _banner


func get_tab() -> String:
	return _tab


func get_tab_button(period: String) -> Button:
	return _tabs[period]


func get_reset_line() -> String:
	return _reset.text


func get_card(id: String) -> EventCard:
	return _cards[id]


## The ids of the cards of the shown tab, top first.
func get_shown_ids() -> Array:
	var ids := []
	for card in _list.get_children():
		if card.visible:
			ids.append(_cards.find_key(card))
	return ids


func get_card_text(id: String) -> String:
	return _cards[id].get_info_text()


func has_badge(id: String) -> bool:
	return _cards[id].has_alert()


func _info(entry: Dictionary, rank: int, chapters: int) -> Dictionary:
	var id: String = entry["id"]
	var info := entry.duplicate()
	info["title"] = tr("event.%s.name" % id)
	info["subject"] = ""
	info["line"] = ""
	match entry["screen"]:
		"rare_hunt":
			_hunt_level = entry["level_id"]
			info["rare"] = true
			info["disabled"] = _hunt_level == ""
			info["subject"] = tr("monster.%s.name" % entry["boss_id"])
			var minutes := ceili(entry["reset_in"] / 60.0)
			if entry["status"] == "done":
				info["line"] = tr("ui.events.hunt_done")
			elif _hunt_level == "":
				info["line"] = tr("ui.events.hunt_region") % tr(entry["region"])
			else:
				info["line"] = "%s\n%s · %s" % [
						tr("ui.events.hunt_chance") % roundi(entry["rare_chance"] * 100.0),
						tr("ui.events.hunt_left") % [minutes / 1440, minutes / 60 % 24],
						tr("ui.events.hunt_go")]
		"arena":
			info["grade"] = arena_grade
			info["line"] = arena_line if arena_line != "" else tr("ui.events.arena")
		"challenge":
			info["line"] = tr("ui.challenge.done") % entry["best_turns"] if entry["status"] == "done" \
					else tr("ui.challenge.not_tried")
		"race":
			info["subject"] = tr("race.%s.name" % entry["affix"])
			var place: String = tr("ui.race.first") if entry["placing"] == 1 \
					else tr("ui.race.nth") % entry["placing"]
			info["line"] = tr("ui.events.race_done") % place if entry["status"] == "done" \
					else tr("ui.events.race_ready")
		"lost_echoes":
			info["subject"] = tr("lost_echoes.%s.name" % entry["affix"])
			info["line"] = tr("ui.lost_echoes.done") if entry["status"] == "done" \
					else tr("ui.events.floor") % [entry["progress"] + 1, entry["total"]]
		"well":
			info["subject"] = tr("ui.well.guardian") % tr("monster.%s.name" % entry["boss_id"])
			info["line"] = tr("ui.well.done") if entry["status"] == "done" \
					else tr("ui.events.floor") % [entry["progress"] + 1, entry["total"]]
		"echo", "titan":
			info["subject"] = tr("monster.%s.name" % entry["boss_id"])
			if entry["affix"] != "":
				info["subject"] += " · " + tr("affix.%s.name" % entry["affix"])
			var weak := Array(Grimoire.weak_against(entry["element"])).map(
					func(element: String) -> String: return tr("element.%s.name" % element))
			info["line"] = "%s · %s" % [tr("ui.boss.attempts") % [entry["attempts_left"],
					entry["attempts_max"]], tr("ui.events.weak") % ", ".join(PackedStringArray(weak))]
		"fishing":
			info["subject"] = tr("ui.events.fishing_casts") % [entry["attempts_left"],
					entry["attempts_max"]]
			info["line"] = tr("ui.events.fishing_done") if entry["status"] == "done" else ""
		"garden":
			if entry["plots_ready"] > 0:
				info["subject"] = tr("ui.events.garden_ready")
			elif entry["plots_growing"] > 0:
				info["subject"] = tr("ui.events.garden_growing") % time_text(entry["ready_in"])
			else:
				info["subject"] = tr("ui.events.garden_empty")
		"mine":
			info["subject"] = tr("ui.events.mine_picks") % [entry["picks"], entry["picks_max"]]
			info["line"] = tr("ui.events.mine_done") if entry["status"] == "done" 					else tr("ui.events.mine_row") % [entry["row"], entry["rows"]]
		_:
			info["line"] = "%s · %s" % [tr("ui.events.soon"), tr("event.%s.teaser" % id)]
	if entry["locked"]:
		info["line"] = HomeScreen.lock_text(_unlocks, entry["unlock"], rank, chapters)
	return info

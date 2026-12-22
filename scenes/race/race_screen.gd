class_name RaceScreen
extends Control
## "La Course des Mythlings" (E17-14): pick a monster, see the five rivals of the day and the
## chances of a placing, bet gold, then watch the race (skippable). One race a day. All rules are the
## core `Race`'s. Display only.

## "Back": to the Événements tab.
signal back_requested

const BET_STEP := 10
## The lanes in the 360x640 picture.
const TRACK_AT := Vector2(0, 156)
## The crowd still hops a moment after the arrival.
const ARRIVAL_CHEER := 1.5

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _rules: Race
var _catalog: MonsterCatalog
var _state: PlayerState
var _view := {}
## A race being watched: its winnings are heard once, at the arrival.
var _watched := false
var _picked := ""
var _back := Button.new()
var _gold := CurrencyChip.new()
var _course := Label.new()
var _scenery := RaceScenery.new()
var _track := RaceTrack.new()
var _monster := Button.new()
var _chances := Label.new()
var _bet_label := Label.new()
var _bet := HSlider.new()
var _launch := Button.new()
var _skip := Button.new()
var _picker := PanelContainer.new()
var _picker_list := VBoxContainer.new()


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	clip_contents = true
	add_child(_scenery)
	_scenery.add_child(_track)
	_track.finished.connect(_show_result)
	_track.moved.connect(_show_place)
	_scenery.resized.connect(_place_track)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override(&"separation", 4)
	layout.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.race.title"
	title.add_theme_font_size_override("font_size", 22)
	ScreenTemplate.apply(layout, title, _back)
	_back.pressed.connect(func() -> void: back_requested.emit())
	# Course and gold share a row over the crowd, clear of the top lane's runner.
	var top := HBoxContainer.new()
	layout.add_child(top)
	_course.theme_type_variation = &"SmallLabel"
	_course.size_flags_horizontal = SIZE_EXPAND_FILL
	for label: Label in [_course, _chances, _bet_label]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_chances.theme_type_variation = &"SmallLabel"
	_bet_label.theme_type_variation = &"SmallLabel"
	var backing := PanelContainer.new()
	backing.size_flags_horizontal = SIZE_EXPAND_FILL
	var dim := StyleBoxFlat.new()
	dim.bg_color = Color(UiPalette.PANEL, 0.9)
	dim.set_corner_radius_all(8)
	dim.set_content_margin_all(4)
	backing.add_theme_stylebox_override(&"panel", dim)
	backing.add_child(_course)
	top.add_child(backing)
	top.add_child(_gold)
	var filler := Control.new()
	filler.size_flags_vertical = SIZE_EXPAND_FILL
	filler.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(filler)
	var panel := PanelContainer.new()
	panel.theme_type_variation = &"Card"
	layout.add_child(panel)
	var controls := VBoxContainer.new()
	controls.add_theme_constant_override(&"separation", 2)
	panel.add_child(controls)
	controls.add_child(_chances)
	controls.add_child(_bet_label)
	_bet.step = BET_STEP
	_bet.custom_minimum_size = Vector2(0, 32)
	_bet.value_changed.connect(func(_value: float) -> void: _show_bet())
	controls.add_child(_bet)
	# The runner and the start share a row: the bottom lane stays clear of the panel.
	var actions := HBoxContainer.new()
	controls.add_child(actions)
	_monster.custom_minimum_size = Vector2(0, 48)
	_monster.size_flags_horizontal = SIZE_EXPAND_FILL
	_monster.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_monster.add_theme_font_size_override(&"font_size", 13)
	_monster.pressed.connect(open_picker)
	actions.add_child(_monster)
	_launch.text = "ui.race.start"
	_launch.theme_type_variation = &"PrimaryButton"
	_launch.custom_minimum_size = Vector2(160, 48)
	_launch.pressed.connect(launch)
	actions.add_child(_launch)
	_skip.text = "ui.race.skip"
	_skip.custom_minimum_size = Vector2(0, 48)
	_skip.pressed.connect(_track.finish)
	controls.add_child(_skip)
	_build_picker()


## Call once.
func setup(loader: DataLoader) -> void:
	_rules = Race.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)


func show_state(state: PlayerState) -> void:
	_refresh(state, false)


## `racing`: the race is about to be watched, so neither the result nor the winnings show yet.
func _refresh(state: PlayerState, racing: bool) -> void:
	_state = state
	_picker.hide()
	_view = _rules.view(state, GameDay.of(clock.call()))
	var entry: Variant = _view["entry"]
	if entry != null:
		_picked = entry["monster_id"]
	elif not state.owns(_picked):
		var ids := _by_score()
		_picked = "" if ids.is_empty() else ids[0]
	var course: Dictionary = _rules.of_day(_view["day"])["course"]
	_course.text = "%s · %s +%d · %s +%d" % [tr(course["name_key"]),
			tr("element.%s.name" % course["element"]), course["element_bonus"],
			tr("role.%s.name" % course["role"]), course["role_bonus"]]
	var waiting: bool = entry == null
	if waiting or not racing:
		_gold.show_amount(Race.CURRENCY, state.get_currency(Race.CURRENCY))
	for control: Control in [_monster, _chances, _bet, _launch]:
		control.visible = waiting and _picked != ""
	_bet_label.visible = _picked != ""
	_skip.hide()
	_scenery.show_element(course["element"])
	_scenery.cheer(0.0)
	_show_runners()
	if not waiting:
		if not racing:
			_track.finish()
			_show_result()
			return
		var won := _rules.payout(entry["bet"], _view["placing"])
		_gold.show_amount(Race.CURRENCY, state.get_currency(Race.CURRENCY) - won)
		_bet_label.hide()
		_skip.show()
		_watched = true
		_bet_label.show()
		_scenery.cheer(INF)
		_track.start()
		return
	if _picked == "":
		return
	_monster.text = tr("ui.race.runner") % [tr("monster.%s.name" % _picked),
			_rules.score_of(_picked, _view["day"])]
	var chances := _rules.chances_of(_picked, _view["day"])
	_chances.text = tr("ui.race.chances") % [_percent(chances[0]), _percent(chances[1]),
			_percent(chances[2])]
	_bet.max_value = floori(mini(_rules.bet_cap(), state.get_currency(Race.CURRENCY))
			/ float(BET_STEP)) * BET_STEP
	_bet.editable = _bet.max_value > 0
	_show_bet()


## Races the monster picked with the bet of the slider.
func launch() -> void:
	if _picked == "" or _view.get("entry") != null:
		return
	var result := _rules.enter(_state, _picked, int(_bet.value), clock.call())
	if not result["errors"].is_empty():
		push_warning("race: %s" % "; ".join(result["errors"]))
		show_state(_state)
		return
	_refresh(_state, not Motion.is_reduced())


func open_picker() -> void:
	for child in _picker_list.get_children():
		_picker_list.remove_child(child)
		child.queue_free()
	for id in _by_score():
		_picker_list.add_child(_picker_row(id))
	_picker.show()


func pick(monster_id: String) -> void:
	_picked = monster_id
	show_state(_state)


func get_picked() -> String:
	return _picked


func get_place_text() -> String:
	return _bet_label.text


func get_scenery() -> RaceScenery:
	return _scenery


func get_track() -> RaceTrack:
	return _track


func get_bet_slider() -> HSlider:
	return _bet


func get_launch_button() -> Button:
	return _launch


func get_skip_button() -> Button:
	return _skip


func get_back_button() -> Button:
	return _back


func get_course_text() -> String:
	return _course.text


func get_chances_text() -> String:
	return _chances.text


func get_bet_text() -> String:
	return _bet_label.text


func get_gold_text() -> String:
	return _gold.get_amount_text()


func get_picker_rows() -> Array:
	return _picker_list.get_children()


func _show_bet() -> void:
	if _view.get("entry") != null or _picked == "":
		return
	var bet := int(_bet.value)
	_bet_label.text = tr("ui.race.bet") % [bet, _rules.payout(bet, 1), _rules.payout(bet, 2),
			_rules.payout(bet, 3)]


## While the runners move: only the place of the player's monster.
func _show_place() -> void:
	if _track.is_running():
		_bet_label.text = tr("ui.race.place") % _place_text(_track.current_place())


func _place_track() -> void:
	_track.position = _scenery.origin() + TRACK_AT


func _show_result() -> void:
	var entry: Variant = _view.get("entry")
	if entry == null:
		return
	_skip.hide()
	_scenery.cheer(ARRIVAL_CHEER if _watched else 0.0)
	_gold.show_amount(Race.CURRENCY, _state.get_currency(Race.CURRENCY))  # coins fly in
	var won := _rules.payout(entry["bet"], _view["placing"])
	if _watched and won > 0:
		AudioDirector.of(self).play_sfx(&"coins")
	_watched = false
	_bet_label.text = tr("ui.race.result") % _place_text(_view["placing"])
	if won > 0:
		_bet_label.text += "\n" + tr("ui.race.won") % won
	elif entry["bet"] > 0:
		_bet_label.text += "\n" + tr("ui.race.lost")
	_bet_label.show()


## The player's lane first, then the rivals by speed. The arrival is only known once entered.
func _show_runners() -> void:
	var rivals: Array = _rules.of_day(_view["day"])["rivals"].duplicate()
	rivals.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["score"] > b["score"])
	var runners := []
	for rival: Dictionary in rivals:
		runners.append(_runner(rival["monster_id"], rival["score"], runners.size() + 1, false))
	if _picked != "":
		runners.push_front(_runner(_picked, _rules.score_of(_picked, _view["day"]), 0, true))
		if _view["entry"] != null:
			var order := _rules.finishing_order(_picked, _view["day"], _view["placing"])
			for runner: Dictionary in runners:
				for at in order.size():
					if order[at]["mine"] == runner["mine"] \
							and order[at]["monster_id"] == runner["monster_id"]:
						runner["rank"] = at + 1
	_track.set_runners(runners, hash("%s|%s" % [_view["day"], _picked]))


func _runner(id: String, score: int, rank: int, mine: bool) -> Dictionary:
	return {"monster_id": id, "element": _catalog.get_def(id).element, "score": score,
			"rank": rank, "mine": mine}


## The owned monsters, best score of the day first.
func _by_score() -> Array:
	var ids := Array(_state.get_monster_ids()).filter(
			func(id: String) -> bool: return _catalog.has(id))
	ids.sort_custom(func(a: String, b: String) -> bool:
		var score_a := _rules.score_of(a, _view["day"])
		var score_b := _rules.score_of(b, _view["day"])
		return a < b if score_a == score_b else score_a > score_b)
	return ids


## A chance as a whole per cent; a real but tiny one never reads 0.
func _percent(chance: float) -> String:
	return "<1" if chance > 0.0 and chance < 0.005 else str(roundi(chance * 100.0))


func _place_text(placing: int) -> String:
	return tr("ui.race.first") if placing == 1 else tr("ui.race.nth") % placing


func _build_picker() -> void:
	_picker.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
	_picker.hide()
	add_child(_picker)
	var column := VBoxContainer.new()
	_picker.add_child(column)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scroll)
	_picker_list.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(_picker_list)
	var close := Button.new()
	close.text = "ui.race.close"
	close.pressed.connect(_picker.hide)
	column.add_child(close)


func _picker_row(id: String) -> Button:
	var row := Button.new()
	row.custom_minimum_size = Vector2(0, 56)
	row.mouse_filter = Control.MOUSE_FILTER_PASS  # a drag on a row scrolls the list
	row.set_meta(&"monster_id", id)
	row.pressed.connect(pick.bind(id))
	var line := HBoxContainer.new()
	line.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 4)
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.add_theme_constant_override(&"separation", 8)
	row.add_child(line)
	var portrait := MonsterPortrait.new()
	line.add_child(portrait)
	portrait.show_monster(id, _catalog.get_def(id).element, true)
	var words := Label.new()
	words.text = "%s · %s\n%s" % [tr("monster.%s.name" % id),
			tr("ui.placement.level") % _state.get_monster(id)["level"],
			tr("ui.race.speed") % _rules.score_of(id, _view["day"])]
	words.theme_type_variation = &"SmallLabel"
	words.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	line.add_child(words)
	return row

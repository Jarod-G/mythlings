class_name ArenaScreen
extends Control
## The Arena (E6-41, #558): my standing and my defense, the offered opponents, the leaderboard.
## Rules and server calls are `ArenaSession`'s. Display only.

## "Back": to the Événements tab.
signal back_requested
## The player chose `offer`: place a team against it.
signal fight_requested(offer: Dictionary)
## The player wants to change the defense.
signal defense_requested

const PAGES: Array[String] = ["fight", "ranking"]
const BOARD_CELL := Vector2(64, 64)
const AVATAR := Vector2(56, 56)
const PIP := 14.0
const GRADE_COLORS := {"bronze": Color("be7b4a"), "silver": Color("c0cbdc"),
		"gold": Color("feae34"), "platinum": Color("8fd3d0"), "diamond": Color("5fb4ff"),
		"mythic": Color("d77bba")}

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _session: ArenaSession
var _catalog: MonsterCatalog
var _state: PlayerState
var _back := Button.new()
var _tabs := {}  # page -> Button
var _notice := Label.new()
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()
var _primary := Button.new()
## My row of the leaderboard, always in sight under the list.
var _mine := VBoxContainer.new()
var _page := "fight"
## Showing the opponents rather than my standing.
var _choosing := false
## The last `me` answer, {} before one.
var _me := {}
## "" , or why the Arena cannot be reached.
var _closed := ""
## Bumped by each redraw, so that a late answer of the server is dropped.
var _generation := 0


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	clip_contents = true
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.arena.title"
	ScreenTemplate.apply(layout, title, _back)
	_back.pressed.connect(_go_back)
	var bar := HBoxContainer.new()
	layout.add_child(bar)
	var group := ButtonGroup.new()
	for page in PAGES:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.theme_type_variation = &"NavButton"
		tab.button_group = group
		tab.focus_mode = FOCUS_NONE
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 48)
		tab.text = "ui.arena.tab_%s" % page
		tab.pressed.connect(show_page.bind(page))
		bar.add_child(tab)
		_tabs[page] = tab
	_notice.theme_type_variation = &"SmallLabel"
	_notice.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	layout.add_child(_notice)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_scroll)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override(&"separation", 8)
	_scroll.add_child(_body)
	layout.add_child(_mine)
	_primary.custom_minimum_size = Vector2(0, 56)
	_primary.pressed.connect(_on_primary)
	layout.add_child(_primary)
	ScreenTemplate.pin_primary(layout, [_primary])


## Call once.
func setup(session: ArenaSession, loader: DataLoader) -> void:
	_session = session
	_catalog = MonsterCatalog.load_from(loader)


## Opens on my standing: shows what is known, then asks the server.
func show_state(state: PlayerState) -> void:
	_state = state
	_choosing = false
	_page = "fight"
	_press(_page)
	await _show_standing()


func show_page(page: String) -> void:
	_page = page
	_choosing = false
	_press(page)
	if page == "ranking":
		await _show_ranking()
	else:
		await _show_standing()


## From a result, straight to the next opponents.
func show_opponents() -> void:
	# `show_state` has just asked for my standing: its late answer is dropped.
	await _show_opponents(false)


## Lights the tab of `page` only.
func _press(page: String) -> void:
	for other: String in _tabs:
		_tabs[other].set_pressed_no_signal(other == page)


func get_page() -> String:
	return "opponents" if _choosing else _page


func get_back_button() -> Button:
	return _back


func get_primary_button() -> Button:
	return _primary


func get_notice() -> String:
	return _notice.text if _notice.visible else ""


## Every text of the page, for the tests.
func get_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for node in _body.find_children("*", "Label", true, false):
		texts.append(node.text)
	return texts


## My row under the leaderboard, null when not shown.
func get_my_row() -> Control:
	return _mine.get_child(0) if _mine.get_child_count() > 0 else null


func get_buttons(button_name: String) -> Array[Node]:
	return _body.find_children(button_name + "*", "Button", true, false)


func _go_back() -> void:
	if _choosing:
		await _show_standing()
	else:
		back_requested.emit()


func _on_primary() -> void:
	if _closed != "":
		await show_page(_page)
	elif _choosing:
		await _show_opponents(true)
	elif _state.get_arena_defense().size() != Arena.TEAM_SIZE:
		# First visit: the main team is offered as the defense, saved once confirmed.
		if _state.set_arena_defense(_state.get_team(), clock.call()).is_empty() \
				and _state.get_arena_defense().size() == Arena.TEAM_SIZE:
			await _session.upload_defense(_state)
			await _show_standing()
		else:
			defense_requested.emit()
	else:
		await _show_opponents(false)


func _start_page() -> int:
	_generation += 1
	_clear(_body)
	_clear(_mine)
	_scroll.scroll_vertical = 0
	_say("")
	return _generation


func _say(text: String) -> void:
	_notice.text = text
	_notice.visible = text != ""


func _set_primary(text: String, enabled := true) -> void:
	_primary.text = text
	_primary.disabled = not enabled
	_primary.visible = true


func _show_closed(error: String) -> void:
	_closed = error
	_clear(_body)
	var key := "ui.arena.closed"
	if error == "offline":
		key = "ui.arena.offline"
	elif error == "outdated_version":
		key = "ui.arena.outdated"
	elif error != "unavailable":
		key = "ui.arena.error"
	var empty := EmptyState.new("menu_ranking", tr(key), "")
	_body.add_child(empty)
	_set_primary(tr("ui.arena.retry"))


func _show_standing() -> void:
	_choosing = false
	_closed = ""
	var generation := _start_page()
	_primary.visible = false
	_say(tr("ui.arena.loading"))
	var synced := await _session.sync(_state)
	if generation != _generation:
		return
	_say("")
	if not synced["ok"]:
		_show_closed(synced["error"])
		return
	_me = synced["me"]
	for season: Dictionary in _session.take_season_news():
		_body.add_child(_season_card(season))
	if synced["late"] > 0:
		_say(tr("ui.arena.late_reward") % synced["late"])
	_body.add_child(_standing_card())
	_body.add_child(_defense_card())
	var left := int(_me.get("fights_left", 0))
	if _state.get_arena_defense().size() != Arena.TEAM_SIZE:
		_set_primary(tr("ui.arena.confirm_defense"))
	elif left <= 0:
		_set_primary(tr("ui.arena.no_fight_left"), false)
	else:
		_set_primary(tr("ui.arena.fight"))


func _show_opponents(refresh: bool) -> void:
	var generation := _start_page()
	_choosing = true
	_primary.visible = false
	_say(tr("ui.arena.loading"))
	var answer := {}
	if refresh:
		answer = await _session.refresh_opponents()
	else:
		answer = await _session.opponents()
	if generation != _generation:
		return
	_say("")
	if not answer["ok"]:
		if answer["error"] == "refresh_used":
			await _show_opponents(false)
		else:
			_choosing = false
			_show_closed(answer["error"])
		return
	if answer["opponents"].is_empty():
		_body.add_child(EmptyState.new("menu_ranking", tr("ui.arena.no_opponent"), ""))
	for offer: Dictionary in answer["opponents"]:
		_body.add_child(_opponent_card(offer))
	_set_primary(tr("ui.arena.refresh" if _session.can_refresh() else "ui.arena.refresh_used"),
			_session.can_refresh())


func _show_ranking() -> void:
	_closed = ""
	var generation := _start_page()
	_primary.visible = false
	_say(tr("ui.arena.loading"))
	var answer: Dictionary = await _session.leaderboard()
	if generation != _generation:
		return
	_say("")
	if not answer["ok"]:
		_show_closed(answer["error"])
		return
	var rows: Variant = answer["data"].get("rows")
	if not rows is Array or rows.is_empty():
		_body.add_child(EmptyState.new("menu_ranking", tr("ui.arena.ranking_empty"), ""))
		return
	var me: Variant = answer["data"].get("me")
	var my_rank := int(me.get("rank", 0)) if me is Dictionary else 0
	for row: Variant in rows:
		if row is Dictionary:
			_body.add_child(_ranking_row(row, int(row.get("rank", 0)) == my_rank))
	if me is Dictionary:
		_mine.add_child(_ranking_row(me, true))


func _season_card(season: Dictionary) -> Control:
	var card := _card()
	var box := card.get_child(0) as VBoxContainer
	var month := str(season["season"]).get_slice("-", 1)
	box.add_child(_label(tr("ui.arena.season_ended") % [tr("ui.letter.month.%s" % month),
			tr("ui.arena.grade.%s" % season["grade"])], &""))
	box.add_child(_label(tr("ui.arena.season_reward") % season["shards"], &"SmallLabel"))
	if season["title"]:
		box.add_child(_label(tr("ui.arena.season_title"), &"SmallLabel"))
	return card


func _standing_card() -> Control:
	var card := _card()
	var box := card.get_child(0) as VBoxContainer
	var rating := int(_me.get("rating", _session.rules().start_rating()))
	var grade := _session.rules().grade_of(rating)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	box.add_child(top)
	top.add_child(_emblem(grade, 40.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	top.add_child(words)
	words.add_child(_label(tr("ui.arena.grade_line") % tr("ui.arena.grade.%s" % grade), &""))
	var line := tr("ui.arena.rating") % rating
	if _me.get("rank") != null:
		var place := int(_me["rank"])
		line += " · " + (tr("ui.arena.rank_first") if place == 1 else tr("ui.arena.rank") % place)
	words.add_child(_label(line, &"SmallLabel"))
	words.add_child(_label(tr("ui.arena.record") % [int(_me.get("wins", 0)),
			int(_me.get("losses", 0))], &"SmallLabel"))
	var help := Button.new()
	help.name = "Help"
	help.text = "i"
	help.theme_type_variation = &"RoundButton"
	help.focus_mode = FOCUS_NONE
	help.custom_minimum_size = InfoButton.MIN_SIZE
	help.size_flags_vertical = SIZE_SHRINK_CENTER
	help.pressed.connect(func() -> void: InfoTooltip.show_term(help, "arena"))
	top.add_child(help)
	var fights := HBoxContainer.new()
	fights.add_theme_constant_override(&"separation", 4)
	fights.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_child(fights)
	var left := int(_me.get("fights_left", 0))
	var total := _session.rules().fights_per_day()
	fights.add_child(_label(tr("ui.arena.fights_left") % [left, total], &"SmallLabel"))
	for i in total:
		fights.add_child(_pip(i < left))
	return card


func _defense_card() -> Control:
	var card := _card()
	var box := card.get_child(0) as VBoxContainer
	var saved := _state.get_arena_defense()
	var set_up := saved.size() == Arena.TEAM_SIZE
	var shown: Array = saved if set_up else _state.get_team()
	box.add_child(_label(tr("ui.arena.defense" if set_up else "ui.arena.defense_proposed"), &""))
	var board := GridContainer.new()
	board.columns = 3
	board.size_flags_horizontal = SIZE_SHRINK_CENTER
	box.add_child(board)
	# The front row first, on top, as on the placement.
	for row in 2:
		for col in 3:
			var cell := PanelContainer.new()
			cell.custom_minimum_size = BOARD_CELL
			board.add_child(cell)
			for unit: Dictionary in shown:
				if int(unit["row"]) == row and int(unit["col"]) == col:
					var portrait := MonsterPortrait.new()
					portrait.custom_minimum_size = BOARD_CELL - Vector2(8, 8)
					portrait.show_monster(unit["monster_id"],
							_catalog.get_def(unit["monster_id"]).element, true)
					cell.add_child(portrait)
	var edit := Button.new()
	edit.name = "Edit"
	edit.text = tr("ui.arena.edit_defense")
	edit.custom_minimum_size = Vector2(0, 48)
	edit.pressed.connect(func() -> void: defense_requested.emit())
	box.add_child(edit)
	return card


func _opponent_card(offer: Dictionary) -> Control:
	var card := _card()
	var box := card.get_child(0) as VBoxContainer
	var rating := int(offer.get("rating", 0))
	var grade := _session.rules().grade_of(rating)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	box.add_child(top)
	top.add_child(_avatar(offer))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	top.add_child(words)
	words.add_child(_label(_name_of(offer), &""))
	words.add_child(_label("%s · %d" % [tr("ui.arena.grade.%s" % grade), rating], &"SmallLabel"))
	words.add_child(_label(tr("ui.arena.power") % NumberFormat.compact(
			int(offer.get("team_power", 0))), &"SmallLabel"))
	top.add_child(_emblem(grade, 24.0))
	var mine := int(_me.get("rating", _session.rules().start_rating()))
	var preview := _session.rules().preview(mine, rating)
	box.add_child(_label(tr("ui.arena.preview") % [preview["win"], -preview["loss"]],
			&"SmallLabel"))
	var challenge := Button.new()
	challenge.name = "Challenge"
	challenge.text = tr("ui.arena.challenge")
	challenge.custom_minimum_size = Vector2(0, 48)
	challenge.pressed.connect(func() -> void: fight_requested.emit(offer.duplicate(true)))
	box.add_child(challenge)
	return card


func _ranking_row(row: Dictionary, mine: bool) -> Control:
	var card := _card(mine)
	var box := card.get_child(0) as VBoxContainer
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	box.add_child(line)
	var rank := _label("%d" % int(row.get("rank", 0)), &"")
	rank.custom_minimum_size.x = 32
	line.add_child(rank)
	line.add_child(_avatar(row, AVATAR * 0.75))
	var name_label := _label(_name_of(row), &"")
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.clip_text = true
	line.add_child(name_label)
	var rating := int(row.get("rating", 0))
	line.add_child(_emblem(_session.rules().grade_of(rating), 20.0))
	line.add_child(_label("%d" % rating, &"SmallLabel"))
	return card


func _name_of(row: Dictionary) -> String:
	var pseudo: Variant = row.get("pseudo")
	return pseudo if pseudo is String and pseudo != "" else tr("ui.arena.unnamed")


func _avatar(row: Dictionary, box := AVATAR) -> Control:
	var picture := TextureRect.new()
	picture.texture = Avatars.texture(int(row.get("avatar", 0)) if row.get("avatar") != null else 0)
	picture.custom_minimum_size = box
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.size_flags_vertical = SIZE_SHRINK_CENTER
	return picture


## A panel holding one column.
func _card(highlighted := false) -> PanelContainer:
	var card := PanelContainer.new()
	var style := StyleBoxFlat.new()
	style.bg_color = UiPalette.PANEL_LIGHT if highlighted else UiPalette.PANEL
	style.border_color = UiPalette.PRIMARY if highlighted else UiPalette.MUTED
	style.set_border_width_all(2)
	style.set_corner_radius_all(8)
	style.set_content_margin_all(8)
	card.add_theme_stylebox_override(&"panel", style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	card.add_child(box)
	return card


## The colored diamond of a grade.
func _emblem(grade: String, side: float) -> Control:
	var emblem := Control.new()
	emblem.custom_minimum_size = Vector2(side, side)
	emblem.size_flags_vertical = SIZE_SHRINK_CENTER
	var color: Color = GRADE_COLORS.get(grade, UiPalette.MUTED)
	emblem.draw.connect(func() -> void:
		var half := side / 2.0
		var points := PackedVector2Array([Vector2(half, 0), Vector2(side, half),
				Vector2(half, side), Vector2(0, half)])
		emblem.draw_colored_polygon(points, color)
		points.append(points[0])
		emblem.draw_polyline(points, UiPalette.OUTLINE, 2.0)
		emblem.draw_colored_polygon(PackedVector2Array([Vector2(half, side * 0.2),
				Vector2(side * 0.8, half), Vector2(half, half)]), color.lightened(0.45)))
	return emblem


func _pip(full: bool) -> Control:
	var pip := Control.new()
	pip.custom_minimum_size = Vector2(PIP, PIP)
	pip.size_flags_vertical = SIZE_SHRINK_CENTER
	pip.draw.connect(func() -> void:
		var centre := Vector2(PIP, PIP) / 2.0
		pip.draw_circle(centre, PIP / 2.0, UiPalette.OUTLINE)
		pip.draw_circle(centre, PIP / 2.0 - 2.0,
				UiPalette.PRIMARY if full else UiPalette.PANEL_LIGHT))
	return pip


static func _label(text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	return label


static func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

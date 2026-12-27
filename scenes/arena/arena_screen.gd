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
const BANNER := "res://assets/sprites/ambiance/colosseum.png"
## The two torches of the picture, in its own pixels.
const GLOWS := [{"at": Vector2(22, 50), "radius": 20, "color": Color("feae34")},
		{"at": Vector2(158, 50), "radius": 20, "color": Color("feae34")}]
## Room left under the header for the sand (the defense), the podium, or the opponents' title.
const STAGE_HEIGHT := {"fight": 104, "ranking": 164, "opponents": 48}
const MONSTER := Vector2(64, 64)
const SMALL_MONSTER := Vector2(40, 40)
const PIP := 10.0
## Podium steps, from left to right: {rank, height, color}.
const STEPS := [{"rank": 2, "height": 72, "color": Color("5a6988")},
		{"rank": 1, "height": 92, "color": Color("a9712c")},
		{"rank": 3, "height": 60, "color": Color("733e39")}]
const WIN_COLOR := Color("63c74d")
const LOSS_COLOR := Color("f6757a")

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _session: ArenaSession
var _catalog: MonsterCatalog
var _campaign: Campaign
var _grimoire: Grimoire
var _state: PlayerState
var _back := Button.new()
var _title := Label.new()
var _stage := Control.new()
var _bar := HBoxContainer.new()
var _defense := Button.new()
var _tabs := {}  # page -> Button
var _notice := Label.new()
var _scroll := ScrollContainer.new()
var _body := VBoxContainer.new()
var _primary := Button.new()
## Fights left to draw on the primary button, {} when it is not "Combattre".
var _pips := {}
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
	add_child(ScreenBanner.new(BANNER, 0.0, GLOWS))
	var layout := VBoxContainer.new()
	add_child(layout)
	_title.theme_type_variation = &"TitleLabel"
	ScreenTemplate.apply(layout, _title, _back)
	_back.pressed.connect(_go_back)
	# The "?" takes the place of the room the header keeps for it.
	var header := ScreenTemplate.get_header(layout)
	header.get_child(-1).free()
	var help := Button.new()
	help.name = "Help"
	help.text = "?"
	help.theme_type_variation = &"RoundButton"
	help.focus_mode = FOCUS_NONE
	help.custom_minimum_size = ScreenTemplate.SIDE
	help.pressed.connect(func() -> void: InfoTooltip.show_term(help, "arena"))
	header.add_child(help)
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(_stage)
	layout.add_child(_bar)
	var group := ButtonGroup.new()
	for page in PAGES:
		var tab := Button.new()
		tab.toggle_mode = true
		tab.theme_type_variation = &"NavButton"
		tab.button_group = group
		tab.focus_mode = FOCUS_NONE
		tab.size_flags_horizontal = SIZE_EXPAND_FILL
		tab.custom_minimum_size = Vector2(0, 44)
		tab.text = "ui.arena.tab_%s" % page
		tab.pressed.connect(show_page.bind(page))
		_bar.add_child(tab)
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
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override(&"separation", 8)
	layout.add_child(actions)
	_defense.name = "Edit"
	_defense.text = "ui.arena.edit_defense"
	_defense.custom_minimum_size = Vector2(112, 64)
	_defense.pressed.connect(func() -> void: defense_requested.emit())
	actions.add_child(_defense)
	_primary.size_flags_horizontal = SIZE_EXPAND_FILL
	_primary.custom_minimum_size = Vector2(0, 64)
	_primary.pressed.connect(_on_primary)
	_primary.draw.connect(_draw_pips)
	actions.add_child(_primary)


## Call once.
func setup(session: ArenaSession, loader: DataLoader) -> void:
	_session = session
	_catalog = MonsterCatalog.load_from(loader)
	_campaign = Campaign.load_from(loader)
	_grimoire = Grimoire.load_from(loader)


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


func get_defense_button() -> Button:
	return _defense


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
	_dress("opponents" if _choosing else _page)
	return _generation


## The header, stage, tabs and buttons of `page`, emptied.
func _dress(page: String) -> void:
	_title.text = "ui.arena.opponents_title" if page == "opponents" else "ui.arena.title"
	_clear_stage()
	_stage.custom_minimum_size.y = STAGE_HEIGHT[page]
	_bar.visible = page != "opponents"
	# "Combattre" is the big amber one; changing opponents or retrying stays quiet.
	_primary.theme_type_variation = &""
	_primary.custom_minimum_size.y = 48
	_body.add_theme_constant_override(&"separation", 6 if page == "opponents" else 8)
	_defense.visible = false
	_pips = {}
	_primary.queue_redraw()


func _clear_stage() -> void:
	for child in _stage.get_children():
		_stage.remove_child(child)
		child.queue_free()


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
	_dress(_page)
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
	var rating := int(_me.get("rating", _session.rules().start_rating()))
	_body.add_child(_standing_card(rating))
	_body.add_child(_reward_card(_session.rules().grade_of(rating)))
	_show_defense()
	var left := int(_me.get("fights_left", 0))
	if _state.get_arena_defense().size() != Arena.TEAM_SIZE:
		_set_primary(tr("ui.arena.confirm_defense"))
	else:
		_defense.visible = true
		_pips = {"left": left, "total": _session.rules().fights_per_day()}
		_primary.theme_type_variation = &"PrimaryButton"
		_primary.custom_minimum_size.y = 64
		_set_primary(tr("ui.arena.no_fight_left" if left <= 0 else "ui.arena.fight"), left > 0)
	var grade := _session.rules().grade_of(rating)
	if _session.take_new_grade(grade):
		_celebrate(grade)


func _show_opponents(refresh: bool) -> void:
	_choosing = true
	var generation := _start_page()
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
	var mine := int(_me.get("rating", _session.rules().start_rating()))
	var closest := {}
	for offer: Dictionary in answer["opponents"]:
		if closest.is_empty() or absi(int(offer.get("rating", 0)) - mine) \
				< absi(int(closest.get("rating", 0)) - mine):
			closest = offer
	for offer: Dictionary in answer["opponents"]:
		_body.add_child(_opponent_card(offer, mine, is_same(offer, closest)))
	_set_primary(tr("ui.arena.refresh") % 1 if _session.can_refresh() \
			else tr("ui.arena.refresh_used"), _session.can_refresh())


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
	var first := {}  # rank -> row, for the podium
	if rows is Array:
		for row: Variant in rows:
			if row is Dictionary and int(row.get("rank", 0)) <= STEPS.size():
				first[int(row.get("rank", 0))] = row
	_show_podium(first)
	if not rows is Array or rows.is_empty():
		_body.add_child(EmptyState.new("menu_ranking", tr("ui.arena.ranking_empty"), ""))
		return
	var me: Variant = answer["data"].get("me")
	var my_rank := int(me.get("rank", 0)) if me is Dictionary else 0
	for row: Variant in rows:
		if row is Dictionary and int(row.get("rank", 0)) > STEPS.size():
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


func _standing_card(rating: int) -> Control:
	var card := _card()
	var box := card.get_child(0) as VBoxContainer
	var grade := _session.rules().grade_of(rating)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	box.add_child(top)
	top.add_child(GradeEmblem.new(grade, 80.0))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.alignment = BoxContainer.ALIGNMENT_CENTER
	top.add_child(words)
	var place := ""
	if _me.get("rank") != null:
		var rank := int(_me["rank"])
		place = tr("ui.arena.rank_first") if rank == 1 else tr("ui.arena.rank") % rank
	words.add_child(_pair(tr("ui.arena.grade.%s" % grade), &"TitleLabel", place))
	var next := _session.rules().next_grade(rating)
	var floor_rating := 0
	for row: Dictionary in _session.rules().grades():
		if row["id"] == grade:
			floor_rating = row["min_rating"]
	var progress := ProgressBar.new()
	progress.show_percentage = false
	progress.custom_minimum_size = Vector2(0, 10)
	progress.max_value = 1.0
	progress.step = 0.0
	progress.value = 1.0 if next.is_empty() \
			else float(rating - floor_rating) / (next["min_rating"] - floor_rating)
	words.add_child(progress)
	words.add_child(_pair(tr("ui.arena.rating") % rating, &"SmallLabel", "" if next.is_empty() \
			else tr("ui.arena.next_grade") % [tr("ui.arena.grade.%s" % next["id"]),
					next["min_rating"]]))
	return card


## The season reward of each grade, the current one framed, and the days left.
func _reward_card(current: String) -> Control:
	var card := _card()
	var box := card.get_child(0) as VBoxContainer
	var days := Arena.days_left(clock.call())
	box.add_child(_pair(tr("ui.arena.reward_title"), &"",
			tr("ui.arena.days_left_one" if days == 1 else "ui.arena.days_left") % days))
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 2)
	box.add_child(line)
	for row: Dictionary in _session.rules().grades():
		var cell := PanelContainer.new()
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		var style := StyleBoxFlat.new()
		style.bg_color = UiPalette.PANEL_LIGHT if row["id"] == current else Color.TRANSPARENT
		style.border_color = UiPalette.GOLD if row["id"] == current else Color.TRANSPARENT
		style.set_border_width_all(2)
		style.set_corner_radius_all(6)
		cell.add_theme_stylebox_override(&"panel", style)
		var column := VBoxContainer.new()
		column.add_theme_constant_override(&"separation", 0)
		cell.add_child(column)
		column.add_child(GradeEmblem.new(row["id"]))
		var amount := HBoxContainer.new()
		amount.alignment = BoxContainer.ALIGNMENT_CENTER
		amount.add_theme_constant_override(&"separation", 2)
		column.add_child(amount)
		amount.add_child(_label("%d" % row["season_reward"], &"SmallLabel"))
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture("currency_%s" % Arena.CURRENCY)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		amount.add_child(icon)
		line.add_child(cell)
	return card


## The defense (the main team until one is saved) standing on the sand.
func _show_defense() -> void:
	_clear_stage()
	var saved := _state.get_arena_defense()
	var set_up := saved.size() == Arena.TEAM_SIZE
	var box := VBoxContainer.new()
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_END
	_stage.add_child(box)
	var line := HBoxContainer.new()
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override(&"separation", 2)
	box.add_child(line)
	for unit: Dictionary in saved if set_up else _state.get_team():
		line.add_child(_monster(unit["monster_id"], MONSTER))
	if not set_up:
		var proposed := _label(tr("ui.arena.defense_proposed"), &"SmallLabel")
		proposed.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(proposed)


## The first three with their monster on their step; an empty step for a missing one.
func _show_podium(first: Dictionary) -> void:
	var line := HBoxContainer.new()
	line.set_anchors_preset(PRESET_FULL_RECT)
	line.add_theme_constant_override(&"separation", 4)
	_stage.add_child(line)
	for step: Dictionary in STEPS:
		var column := VBoxContainer.new()
		column.name = "Step%d" % step["rank"]
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_END
		column.add_theme_constant_override(&"separation", 0)
		line.add_child(column)
		var row: Dictionary = first.get(step["rank"], {})
		if not row.is_empty():
			var monster := _monster(_avatar_id(row), MONSTER)
			monster.size_flags_horizontal = SIZE_SHRINK_CENTER
			column.add_child(monster)
		var block := PanelContainer.new()
		block.custom_minimum_size.y = step["height"]
		var style := StyleBoxFlat.new()
		style.bg_color = step["color"]
		style.corner_radius_top_left = 8
		style.corner_radius_top_right = 8
		block.add_theme_stylebox_override(&"panel", style)
		column.add_child(block)
		var words := VBoxContainer.new()
		words.add_theme_constant_override(&"separation", 0)
		block.add_child(words)
		var lines: Array = [["%d" % step["rank"], &"TitleLabel"]]
		if not row.is_empty():
			lines.append_array([[_name_of(row), &"SmallLabel"],
					["%d" % int(row.get("rating", 0)), &"SmallLabel"]])
		for spec: Array in lines:
			var label := _label(spec[0], spec[1])
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			label.clip_text = true
			words.add_child(label)


func _opponent_card(offer: Dictionary, mine: int, closest: bool) -> Control:
	var card := _card()
	var box := card.get_child(0) as VBoxContainer
	box.add_theme_constant_override(&"separation", 0)
	var rating := int(offer.get("rating", 0))
	var grade := _session.rules().grade_of(rating)
	var top := HBoxContainer.new()
	top.add_theme_constant_override(&"separation", 8)
	box.add_child(top)
	top.add_child(GradeEmblem.new(grade))
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override(&"separation", 0)
	top.add_child(words)
	var pseudo := _label(_name_of(offer), &"TitleLabel")
	pseudo.add_theme_font_size_override(&"font_size", EventCard.TITLE_SIZE)
	pseudo.clip_text = true
	words.add_child(pseudo)
	pseudo.add_to_group(ReportCapture.PRIVATE_GROUP)
	words.add_child(_label(tr("ui.arena.power") % [tr("ui.arena.grade.%s" % grade),
			NumberFormat.compact(int(offer.get("team_power", 0)))], &"SmallLabel"))
	var preview := _session.rules().preview(mine, rating)
	for change: Array in [["+%d" % preview["win"], WIN_COLOR],
			["-%d" % -preview["loss"], LOSS_COLOR]]:
		var delta := _label(change[0], &"SmallLabel")
		delta.add_theme_color_override(&"font_color", change[1])
		delta.size_flags_vertical = SIZE_SHRINK_BEGIN
		top.add_child(delta)
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override(&"separation", 2)
	box.add_child(bottom)
	var defense: Variant = offer.get("defense")
	for unit: Variant in defense if defense is Array else []:
		if unit is Dictionary:
			bottom.add_child(_monster(str(unit.get("monster_id", "")), SMALL_MONSTER))
	var challenge := Button.new()
	challenge.name = "Challenge"
	challenge.text = tr("ui.arena.challenge")
	if closest:
		challenge.theme_type_variation = &"PrimaryButton"
	challenge.custom_minimum_size = Vector2(96, 48)
	challenge.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_END
	challenge.pressed.connect(func() -> void: fight_requested.emit(offer.duplicate(true)))
	bottom.add_child(challenge)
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
	line.add_child(_monster(_avatar_id(row), SMALL_MONSTER))
	var name_label := _label(_name_of(row), &"")
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.clip_text = true
	line.add_child(name_label)
	var rating := int(row.get("rating", 0))
	line.add_child(GradeEmblem.new(_session.rules().grade_of(rating)))
	line.add_child(_label("%d" % rating, &"SmallLabel"))
	return card


## A monster, as a silhouette while its region is still in the Mist (#808) and it is not owned.
func _monster(monster_id: String, box: Vector2) -> MonsterPortrait:
	var portrait := MonsterPortrait.new()
	portrait.custom_minimum_size = box
	portrait.size_flags_vertical = SIZE_SHRINK_CENTER
	portrait.usual_colours = true
	var def := _catalog.get_def(monster_id)
	if def:
		portrait.show_monster(monster_id, def.element, not is_misted(monster_id))
	return portrait


func is_misted(monster_id: String) -> bool:
	if _state.owns(monster_id):
		return false
	var region: String = _grimoire.first_source(monster_id).get("region", "")
	return region != "" and not _campaign.is_region_open(region, _state)


static func _avatar_id(row: Dictionary) -> String:
	var index: int = int(row["avatar"]) if row.get("avatar") != null else 0
	return Avatars.monsters()[clampi(index, 0, Avatars.monsters().size() - 1)]


## A new grade: its emblem pops with sparks over the screen until a tap.
func _celebrate(grade: String) -> void:
	var shade := Button.new()
	shade.name = "NewGrade"
	shade.focus_mode = FOCUS_NONE
	shade.set_anchors_preset(PRESET_FULL_RECT)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(UiPalette.BACKGROUND, 0.97)
	for state: StringName in [&"normal", &"hover", &"pressed"]:
		shade.add_theme_stylebox_override(state, style)
	shade.pressed.connect(shade.queue_free)
	add_child(shade)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_preset(PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	shade.add_child(box)
	var emblem := GradeEmblem.new(grade, 160.0)
	emblem.size_flags_horizontal = SIZE_SHRINK_CENTER
	box.add_child(emblem)
	for words: Label in [_label(tr("ui.arena.new_grade"), &"SmallLabel"),
			_label(tr("ui.arena.grade.%s" % grade), &"TitleLabel")]:
		words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(words)
	(func() -> void:
		if is_instance_valid(emblem):
			Motion.pop_in(emblem)
			Motion.sparkle(emblem)).call_deferred()


func _draw_pips() -> void:
	if _pips.is_empty():
		return
	var total: int = _pips["total"]
	var x := (_primary.size.x - total * (PIP + 4.0) + 4.0) / 2.0 + PIP / 2.0
	for i in total:
		var centre := Vector2(x + i * (PIP + 4.0), _primary.size.y - PIP)
		if i < int(_pips["left"]):
			_primary.draw_circle(centre, PIP / 2.0, UiPalette.OUTLINE)
		else:
			_primary.draw_arc(centre, PIP / 2.0 - 1.0, 0.0, TAU, 12, UiPalette.OUTLINE, 2.0)


func _name_of(row: Dictionary) -> String:
	var pseudo: Variant = row.get("pseudo")
	return pseudo if pseudo is String and pseudo != "" else tr("ui.arena.unnamed")


## A panel holding one column.
func _card(highlighted := false) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"HighlightCard" if highlighted else &"Card"
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 4)
	card.add_child(box)
	return card


## `left` and `right` at both ends of a line.
static func _pair(left: String, variation: StringName, right: String) -> HBoxContainer:
	var line := HBoxContainer.new()
	var first := _label(left, variation)
	first.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(first)
	line.add_child(_label(right, &"SmallLabel"))
	return line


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

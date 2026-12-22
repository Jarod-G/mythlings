class_name CampaignScreen
extends Control
## The campaign map (E5-2, E11-7, #805): one region at a time, its levels along the path drawn on
## its picture, opening on the level to play, the Storyteller standing by it (and walking on after
## a win). The header names the region (a tap chooses another) and its stars; the bar at the bottom
## plays the chosen level. A tap on a level opens the level panel (a locked level tells its
## condition). Starting a level goes to placement (the owner switches screens), then `fight` saves
## that placement as the team and lets the core `Campaign` fight it.

signal home_requested
## The player wants to place the team for this level.
signal fight_requested(level_id: String)
## A star chest was paid.
signal chest_opened

const NOTICE_SECONDS := 2.5
const WALK_SECONDS := 1.4
## The Storyteller at twice his pixels, and how far beside a level he stands.
const CONTEUR := Vector2(96, 96)
const BESIDE := 56.0
const BAR_PORTRAIT := Vector2(32, 32)
const RARITIES: Array[String] = ["common", "rare", "epic", "legendary", "mythic"]

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seed of the next fight or sweep, swappable in tests.
var seed_source: Callable = func() -> int: return hash([clock.call(), Time.get_ticks_usec()])
## The server's reference rank (Wind of the Ancients), 0 while unknown.
var rank_source: Callable = func() -> int: return 0

## The story lines and which of them were read, for the scroll on a level with one still to read.
var dialogues: Dialogues
var story_seen := StorySeen.new()

var _campaign: Campaign
var _state: PlayerState
var _region_buttons := {}  # region -> Button
var _cells := {}  # level id -> LevelCell, of the shown region
var _wind := Label.new()
var _region := ""
var _catalog: MonsterCatalog
var _region_name := Button.new()
var _chooser := PanelContainer.new()
var _choices := VBoxContainer.new()
var _chest_bar := RegionChestBar.new()
var _region_chests: RegionChests
var _stars_text := Label.new()
var _title_text := ""
var _conteur := ConteurSprite.new()
## The level the Storyteller stands by, "" before the first visit.
var _stood := ""
var _walk: Tween
var _chosen := ""
var _bar := PanelContainer.new()
var _bar_info := Button.new()
var _bar_level := Label.new()
var _bar_captures := HBoxContainer.new()
var _bar_left := Label.new()
var _play := Button.new()
var _scroll := ScrollContainer.new()
var _path := LevelPath.new()
var _hunt: RareHunt
var _notice := PanelContainer.new()
var _notice_label := Label.new()
var _notice_timer := Timer.new()

@onready var _title: Label = %Title
@onready var _back_button: Button = %BackButton
@onready var _panel: LevelPanel = %LevelPanel


func _ready() -> void:
	_build_header()
	_back_button.pressed.connect(func() -> void: home_requested.emit())
	_panel.fight_requested.connect(func(id: String) -> void: fight_requested.emit(id))
	_panel.sweep_requested.connect(sweep)
	_panel.closed.connect(close_level)
	_build_map()
	_build_bar()
	_build_chooser()
	visibility_changed.connect(_centre_later)
	visibility_changed.connect(_stand)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_campaign = Campaign.load_from(loader)
	_region_chests = RegionChests.load_from(loader)
	_panel.setup(loader, _campaign)
	_catalog = MonsterCatalog.load_from(loader)
	_hunt = RareHunt.load_from(loader)
	var group := ButtonGroup.new()
	for region in _campaign.regions():
		var button := Button.new()
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(240, 48)
		button.pressed.connect(func() -> void:
			_chooser.hide()
			show_region(region))
		_choices.add_child(button)
		_region_buttons[region] = button


## Opens the map on the region of the furthest open level.
func show_state(state: PlayerState) -> void:
	_campaign.reference_rank = rank_source.call()
	WindLabel.show_wind(_wind, _campaign.wind(state))
	_state = state
	_panel.hide()
	_chooser.hide()
	_conteur.set_look(state.get_appearance())
	_conteur.set_equipped(state.get_equipped())
	var current := _campaign.regions()[0]
	for id in _campaign.level_ids():
		if _campaign.is_unlocked(id, state):
			current = _campaign.level(id)["region"]
	show_region(current)


func show_region(region: String) -> void:
	_region = region
	_notice.hide()
	for other: String in _region_buttons:
		_region_buttons[other].set_pressed_no_signal(other == region)
		_region_buttons[other].theme_type_variation = &"PrimaryButton" if other == region else &""
	_path.set_region(region)
	_region_name.text = _region_name_of(region)
	_cells.clear()
	var cells: Array[LevelCell] = []
	for id in _campaign.region_level_ids(region):
		var cell := LevelCell.new()
		cells.append(cell)
		_cells[id] = cell
		cell.pressed.connect(_on_cell_pressed.bind(id))
	_path.show_cells(cells)
	for id: String in _cells:
		if _campaign.level(id)["guardian"]:
			_show_guardian(id)
	_chosen = ""
	_refresh_cells()
	_centre_later()


func open_level(level_id: String) -> void:
	_chosen = level_id
	_show_bar()
	_panel.show_level(level_id, _state, GameDay.of(clock.call()))


func get_wind_text() -> String:
	return _wind.text if _wind.visible else ""


## The condition of the locked level tapped, "" when none shows.
func get_notice_text() -> String:
	return _notice_label.text if _notice.visible else ""


func get_region_title() -> String:
	return _title_text


func get_map_art() -> String:
	return _path.get_art()


func get_region_title_button() -> Button:
	return _region_name


func get_region_button(region: String) -> Button:
	return _region_buttons[region]


func is_choosing_region() -> bool:
	return _chooser.visible


func get_conteur() -> ConteurSprite:
	return _conteur


func is_walking() -> bool:
	return _walk != null and _walk.is_running()


func get_play_button() -> Button:
	return _play


func get_bar_button() -> Button:
	return _bar_info


func get_bar_text() -> String:
	return "%s · %s" % [_bar_level.text, _bar_left.text]


func get_scroll() -> ScrollContainer:
	return _scroll


func close_level() -> void:
	_panel.hide()
	_chooser.hide()


func sweep(level_id: String) -> void:
	var now: int = clock.call()
	_campaign.reference_rank = rank_source.call()
	var result := _campaign.sweep(_state, level_id, GameDay.of(now), Rng.new(seed_source.call()), now)
	if not result["errors"].is_empty():
		push_warning("campaign: %s" % "; ".join(result["errors"]))
	_refresh_cells()
	open_level(level_id)
	if result["errors"].is_empty():
		_panel.show_rewards(result)


## Saves `team` (C1 units) and fights `level_id` with it. Returns the result of `Campaign.fight`,
## or only its `errors` when the team is refused.
func fight(level_id: String, team: Array[Dictionary]) -> Dictionary:
	var now: int = clock.call()
	var errors := _state.set_team(team, now)
	if not errors.is_empty():
		return {"errors": errors}
	_campaign.reference_rank = rank_source.call()
	return _campaign.fight(_state, level_id, Rng.new(seed_source.call()), now)


## The saved team as a placement roster: C1 units, already on their cells.
func team_roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	roster.assign(_state.get_team())
	return roster


func get_campaign() -> Campaign:
	return _campaign


func get_region_ids() -> Array:
	return _region_buttons.keys()


func get_shown_level_ids() -> Array:
	return _cells.keys()


func get_cell(level_id: String) -> LevelCell:
	return _cells.get(level_id)


## The cell of the next level to win, null while another region is shown.
func get_current_cell() -> LevelCell:
	return _cells.get(_campaign.current_level(_state))


## True when the level panel asked for auto mode.
func is_auto_chosen() -> bool:
	return _panel.is_auto()


func get_level_panel() -> LevelPanel:
	return _panel


## Only on a level not won yet: a scene of a won level can no longer play, so it never wears a scroll.
func _has_unread_story(level_id: String) -> bool:
	if dialogues == null or _state.get_level_stars(level_id) > 0:
		return false
	for moment: String in Dialogues.MOMENTS:
		if not dialogues.scene(level_id, moment).is_empty() and not story_seen.is_seen(level_id, moment):
			return true
	return false


func _refresh_cells() -> void:
	for region: String in _region_buttons:
		_region_buttons[region].text = _region_name_of(region)
	var current := _campaign.current_level(_state)
	var ids := _campaign.region_level_ids(_region)
	var won := 0
	for id: String in _cells:
		var level := _campaign.level(id)
		var stars := _state.get_level_stars(id)
		won += stars
		_cells[id].hunted = _hunt.monster_of(clock.call()) in level["captures"]
		_cells[id].show_level(level["number"], stars, _campaign.is_unlocked(id, _state),
				id == current and stars == 0, level["guardian"], _has_unread_story(id))
	_path.queue_redraw()
	var most := ids.size() * Campaign.STARS_MAX
	_title_text = tr("ui.campaign.region_title") % [_region_name_of(_region), won, most]
	_show_chests(won, most)
	_stars_text.text = tr("ui.campaign.stars") % [won, most]
	if not _cells.has(_chosen):
		_chosen = current if _cells.has(current) else \
				ids[-1] if _state.get_level_stars(ids[-1]) > 0 else ids[0]
	_show_bar()
	# The path was rebuilt over him.
	_path.move_child(_conteur, -1)
	_stand()


## Back, the region (a tap chooses another), the Wind, then the stars of the region.
func _build_header() -> void:
	_title.hide()
	var layout: Control = _title.get_parent()
	layout.offset_left = 0
	layout.offset_right = 0
	layout.offset_bottom = 0
	layout.add_theme_constant_override("separation", 4)
	var row := HBoxContainer.new()
	var margin := MarginContainer.new()
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, 12)
	margin.add_child(row)
	layout.add_child(margin)
	layout.move_child(margin, 0)
	_back_button.reparent(row, false)
	_back_button.text = "‹"
	_back_button.tooltip_text = tr("ui.campaign.back")
	_back_button.theme_type_variation = &"RoundButton"
	_back_button.custom_minimum_size = ScreenTemplate.SIDE
	_region_name.flat = true
	# A long name takes two lines rather than pushing the header out.
	_region_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_region_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_region_name.custom_minimum_size.y = 48
	_region_name.tooltip_text = tr("ui.campaign.choose_region")
	_region_name.add_theme_font_override("font",
			(load("res://ui/themes/main_theme.tres") as Theme).get_font("font", "TitleLabel"))
	_region_name.add_theme_font_size_override("font_size", 20)
	_region_name.icon = _chevron()
	_region_name.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_region_name.pressed.connect(func() -> void: _chooser.visible = not _chooser.visible)
	row.add_child(_region_name)
	# The "?" of the book sits there, over the screen (`Main`).
	var room := Control.new()
	room.custom_minimum_size = ScreenTemplate.SIDE
	row.add_child(room)
	_wind.theme_type_variation = &"SmallLabel"
	_wind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	margin.add_sibling(_wind)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var inset := MarginContainer.new()
	for side: String in ["left", "right"]:
		inset.add_theme_constant_override("margin_%s" % side, 16)
	inset.add_child(line)
	_wind.add_sibling(inset)
	_chest_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_chest_bar.open_requested.connect(open_chest)
	line.add_child(_chest_bar)
	_stars_text.theme_type_variation = &"SmallLabel"
	line.add_child(_stars_text)


static func _chevron() -> Texture2D:
	var image := Image.create_empty(12, 8, false, Image.FORMAT_RGBA8)
	for x in 6:
		for y in 3:
			image.set_pixel(x, x + y, UiPalette.GOLD)
			image.set_pixel(11 - x, x + y, UiPalette.GOLD)
	return ImageTexture.create_from_image(image)


func get_chest_bar() -> RegionChestBar:
	return _chest_bar


## Opens a ready star chest of the region shown (#806).
func open_chest(stars: int) -> void:
	var button := _chest_bar.get_chest_button(stars)
	var paid := _region_chests.open(_state, _region, stars, clock.call())
	if paid.is_empty():
		return
	Motion.sparkle(button)
	_refresh_cells()
	AudioDirector.of(self).play_sfx(&"coins")
	Toast.show_on(Toast.host_of(self), tr("ui.campaign.chest_got") % _chest_contents(paid),
			"reward")
	chest_opened.emit()


func _show_chests(stars: int, most: int) -> void:
	var chests := {}
	for threshold: int in _region_chests.thresholds(_region):
		chests[threshold] = {"opened": RegionChests.is_opened(_state, _region, threshold),
				"ready": _region_chests.is_ready(_state, _region, threshold),
				"holds": _chest_contents(_region_chests.reward(_region, threshold))}
	_chest_bar.show_chests(stars, most, chests)


## "30 Écailles, 3 Éclats d'éveil".
func _chest_contents(reward: Dictionary) -> String:
	var parts := PackedStringArray()
	for currency: String in ["scales", "awakening_shards", "cloth"]:
		if reward[currency] > 0:
			parts.append("%d %s" % [reward[currency], tr("gear.cloth.name" if currency == "cloth"
					else "glossary.%s.title" % currency)])
	return ", ".join(parts)


## The picture of the region scrolling with its levels, the notice at its bottom.
func _build_map() -> void:
	var map := Control.new()
	map.size_flags_vertical = SIZE_EXPAND_FILL
	map.clip_contents = true
	_title.get_parent().add_child(map)
	_scroll.set_anchors_preset(PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	map.add_child(_scroll)
	_scroll.add_child(_path)
	_conteur.size = CONTEUR
	_conteur.mouse_filter = MOUSE_FILTER_IGNORE
	_path.add_child(_conteur)
	_path.resized.connect(_stand)
	_notice.theme_type_variation = &"Card"
	_notice.mouse_filter = MOUSE_FILTER_IGNORE
	_notice.set_anchors_preset(PRESET_BOTTOM_WIDE)
	_notice.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_notice_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_notice.add_child(_notice_label)
	_notice.hide()
	map.add_child(_notice)
	_notice_timer.one_shot = true
	_notice_timer.wait_time = NOTICE_SECONDS
	_notice_timer.timeout.connect(_notice.hide)
	add_child(_notice_timer)


func _region_name_of(region: String, short := false) -> String:
	return tr(Campaign.region_key(region, _campaign.is_region_open(region, _state), short))


## The chosen level: its number and what is left to capture (a tap opens its panel), and "Jouer".
func _build_bar() -> void:
	_bar.theme_type_variation = &"Card"
	_title.get_parent().add_child(_bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_bar.add_child(row)
	_bar_info.flat = true
	_bar_info.size_flags_horizontal = SIZE_EXPAND_FILL
	_bar_info.custom_minimum_size.y = 56
	_bar_info.pressed.connect(func() -> void: _on_cell_pressed(_chosen))
	row.add_child(_bar_info)
	var column := VBoxContainer.new()
	column.set_anchors_preset(PRESET_FULL_RECT)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	_bar_info.add_child(column)
	column.add_child(_bar_level)
	_bar_captures.add_theme_constant_override("separation", 4)
	_bar_captures.mouse_filter = MOUSE_FILTER_IGNORE
	column.add_child(_bar_captures)
	_bar_left.theme_type_variation = &"SmallLabel"
	_bar_captures.add_child(_bar_left)
	_play.text = tr("ui.campaign.play")
	_play.theme_type_variation = &"PrimaryButton"
	_play.custom_minimum_size = Vector2(112, 56)
	_play.pressed.connect(_on_play)
	row.add_child(_play)


func _show_bar() -> void:
	var level := _campaign.level(_chosen)
	_bar_level.text = tr("ui.campaign.level") % level["number"]
	for child in _bar_captures.get_children():
		if child != _bar_left:
			_bar_captures.remove_child(child)
			child.queue_free()
	var left := 0
	for id: String in level["captures"]:
		var portrait := MonsterPortrait.new()
		portrait.usual_colours = true
		portrait.custom_minimum_size = BAR_PORTRAIT
		_bar_captures.add_child(portrait)
		portrait.show_monster(id, _catalog.get_def(id).element, _state.owns(id))
		left += 0 if _state.owns(id) else 1
	_bar_captures.move_child(_bar_left, -1)
	_bar_left.text = tr("ui.campaign.to_capture") % left if left > 0 \
			else tr("ui.campaign.all_captured")


## Straight to the placement; the panel says why when the level cannot be played.
func _on_play() -> void:
	var complete := _state.get_team().size() == CombatLogValidator.PLAYER_TEAM_SIZE
	if not complete or not _campaign.is_unlocked(_chosen, _state):
		_on_cell_pressed(_chosen)
		return
	_panel.get_auto_button().button_pressed = false
	fight_requested.emit(_chosen)


func _build_chooser() -> void:
	_chooser.theme_type_variation = &"Card"
	_chooser.set_anchors_preset(PRESET_CENTER_TOP)
	_chooser.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_chooser.offset_top = 60
	_chooser.hide()
	add_child(_chooser)
	move_child(_chooser, _panel.get_index())
	_choices.add_theme_constant_override("separation", 8)
	_chooser.add_child(_choices)


## The Guardian's rarest capture stands on its level.
func _show_guardian(level_id: String) -> void:
	var rarest := ""
	for id: String in _campaign.level(level_id)["captures"]:
		if rarest == "" or RARITIES.find(_catalog.get_def(id).rarity) \
				> RARITIES.find(_catalog.get_def(rarest).rarity):
			rarest = id
	if rarest != "":
		_cells[level_id].show_guardian(rarest, _catalog.get_def(rarest).element,
				_state.owns(rarest))


## Where the Storyteller stands by the level at `index`: on the side with more room.
func _spot(index: int) -> Vector2:
	var at := _path.centre_of(index)
	# To the right of the level when he fits there, else to its left.
	var side := BESIDE if at.x + BESIDE + CONTEUR.x / 3.0 <= _path.size.x else -BESIDE
	return Vector2(at.x + side - CONTEUR.x / 2.0, at.y - CONTEUR.y * 0.75).round()


## Stands by the level to play; hidden in another region. One level further than last time, he
## walks there.
func _stand() -> void:
	if _state == null:
		return
	var current := _campaign.current_level(_state)
	var ids := _cells.keys()
	var at := ids.find(current)
	_conteur.visible = at >= 0
	if at < 0 or is_walking():
		return
	var from := ids.find(_stood)
	if from >= 0 and from == at - 1 and is_visible_in_tree() and not Motion.is_reduced():
		_conteur.position = _spot(from)
		_walk = create_tween()
		_walk.tween_property(_conteur, "position", _spot(at), WALK_SECONDS).set_delay(0.3)
	else:
		_conteur.position = _spot(at)
	# A hidden screen walks at its next visit.
	if is_visible_in_tree():
		_stood = current


## A tap skips the walk.
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and not button.pressed and is_walking():
		skip_walk()


func skip_walk() -> void:
	if is_walking():
		_walk.custom_step(WALK_SECONDS + 1.0)
		_walk.kill()


func _on_cell_pressed(level_id: String) -> void:
	if not _cells[level_id].locked:
		_notice.hide()
		open_level(level_id)
		return
	var before := _campaign.level(_campaign.previous_level(level_id))
	_notice_label.text = tr("ui.campaign.locked_level") % before["number"] \
			if before["region"] == _region else tr("ui.campaign.locked_region") \
			% [before["number"], _region_name_of(before["region"])]
	_notice.show()
	_notice_timer.start()


## Once the containers have their sizes.
func _centre_later() -> void:
	if is_visible_in_tree():
		_centre.call_deferred()


## Scrolls to the level to play; in a region without it, to its start, or to its end once won.
func _centre() -> void:
	await get_tree().process_frame
	if _cells.is_empty():
		return
	var ids := _cells.keys()
	var at := ids.find(_campaign.current_level(_state))
	if at < 0:
		at = ids.size() - 1 if _state.get_level_stars(ids[-1]) > 0 else 0
	_scroll.scroll_vertical = int(_path.centre_of(at).y - _scroll.size.y / 2.0)

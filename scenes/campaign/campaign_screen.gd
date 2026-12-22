class_name CampaignScreen
extends Control
## The campaign map (E5-2, E11-7): one region at a time, its levels on a winding path over the
## ground of the region, centred on the level to play; a tap opens the
## level panel (a locked level tells its condition). Starting a level goes to placement (the owner switches screens), then `fight` saves
## that placement as the team and lets the core `Campaign` fight it.

signal home_requested
## The player wants to place the team for this level.
signal fight_requested(level_id: String)

const NOTICE_SECONDS := 2.5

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
var _region_title := SectionHeader.new()
var _backdrop := FightBackdrop.new()
var _scroll := ScrollContainer.new()
var _path := LevelPath.new()
var _notice := PanelContainer.new()
var _notice_label := Label.new()
var _notice_timer := Timer.new()

@onready var _title: Label = %Title
@onready var _regions: HBoxContainer = %Regions
@onready var _back_button: Button = %BackButton
@onready var _panel: LevelPanel = %LevelPanel


func _ready() -> void:
	_title.text = tr("ui.mode.campaign")
	_wind.theme_type_variation = &"SectionLabel"
	_wind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.add_sibling(_wind)
	_back_button.text = tr("ui.campaign.back")
	_back_button.pressed.connect(func() -> void: home_requested.emit())
	_panel.fight_requested.connect(func(id: String) -> void: fight_requested.emit(id))
	_panel.sweep_requested.connect(sweep)
	_panel.closed.connect(close_level)
	_build_map()
	visibility_changed.connect(_centre_later)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_campaign = Campaign.load_from(loader)
	_panel.setup(loader, _campaign)
	var group := ButtonGroup.new()
	for region in _campaign.regions():
		var button := Button.new()
		# Four regions share the line: the short name here, the full one in the title below.
		button.toggle_mode = true
		button.button_group = group
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.custom_minimum_size = Vector2(0, 48)
		button.pressed.connect(show_region.bind(region))
		_regions.add_child(button)
		_region_buttons[region] = button


## Opens the map on the region of the furthest open level.
func show_state(state: PlayerState) -> void:
	_campaign.reference_rank = rank_source.call()
	WindLabel.show_wind(_wind, _campaign.wind(state))
	_state = state
	_panel.hide()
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
	_backdrop.set_place(region)
	_cells.clear()
	var cells: Array[LevelCell] = []
	for id in _campaign.region_level_ids(region):
		var cell := LevelCell.new()
		cells.append(cell)
		_cells[id] = cell
		cell.pressed.connect(_on_cell_pressed.bind(id))
	_path.show_cells(cells)
	_refresh_cells()
	_centre_later()


func open_level(level_id: String) -> void:
	_panel.show_level(level_id, _state, GameDay.of(clock.call()))


func get_wind_text() -> String:
	return _wind.text if _wind.visible else ""


## The condition of the locked level tapped, "" when none shows.
func get_notice_text() -> String:
	return _notice_label.text if _notice.visible else ""


func get_region_title() -> String:
	return _region_title.get_title()


func get_backdrop() -> FightBackdrop:
	return _backdrop


func get_scroll() -> ScrollContainer:
	return _scroll


func close_level() -> void:
	_panel.hide()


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
		_region_buttons[region].text = _region_name_of(region, true)
	var current := _campaign.current_level(_state)
	var ids := _campaign.region_level_ids(_region)
	var won := 0
	for id: String in _cells:
		var level := _campaign.level(id)
		var stars := _state.get_level_stars(id)
		won += stars
		_cells[id].show_level(level["number"], stars, _campaign.is_unlocked(id, _state),
				id == current and stars == 0, level["guardian"], _has_unread_story(id))
	_path.queue_redraw()
	_region_title.set_title(tr("ui.campaign.region_title") % [_region_name_of(_region),
			won, ids.size() * Campaign.STARS_MAX])


## The region name and stars over the map: the ground of the region, the path scrolling on it, and
## the notice of a locked level at the bottom.
func _build_map() -> void:
	_regions.add_sibling(_region_title)
	var map := Control.new()
	map.size_flags_vertical = SIZE_EXPAND_FILL
	map.clip_contents = true
	_region_title.add_sibling(map)
	_backdrop.set_anchors_preset(PRESET_FULL_RECT)
	_backdrop.set_reduce_motion(Motion.is_reduced())
	map.add_child(_backdrop)
	_scroll.set_anchors_preset(PRESET_FULL_RECT)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	map.add_child(_scroll)
	_scroll.add_child(_path)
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

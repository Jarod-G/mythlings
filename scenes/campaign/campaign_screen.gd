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
## The Storyteller at his own pixels (#927), and the gap between him and the level's disc.
const CONTEUR := Vector2(48, 48)
const BESIDE := 6.0
## How far up or down he may move to leave the next level clear.
const NUDGES: Array[float] = [0.0, -12.0, 12.0, -24.0]
const BAR_PORTRAIT := Vector2(32, 32)
## The Titan of each region and its element, on its level 20 (#899).
const TITANS := {
	"amber_dunes": ["cinder_titan", "flame"],
	"deep_archipelago": ["titan_tide", "tide"],
	"forest_lanterns": ["titan_sylve", "sylve"],
	"granite_forges": ["titan_rock", "rock"],
}
## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seed of the next fight or sweep, swappable in tests.
var seed_source: Callable = func() -> int: return hash([clock.call(), Time.get_ticks_usec()])
## The server's reference rank (Wind of the Ancients), 0 while unknown.
var rank_source: Callable = func() -> int: return 0
## The server's level cap (0 while unknown), for what a Titan's defeat brings.
var cap_source: Callable = func() -> int: return 0:
	set(value):
		cap_source = value
		if _panel:
			_panel.cap_source = value

## The story lines and which of them were read, for the scroll on a level with one still to read.
var dialogues: Dialogues
var story_seen := StorySeen.new()
## The regions whose Mist already lifted; null (no reveal) in a game given a state.
var reveals: RegionReveals

var _campaign: Campaign
var _state: PlayerState
var _cells := {}  # level id -> LevelCell, of the shown region
var _wind := Label.new()
var _region := ""
var _catalog: MonsterCatalog
var _region_name := Button.new()
var _chooser := RegionChooser.new()
var _mist := MistView.new()
var _reveal := MistReveal.new()
## The region being revealed, "" when none.
var _revealing := ""
## The header lines and the bar, out of the way while a region is revealed.
var _around_map: Array[Control] = []
var _shown_before: Array[bool] = []
var _chest_bar := RegionChestBar.new()
var _region_chests: RegionChests
var _leveling: Leveling
var _titan_panel := TitanPanel.new()
var _name_dot: Badge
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
	_build_mist()
	_titan_panel.fight_requested.connect(_start)
	add_child(_titan_panel)
	visibility_changed.connect(_centre_later)
	visibility_changed.connect(_stand)
	visibility_changed.connect(_offer_reveal)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_campaign = Campaign.load_from(loader)
	_region_chests = RegionChests.load_from(loader)
	_leveling = Leveling.load_from(loader)
	_panel.setup(loader, _campaign)
	_panel.cap_source = cap_source
	_catalog = MonsterCatalog.load_from(loader)
	_hunt = RareHunt.load_from(loader)
	_chooser.setup(_campaign.regions())


## Opens the map on the region of the furthest open level.
func show_state(state: PlayerState) -> void:
	_campaign.reference_rank = rank_source.call()
	WindLabel.show_wind(_wind, _campaign.wind(state))
	_state = state
	_panel.hide()
	_chooser.hide()
	_titan_panel.hide()
	_conteur.set_look(state.get_appearance())
	_conteur.set_equipped(state.get_equipped())
	var current := _campaign.regions()[0]
	for id in _campaign.level_ids():
		if _campaign.is_unlocked(id, state):
			current = _campaign.level(id)["region"]
	_reveal.hide()
	_show_around_map()
	_revealing = ""
	show_region(current)
	_offer_reveal()


## A region still in the Mist shows the fog, never its picture.
func show_region(region: String) -> void:
	_region = region
	_notice.hide()
	_titan_panel.hide()
	_region_name.text = _region_name_of(region)
	_cells.clear()
	var open := _campaign.is_region_open(region, _state)
	if open:
		_path.set_region(region)
		_mist.hide()
	else:
		_path.clear()
		_show_mist(region)
	var cells: Array[LevelCell] = []
	for id in _campaign.region_level_ids(region) if open else PackedStringArray():
		var cell := LevelCell.new()
		cells.append(cell)
		_cells[id] = cell
		cell.pressed.connect(_on_cell_pressed.bind(id))
	_path.show_cells(cells)
	for id: String in _cells:
		if _campaign.level(id)["guardian"] and _leveling.titan_region(id) == "":
			_show_guardian(id)
	_chosen = ""
	_refresh_cells()
	_centre_later()


func open_level(level_id: String) -> void:
	_chosen = level_id
	_show_bar()
	_campaign.reference_rank = rank_source.call()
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
	return _chooser.get_button(region)


func is_choosing_region() -> bool:
	return _chooser.visible


func get_region_chooser() -> RegionChooser:
	return _chooser


func get_mist() -> MistView:
	return _mist


func get_reveal() -> MistReveal:
	return _reveal


## One step back inside the map: the reveal, the choice of a region, the level panel, the Mist.
## False when there is nothing left to close.
func back() -> bool:
	if _reveal.visible:
		if _reveal.is_opening():
			_reveal.skip()
		else:
			_reveal.close()
	elif _chooser.visible or _panel.visible:
		close_level()
	elif _titan_panel.visible:
		_titan_panel.hide()
	elif _mist.visible:
		show_region(_frontier())
	else:
		return false
	return true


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
	return Array(_campaign.regions())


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
	_show_choices()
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
		if _leveling.titan_region(id) != "":
			_show_titan_cell(id)
	_path.place()
	var most := ids.size() * Campaign.STARS_MAX
	_title_text = tr("ui.campaign.region_title") % [_region_name_of(_region), won, most]
	_show_chests(won, most)
	_stars_text.text = tr("ui.campaign.stars") % [won, most]
	_bar.visible = not _cells.is_empty()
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
	_name_dot = Badge.attach_alert(_region_name)
	# At the left: the chevron has the right.
	_name_dot.set_anchors_preset(PRESET_TOP_LEFT)
	_name_dot.offset_left = 0.0
	_name_dot.offset_right = 24.0
	# The "?" of the book sits there, over the screen (`Main`).
	var room := Control.new()
	room.custom_minimum_size = ScreenTemplate.SIDE
	row.add_child(room)
	_wind.theme_type_variation = &"SmallLabel"
	_wind.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	margin.add_sibling(_wind)
	_around_map.append(margin)
	_around_map.append(_wind)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var inset := MarginContainer.new()
	for side: String in ["left", "right"]:
		inset.add_theme_constant_override("margin_%s" % side, 16)
	inset.add_child(line)
	_wind.add_sibling(inset)
	_around_map.append(inset)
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


func has_name_dot() -> bool:
	return _name_dot.visible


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
	if not _campaign.is_unlocked(_chosen, _state):
		_on_cell_pressed(_chosen)
		return
	if not complete:
		_notice.hide()
		open_level(_chosen)
		return
	_panel.get_auto_button().button_pressed = false
	fight_requested.emit(_chosen)


## The Mist over a region, the choice of a region and the reveal, above the map.
func _build_mist() -> void:
	# Under the header (its name still opens the choice), over the map and the bar.
	_mist.set_anchors_preset(PRESET_FULL_RECT)
	_mist.offset_top = 60
	_mist.hide()
	_mist.back_requested.connect(func() -> void: show_region(_frontier()))
	add_child(_mist)
	move_child(_mist, _panel.get_index())
	_chooser.hide()
	_chooser.chosen.connect(func(region: String) -> void:
		_chooser.hide()
		show_region(region))
	_chooser.closed.connect(_chooser.hide)
	add_child(_chooser)
	move_child(_chooser, _panel.get_index())
	_reveal.set_anchors_preset(PRESET_FULL_RECT)
	_reveal.finished.connect(_on_revealed)
	add_child(_reveal)


## The last region reached.
func _frontier() -> String:
	var result := _campaign.regions()[0]
	for region in _campaign.regions():
		if _campaign.is_region_open(region, _state):
			result = region
	return result


func _show_mist(region: String) -> void:
	var regions := _campaign.regions()
	var before: String = regions[maxi(regions.find(region) - 1, 0)]
	var how := tr("ui.region.secret")
	if _campaign.is_region_open(before, _state):
		how = tr("ui.region.fog_how") % tr("ui.region.beat.%s" % before)
	var reached := _frontier()
	_mist.show_mist(how, _campaign.level(_campaign.current_level(_state))["number"],
			_campaign.region_level_ids(reached).size(), tr("ui.region.back.%s" % reached))


func _show_choices() -> void:
	# The map opens on the last region: a dot says a chest waits, and the cards say where.
	_name_dot.visible = _region_chests.has_ready(_state)
	var regions := _campaign.regions()
	var last := _campaign.region_level_ids(regions[regions.size() - 1])
	_chooser.show_shadows(_state.get_level_stars(last[last.size() - 1]) > 0)
	for i in regions.size():
		var region := regions[i]
		var ids := _campaign.region_level_ids(region)
		if _campaign.is_region_open(region, _state):
			var won := 0
			var stars := 0
			for id: String in ids:
				var got := _state.get_level_stars(id)
				stars += got
				won += 1 if got > 0 else 0
			_chooser.show_open(region, _region_name_of(region), won, ids.size(), stars,
					ids.size() * Campaign.STARS_MAX, region == _region)
			_chooser.set_chest_ready(region, _region_chests.has_ready_in(_state, region))
			_chooser.set_titan_plate(region, _plate_step(ids[-1]))
		else:
			# Only the next one says what lifts its Mist.
			var next := i > 0 and _campaign.is_region_open(regions[i - 1], _state)
			_chooser.show_hidden(region, tr("ui.region.beat.%s" % regions[i - 1]) if next
					else tr("ui.region.secret"))


## The oldest region reached whose Mist was not seen lifting, over its map.
func _offer_reveal() -> void:
	if reveals == null or _state == null or _reveal.visible or not is_visible_in_tree():
		return
	var seen := reveals.seen()
	for region in _campaign.regions().slice(1):
		if _campaign.is_region_open(region, _state) and not region in seen:
			_revealing = region
			show_region(region)
			_hide_around_map()
			_reveal.play(_region_name_of(region), tr("ui.region.line.%s" % region))
			return


## The map takes the whole screen.
func _hide_around_map() -> void:
	_shown_before.clear()
	for control: Control in _around_map + [_bar]:
		_shown_before.append(control.visible)
		control.hide()


func _show_around_map() -> void:
	for i in _shown_before.size():
		(_around_map + [_bar])[i].visible = _shown_before[i]
	_shown_before.clear()
	_centre_later()


func _on_revealed() -> void:
	_show_around_map()
	reveals.mark(_revealing)
	_revealing = ""
	_offer_reveal()


## The Guardian's rarest capture stands on its level.
func _show_guardian(level_id: String) -> void:
	var rarest := _campaign.guardian_of(level_id)
	if rarest != "":
		_cells[level_id].show_guardian(rarest, _catalog.get_def(rarest).element,
				_state.owns(rarest))


## The medallion of the region Titan on its level, with what its defeat brings.
func _show_titan_cell(level_id: String) -> void:
	var monster: Array = TITANS[_leveling.titan_region(level_id)]
	_cells[level_id].show_titan(monster[0], monster[1])
	_cells[level_id].show_plate(_plate_step(level_id))


## The level cap gained by beating the Titan of `level_id` now, 0 when beaten or useless.
func _plate_step(level_id: String) -> int:
	if _state.get_level_stars(level_id) > 0 \
			or not _leveling.titan_would_raise(_state, cap_source.call()):
		return 0
	return roundi(_leveling.cap_titan_step)


## The bottom panel of a Titan not yet beaten.
func _open_titan(level_id: String) -> void:
	var level := _campaign.level(level_id)
	var monster: String = TITANS[_leveling.titan_region(level_id)][0]
	var next := _campaign.current_level(_state)
	var cap := _leveling.cap_for(_state, cap_source.call())
	var raised := _leveling.titan_cap(_leveling.titans_beaten(_state) + 1) \
			if _plate_step(level_id) > 0 else 0
	var left: int = level["number"] - _campaign.level(next)["number"]
	_titan_panel.show_sides(level["region"], _state.get_team(), 
			[{"monster_id": monster, "element": TITANS[_leveling.titan_region(level_id)][1]}],
			_catalog)
	_titan_panel.show_titan(tr("monster.%s.name" % monster), level["number"], cap, raised, left,
			next, _campaign.level(next)["number"])


## Plays `level_id` as the bar button does.
func _start(level_id: String) -> void:
	_titan_panel.hide()
	_chosen = level_id
	_show_bar()
	_on_play()


func get_titan_panel() -> TitanPanel:
	return _titan_panel


## Where the Storyteller stands by the level at `index` (#927): his feet at the bottom of its disc,
## at its right when he fits there without covering a level, else at its left, a little higher or
## lower when both sides touch one.
func _spot(index: int) -> Vector2:
	for nudge in NUDGES:
		for side: float in [1.0, -1.0]:
			var spot := _spot_beside(index, side) + Vector2(0, nudge)
			if _is_clear(spot):
				return spot
	return _spot_beside(index, 1.0)


func _spot_beside(index: int, side: float) -> Vector2:
	var cell: LevelCell = _cells.values()[index]
	var at := _path.centre_of(index)
	var radius := cell.custom_minimum_size.x / 2.0
	var x := at.x + side * (radius + BESIDE) + (0.0 if side > 0 else -CONTEUR.x)
	return Vector2(x, at.y + radius - ConteurSprite.FEET_ROW).round()


func _is_clear(spot: Vector2) -> bool:
	var him := Rect2(spot, CONTEUR)
	if him.position.x < 0.0 or him.end.x > _path.size.x:
		return false
	var cells := _cells.values()
	for i in cells.size():
		var cell: LevelCell = cells[i]
		var origin := (_path.centre_of(i) - cell.centre()).round()
		if him.intersects(Rect2(origin, cell.custom_minimum_size)):
			return false
		# The « Niveau max +5 » plate of a Titan sticks out of its cell.
		var plate := cell.get_plate()
		if plate != null and plate.visible and him.intersects(
				Rect2(origin + plate.position, plate.get_combined_minimum_size())):
			return false
	return true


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
		_conteur.play(ConteurArt.WALK)
		_walk.finished.connect(_conteur.play.bind(ConteurArt.IDLE))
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
		if _leveling.titan_region(level_id) != "" and _state.get_level_stars(level_id) == 0:
			_open_titan(level_id)
		else:
			open_level(level_id)
		return
	if _leveling.titan_region(level_id) != "":
		_notice.hide()
		_open_titan(level_id)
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

class_name LevelPanel
extends PanelContainer
## One campaign level (E5-2, E12-2, #1012) over the darkened map: its stars, the two teams on the
## ground of its region, its capturable monsters, its gains, auto and sweep, and the fight button.
## Display only: rules come from the core.

signal fight_requested(level_id: String)
signal sweep_requested(level_id: String)
signal closed

const DIM := Color(0, 0, 0, 0.65)
## Under this screen height the section titles go and the monsters are smaller.
const SHORT_SCREEN := 700.0
const PORTRAIT_TALL := 64.0
const PORTRAIT_SHORT := 48.0
## Three cards on a short screen.
const PORTRAIT_CROWDED := 32.0
const STARS_SHORT := 36.0
## How long the gains of a sweep count up, then stay.
const COUNT_SECONDS := 0.6
const SWEPT_SECONDS := 2.5
const GAINS: Array[String] = ["gold", "souls", "xp", "cloth"]
const GAIN_ICONS := {"gold": "currency_gold", "souls": "currency_souls", "xp": "xp_storyteller",
		"cloth": "currency_cloth"}

var _campaign: Campaign
var _catalog: MonsterCatalog
var _capture: CaptureRules
var _leveling: Leveling
var _sweep_limit := 0
var _level_id := ""
var _captures := {}  # monster id -> Array of its labels
var _portraits: Array[MonsterPortrait] = []
var _chips := {}  # gain id -> Label
var _gains := {}  # gain id -> amount the level gives
var _team_complete := false
var _swept: Tween

## The server's level cap, 0 while unknown; set by the owner.
var cap_source: Callable = func() -> int: return 0

var _title := Label.new()
var _stars := StarRow.new()
var _info: CostLabel
var _preview := FightPreview.new()
var _team_button := Button.new()
var _captures_title := Label.new()
var _list := HBoxContainer.new()
var _gains_title := Label.new()
var _chip_row := HBoxContainer.new()
var _result: CostLabel
var _auto_card := PanelContainer.new()
## Fight again by itself after each win; offered on a won level only.
var _auto_button := CheckButton.new()
var _choices := HBoxContainer.new()
var _sweep_button := Button.new()
var _fight_button := Button.new()
var _close_button := Button.new()


func _init() -> void:
	var dim := StyleBoxFlat.new()
	dim.bg_color = DIM
	dim.set_content_margin_all(8)
	add_theme_stylebox_override(&"panel", dim)
	var layout := VBoxContainer.new()
	# The title plate rides the top edge of the panel.
	layout.add_theme_constant_override(&"separation", -16)
	add_child(layout)
	layout.add_child(_build_header())
	var frame := PanelContainer.new()
	frame.theme_type_variation = &"OrnatePanel"
	frame.size_flags_vertical = SIZE_EXPAND_FILL
	# Under the title plate; never z_index, which would win over the other screens (#962).
	frame.show_behind_parent = true
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(frame)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 4)
	frame.add_child(column)
	# Clear of the title plate.
	var top := MarginContainer.new()
	top.add_theme_constant_override(&"margin_top", 8)
	top.add_child(_stars)
	column.add_child(top)
	var info := Label.new()
	info.theme_type_variation = &"SmallLabel"
	info.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(info)
	_info = CostLabel.replace(info)
	_build_preview(column)
	_captures_title.theme_type_variation = &"SectionLabel"
	column.add_child(_captures_title)
	_list.add_theme_constant_override(&"separation", 6)
	column.add_child(_list)
	_gains_title.theme_type_variation = &"SectionLabel"
	column.add_child(_gains_title)
	_build_chips(column)
	var result := Label.new()
	result.theme_type_variation = &"SmallLabel"
	result.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(result)
	_result = CostLabel.replace(result)
	_build_choices(column)
	_fight_button.theme_type_variation = &"PrimaryButton"
	_fight_button.custom_minimum_size = Vector2(0, 56)
	column.add_child(_fight_button)


func _ready() -> void:
	_captures_title.text = tr("ui.campaign.captures")
	_gains_title.text = tr("ui.campaign.gains")
	_auto_button.text = tr("ui.auto.toggle")
	_team_button.text = tr("ui.campaign.team")
	_close_button.tooltip_text = tr("ui.campaign.back")
	_fight_button.pressed.connect(func() -> void: fight_requested.emit(_level_id))
	_team_button.pressed.connect(func() -> void: fight_requested.emit(_level_id))
	_sweep_button.pressed.connect(func() -> void: sweep_requested.emit(_level_id))
	_close_button.pressed.connect(func() -> void: closed.emit())
	_auto_button.toggled.connect(func(_on: bool) -> void: _show_auto())
	get_viewport().size_changed.connect(_fit_height)
	_fit_height()


func setup(loader: DataLoader, campaign: Campaign) -> void:
	_campaign = campaign
	_catalog = MonsterCatalog.load_from(loader)
	_capture = CaptureRules.load_from(loader)
	_sweep_limit = int(loader.load_table("economy")[Campaign.SWEEP_LIMIT_ID]["value"])
	_leveling = Leveling.load_from(loader)


## Shows `level_id` for `state`; `day` is today's game day, for the sweeps left.
func show_level(level_id: String, state: PlayerState, day: String) -> void:
	_level_id = level_id
	var level := _campaign.level(level_id)
	_title.text = tr("ui.campaign.level") % level["number"]
	_stars.earned = state.get_level_stars(level_id)
	_stars.queue_redraw()
	var open := _campaign.is_region_open(level["region"], state)
	var about := PackedStringArray([tr(Campaign.region_key(level["region"], open, true)),
			tr("ui.campaign.enemy_level") % level["enemy_level"]])
	if level["guardian"]:
		about.insert(0, tr("ui.campaign.guardian"))
	var lines := PackedStringArray([" · ".join(about)])
	# A Titan not yet beaten tells what its defeat brings.
	if _leveling.raising_titan(state, cap_source.call()) == level_id:
		lines.append(tr("ui.level_cap.promise")
				% _leveling.titan_cap(_leveling.titans_beaten(state) + 1))
	_info.show_cost("\n".join(lines))
	var team := state.get_team()
	var enemies: Array = level["enemies"]
	# A Guardian stands alone, as on the map.
	if level["guardian"]:
		enemies = [{"monster_id": _campaign.guardian_of(level_id)}]
	_preview.show_sides(level["region"], team, enemies, _catalog)
	_show_captures(level["captures"], state)
	_gains = _campaign.preview_gains(level_id, state)
	_stop_count()
	_result.show_cost("")
	_result.hide()
	_team_complete = team.size() == CombatLogValidator.PLAYER_TEAM_SIZE
	_auto_card.visible = state.get_level_stars(level_id) > 0
	_auto_button.visible = _auto_card.visible
	_auto_button.disabled = not _team_complete
	_auto_button.button_pressed = false
	var left := _campaign.sweeps_left(state, day)
	_sweep_button.visible = state.get_level_stars(level_id) >= Campaign.STARS_MAX
	_sweep_button.disabled = left <= 0 or team.is_empty()
	_sweep_button.text = "%s\n%s" % [tr("ui.campaign.sweep"),
			tr("ui.campaign.sweep_left") % [left, _sweep_limit]]
	# A choice not offered leaves no hole.
	_choices.visible = _auto_card.visible or _sweep_button.visible
	_show_auto()
	show()


## The chips count up what a sweep gave (the result of `Campaign.sweep`) for a moment, with a line
## for each monster or Fragments won.
func show_rewards(result: Dictionary) -> void:
	_stop_count()
	var won := {"gold": result["gold"], "souls": result["souls"], "xp": result["souls"],
			"cloth": _gains.get("cloth", 0)}
	var lines := PackedStringArray()
	for capture: Dictionary in result["captures"]:
		if capture.get("captured", false):
			var monster := tr("monster.%s.name" % capture["monster_id"])
			lines.append(tr("ui.campaign.new_monster") % monster if capture["new"]
					else tr("ui.campaign.fragments") % [monster, capture["fragments"]])
	_result.show_cost("\n".join(lines))
	_result.visible = not lines.is_empty()
	var write := func(share: float) -> void:
		for id: String in GAINS:
			(_chips[id] as Label).text = "+%d" % roundi(won[id] * share)
	write.call(1.0 if Motion.is_reduced() else 0.0)
	_swept = create_tween()
	if not Motion.is_reduced():
		_swept.tween_method(write, 0.0, 1.0, COUNT_SECONDS)
	_swept.tween_interval(SWEPT_SECONDS)
	_swept.tween_callback(_show_gains)


func get_info_text() -> String:
	return _info.get_plain()


func get_level_id() -> String:
	return _level_id


func get_capture_ids() -> Array:
	return _captures.keys()


func get_capture_text(monster_id: String) -> String:
	return "\n".join(PackedStringArray((_captures[monster_id] as Array).map(
			func(label: Label) -> String: return label.text)))


func get_gain_text(id: String) -> String:
	return (_chips[id] as Label).text


## The lines of the monsters a sweep won.
func get_result_text() -> String:
	return _result.get_plain()


func get_preview() -> FightPreview:
	return _preview


func get_team_button() -> Button:
	return _team_button


func get_auto_button() -> Button:
	return _auto_button


## True when the player chose to repeat the level by itself.
func is_auto() -> bool:
	return _auto_card.visible and _auto_button.button_pressed


func get_fight_button() -> Button:
	return _fight_button


func get_sweep_button() -> Button:
	return _sweep_button


func get_close_button() -> Button:
	return _close_button


func _build_header() -> Control:
	var header := HBoxContainer.new()
	_close_button.text = "‹"
	_close_button.custom_minimum_size = Vector2(48, 48)
	header.add_child(_close_button)
	var plate := PanelContainer.new()
	plate.theme_type_variation = &"TightCard"
	plate.custom_minimum_size = Vector2(192, 0)
	plate.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
	plate.size_flags_vertical = SIZE_SHRINK_END
	_title.theme_type_variation = &"TitleLabel"
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plate.add_child(_title)
	header.add_child(plate)
	var balance := Control.new()
	balance.custom_minimum_size = Vector2(48, 0)
	header.add_child(balance)
	return header


func _build_preview(column: Control) -> void:
	_preview.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(_preview)
	_team_button.custom_minimum_size = Vector2(96, 48)
	_team_button.set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, 4)
	_team_button.grow_horizontal = GROW_DIRECTION_BOTH
	_team_button.grow_vertical = GROW_DIRECTION_BEGIN
	_preview.set_overlay(_team_button)


func _build_chips(column: Control) -> void:
	_chip_row.add_theme_constant_override(&"separation", 6)
	column.add_child(_chip_row)
	for id: String in GAINS:
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"Plate"
		chip.size_flags_horizontal = SIZE_EXPAND_FILL
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override(&"separation", 4)
		chip.add_child(row)
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture(GAIN_ICONS[id], 24)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(icon)
		var amount := Label.new()
		amount.theme_type_variation = &"SmallLabel"
		row.add_child(amount)
		_chips[id] = amount
		_chip_row.add_child(chip)


func _build_choices(column: Control) -> void:
	_choices.add_theme_constant_override(&"separation", 6)
	column.add_child(_choices)
	_auto_card.theme_type_variation = &"SlimCard"
	_auto_card.size_flags_horizontal = SIZE_EXPAND_FILL
	SettingsCard.dress_switch(_auto_button)
	_auto_button.icon = UiIcons.texture("result_replay", 24)
	_auto_button.alignment = HORIZONTAL_ALIGNMENT_CENTER
	_auto_card.add_child(_auto_button)
	_choices.add_child(_auto_card)
	_sweep_button.size_flags_horizontal = SIZE_EXPAND_FILL
	_sweep_button.custom_minimum_size = Vector2(0, 56)
	_sweep_button.icon = UiIcons.texture("mode_expeditions", 24)
	_sweep_button.add_theme_font_size_override(&"font_size", 14)
	_choices.add_child(_sweep_button)


## The one honey button says what it does: the loop with Auto on, the team while it is not full.
func _show_auto() -> void:
	var looping := is_auto()
	_auto_card.theme_type_variation = &"HighlightCard" if looping else &"SlimCard"
	_fight_button.icon = UiIcons.texture("result_replay" if looping else "nav_adventure", 24)
	if not _team_complete:
		_fight_button.icon = null
		_fight_button.text = tr("ui.campaign.need_team") % CombatLogValidator.PLAYER_TEAM_SIZE
	else:
		_fight_button.text = tr("ui.campaign.fight_loop" if looping else "ui.campaign.fight")


func _show_gains() -> void:
	for id: String in GAINS:
		(_chips[id] as Label).text = str(_gains.get(id, 0))


func _stop_count() -> void:
	if _swept:
		_swept.kill()
	_show_gains()


func _is_short() -> bool:
	return get_viewport_rect().size.y < SHORT_SCREEN


func _fit_height() -> void:
	var short := _is_short()
	_captures_title.visible = not short
	_gains_title.visible = not short
	_stars.custom_minimum_size.y = STARS_SHORT if short else StarRow.RADIUS * 2.0 + 8.0
	_preview.monster_size = FightPreview.SIZE_SHORT if short else FightPreview.SIZE_TALL
	for portrait in _portraits:
		var side := PORTRAIT_SHORT if short else PORTRAIT_TALL
		if short and _portraits.size() > 2:
			side = PORTRAIT_CROWDED
		portrait.custom_minimum_size = Vector2.ONE * side


## One card a monster, side by side; three of them put their picture on top.
func _show_captures(ids: Array, state: PlayerState) -> void:
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_captures.clear()
	_portraits.clear()
	for id: String in ids:
		var definition := _catalog.get_def(id)
		var card := PanelContainer.new()
		card.theme_type_variation = &"SlimCard"
		card.size_flags_horizontal = SIZE_EXPAND_FILL
		_list.add_child(card)
		var row := BoxContainer.new()
		row.vertical = ids.size() > 2
		row.add_theme_constant_override(&"separation", 4)
		card.add_child(row)
		var portrait := MonsterPortrait.new()
		portrait.usual_colours = true
		portrait.size_flags_horizontal = SIZE_SHRINK_CENTER
		portrait.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(portrait)
		portrait.show_monster(id, definition.element, state.owns(id))
		_portraits.append(portrait)
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_theme_constant_override(&"separation", 2)
		row.add_child(column)
		var owned := state.owns(id)
		var chance := NumberFormat.percent(_capture.chance(definition.rarity))
		# Three cards have no room for "par victoire".
		var status := tr("ui.capture.status.owned") if owned else (
				tr("ui.capture.chance") % chance if ids.size() < 3 else "%s %%" % chance)
		var thread := state.get_thread_of_fate(id)
		var guaranteed := _capture.guaranteed_at(definition.rarity)
		var name_label := _card_line(column, tr("monster.%s.name" % id))
		var status_label := _card_line(column, status)
		if owned:
			status_label.add_theme_color_override(&"font_color", UiPalette.POPUP_HEAL)
		var bar := ProgressBar.new()
		bar.theme_type_variation = &"AmberBar"
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.max_value = guaranteed
		bar.value = thread
		column.add_child(bar)
		_captures[id] = [name_label, status_label,
				_card_line(column, tr("ui.campaign.thread") % [thread, guaranteed])]
	_fit_height()


func _card_line(column: Control, text: String) -> Label:
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_constant_override(&"line_spacing", -2)
	label.text = text
	column.add_child(label)
	return label

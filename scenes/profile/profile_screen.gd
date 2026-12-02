class_name ProfileScreen
extends ColorRect
## The Storyteller profile (E10-18), over Home: avatar and name, rank and XP, progress, and the team
## of the last daily snapshot. Display only: values come from the core and the `PlayerProfile`.

signal name_requested
signal avatar_chosen(index: int)

const DIM := Color(0, 0, 0, 0.7)
const AVATAR_SIZE := Vector2(56, 56)
const PORTRAIT_SIZE := Vector2(48, 48)
const AVATAR_COLUMNS := 5
const HOUR_SECONDS := 3600
## A monster not captured yet shows as a silhouette.
const LOCKED := Color(0.3, 0.3, 0.35, 0.7)
## The avatars not chosen are faded.
const UNCHOSEN := Color(1, 1, 1, 0.45)

var _avatars := GridContainer.new()
var _locked := Label.new()
var _state: PlayerState
var _profile: PlayerProfile
var _name_row := LabelValueRow.new()
var _name_button := Button.new()
var _rank := Label.new()
var _xp := ProgressBar.new()
var _monsters := Label.new()
var _well := Label.new()
var _stars := Label.new()
var _team := HBoxContainer.new()
var _power := Label.new()
var _updated := Label.new()
var _close_button := Button.new()
var _catalog: MonsterCatalog


func _ready() -> void:
	color = DIM
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE,
			int(ScreenTemplate.MARGIN))
	add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	var banner := HeaderBanner.new()
	banner.set_title(tr("ui.profile.title"))
	layout.add_child(banner)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	_avatars.columns = AVATAR_COLUMNS
	_avatars.size_flags_horizontal = SIZE_SHRINK_CENTER
	_avatars.add_theme_constant_override("h_separation", 8)
	_avatars.add_theme_constant_override("v_separation", 8)
	body.add_child(_avatars)
	_locked.theme_type_variation = &"SmallLabel"
	_locked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_locked.add_theme_color_override("font_color", UiPalette.GOLD)
	body.add_child(_locked)
	for index in Avatars.monsters().size():
		var button := Button.new()
		button.custom_minimum_size = AVATAR_SIZE
		button.toggle_mode = true
		Avatars.show_on(button, index)
		button.pressed.connect(_choose.bind(index))
		_avatars.add_child(button)
	body.add_child(_name_row)
	_name_button.custom_minimum_size = Vector2(0, 48)
	_name_button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	_name_button.clip_text = true
	_name_button.icon = UiIcons.texture("menu_edit", 16)
	_name_button.pressed.connect(func() -> void: name_requested.emit())
	_name_row.setup(tr("ui.name.label"), _name_button)
	_xp.show_percentage = false
	_xp.custom_minimum_size = Vector2(0, 8)
	_xp.theme_type_variation = &"EnergyBar"
	for label: Label in [_rank, _monsters, _well, _stars]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
		if label == _rank:
			body.add_child(_xp)
	body.add_child(SectionHeader.new("ui.profile.team"))
	_team.alignment = BoxContainer.ALIGNMENT_CENTER
	_team.add_theme_constant_override("separation", 8)
	body.add_child(_team)
	for label: Label in [_power, _updated]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	_updated.theme_type_variation = &"SmallLabel"
	_close_button.pressed.connect(hide)
	ScreenTemplate.add_header(layout, banner, _close_button)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_catalog = MonsterCatalog.load_from(loader)


## Without a `profile`, the avatar choice and the name are hidden.
func show_profile(state: PlayerState, profile: PlayerProfile, progress: Dictionary,
		xp_next: int, now: int) -> void:
	_state = state
	_locked.text = ""
	_avatars.visible = profile != null
	_name_row.visible = profile != null
	if profile:
		show_identity(profile)
	_rank.text = tr("ui.home.rank") % state.get_storyteller_rank()
	_xp.max_value = maxi(xp_next, 1)
	_xp.value = state.get_storyteller_xp()
	_monsters.text = tr("ui.profile.monsters") % [progress["owned"], progress["total"]]
	_well.text = tr("ui.profile.well") % progress["well_floor"]
	_stars.text = tr("ui.profile.stars") % [progress["stars"], progress["max_stars"]]
	_show_team(state.get_profile_snapshot(), now)
	show()
	move_to_front()


## The chosen avatar and the name.
func show_identity(profile: PlayerProfile) -> void:
	_profile = profile
	_name_button.text = profile.pseudo()
	for index in _avatars.get_child_count():
		var button: Button = _avatars.get_child(index)
		var chosen := index == profile.avatar()
		button.set_pressed_no_signal(chosen)
		button.modulate = Color.WHITE if chosen else UNCHOSEN
		if _state and not Avatars.is_available(_state, index):
			button.modulate = LOCKED


## Which monster to capture to take the locked avatar just tapped, "" otherwise.
func get_locked_text() -> String:
	return _locked.text


func get_avatar_count() -> int:
	return _avatars.get_child_count()


func get_avatar_button(index: int) -> Button:
	return _avatars.get_child(index)


func get_name_button() -> Button:
	return _name_button


func get_close_button() -> Button:
	return _close_button


## The monsters of the snapshot shown.
func get_team_size() -> int:
	return _team.get_child_count()


## Rank, monsters, Well, stars, power and age lines, one per line.
func get_summary_text() -> String:
	return "\n".join(PackedStringArray([_rank, _monsters, _well, _stars, _power, _updated].map(
			func(label: Label) -> String: return label.text)))


func _choose(index: int) -> void:
	if _state and not Avatars.is_available(_state, index):
		_locked.text = tr("ui.profile.avatar_locked") % tr(
				"monster.%s.name" % Avatars.monsters()[index])
		if _profile:
			show_identity(_profile)
		return
	_locked.text = ""
	# The pressed state follows the profile, set again by the owner.
	avatar_chosen.emit(index)


func _show_team(snapshot: Dictionary, now: int) -> void:
	for child in _team.get_children():
		_team.remove_child(child)
		child.queue_free()
	for id: String in snapshot["team"]:
		if not _catalog.has(id):
			continue
		var portrait := MonsterPortrait.new()
		portrait.custom_minimum_size = PORTRAIT_SIZE
		_team.add_child(portrait)
		portrait.show_monster(id, _catalog.get_def(id).element, true)
	var taken: bool = snapshot["taken_at"] > 0
	_power.visible = taken
	_power.text = tr("ui.team.power") % NumberFormat.compact(snapshot["power"])
	var hours := floori((now - snapshot["taken_at"]) / float(HOUR_SECONDS))
	if not taken:
		_updated.text = tr("ui.profile.no_team")
	elif hours < 1:
		_updated.text = tr("ui.profile.updated_now")
	else:
		_updated.text = tr("ui.profile.updated_hours") % hours

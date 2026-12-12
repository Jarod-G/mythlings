class_name ProfileScreen
extends ColorRect
## The Storyteller profile (E10-18, E10-65, E10-69), a full-height sheet over Home: an identity card
## with the big avatar (pencil: the avatar picker), the name (pencil: rename), the worn title as a
## labelled chip (a tap opens the title sheet) and the rank with its XP, then stat tiles and the team
## of the last daily snapshot. The gear opens Réglages. Display only: values
## come from the core and the `PlayerProfile`.

signal name_requested
signal avatar_chosen(index: int)
## The title to wear, "" for none (E6-42).
signal title_chosen(id: String)
signal settings_requested
## The account line's button (E14-11).
signal account_requested

const DIM := Color(0, 0, 0, 0.7)
const BIG_AVATAR := Vector2(96, 96)
const PENCIL_SIZE := Vector2(40, 40)
const AVATAR_SIZE := Vector2(56, 56)
const PORTRAIT_SIZE := Vector2(48, 48)
const AVATAR_COLUMNS := 5
## Height of the scrolling list in the title sheet.
const SHEET_LIST_HEIGHT := 288.0
const TILE_COLUMNS := 2
const HOUR_SECONDS := 3600
## A monster not captured yet shows as a silhouette.
const LOCKED := Color(0.3, 0.3, 0.35, 0.7)
## The avatars not chosen are faded.
const UNCHOSEN := Color(1, 1, 1, 0.45)
## Stat tiles: id -> [icon, caption key].
const TILES := {
	"monsters": ["nav_grimoire", "ui.profile.tile_monsters"],
	"well": ["mode_well", "ui.profile.tile_well"],
	"stars": ["mode_campaign", "ui.profile.tile_stars"],
	"titan": ["mode_titan", "ui.profile.tile_titan"],
	"days": ["mode_quests", "ui.profile.tile_days"],
}

var _card := VBoxContainer.new()
var _avatar_holder := Control.new()
var _avatar_button := Button.new()
var _pencil := Button.new()
var _picker := VBoxContainer.new()
var _avatars := GridContainer.new()
var _locked := Label.new()
var _state: PlayerState
var _profile: PlayerProfile
var _name_button := Button.new()
var _title_button := Button.new()
var _sheet := ColorRect.new()
var _sheet_list := VBoxContainer.new()
var _sheet_count := Label.new()
var _sheet_close := Button.new()
var _rank := Label.new()
var _xp := ProgressBar.new()
var _xp_text := Label.new()
var _tiles := {}
var _team := HBoxContainer.new()
var _power := Label.new()
var _updated := Label.new()
var _account_box := VBoxContainer.new()
var _account_line := GamePopup.make_line(&"SmallLabel")
var _account_button := Button.new()
var _close_button := Button.new()
var _settings_button := Button.new()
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
	body.add_theme_constant_override("separation", 12)
	scroll.add_child(body)
	_build_card(body)
	body.add_child(SectionHeader.new("ui.profile.stats"))
	_build_tiles(body)
	body.add_child(SectionHeader.new("ui.profile.team"))
	_team.alignment = BoxContainer.ALIGNMENT_CENTER
	_team.add_theme_constant_override("separation", 8)
	body.add_child(_team)
	for label: Label in [_power, _updated]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		body.add_child(label)
	_updated.theme_type_variation = &"SmallLabel"
	_account_box.add_theme_constant_override("separation", 6)
	_account_box.hide()
	_account_box.add_child(SectionHeader.new("ui.profile.account"))
	_account_box.add_child(_account_line)
	_account_button.custom_minimum_size = Vector2(0, 48)
	_account_button.pressed.connect(func() -> void: account_requested.emit())
	_account_box.add_child(_account_button)
	body.add_child(_account_box)
	_close_button.pressed.connect(hide)
	_settings_button.theme_type_variation = &"RoundButton"
	_settings_button.custom_minimum_size = Vector2(48, 48)
	_settings_button.icon = UiIcons.texture("menu_settings", 24)
	_settings_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_settings_button.tooltip_text = tr("ui.home.settings")
	_settings_button.pressed.connect(func() -> void:
		hide()
		settings_requested.emit())
	ScreenTemplate.add_header(layout, banner, _close_button, _settings_button)
	_build_sheet()
	visibility_changed.connect(func() -> void:
		if not is_visible_in_tree():
			_sheet.hide())


## The big avatar with its pencil, the picker under it, the name and the rank with its XP.
func _build_card(body: VBoxContainer) -> void:
	var identity := PanelContainer.new()
	identity.theme_type_variation = &"Card"
	body.add_child(identity)
	_card.add_theme_constant_override("separation", 6)
	identity.add_child(_card)
	var holder := _avatar_holder
	holder.custom_minimum_size = BIG_AVATAR
	holder.size_flags_horizontal = SIZE_SHRINK_CENTER
	_card.add_child(holder)
	_avatar_button.custom_minimum_size = BIG_AVATAR
	_avatar_button.size = BIG_AVATAR
	_avatar_button.tooltip_text = tr("ui.profile.change_avatar")
	_avatar_button.pressed.connect(toggle_picker)
	holder.add_child(_avatar_button)
	_pencil.theme_type_variation = &"RoundButton"
	_pencil.custom_minimum_size = PENCIL_SIZE
	_pencil.size = PENCIL_SIZE
	_pencil.position = BIG_AVATAR - PENCIL_SIZE + Vector2(8, 4)
	_pencil.icon = UiIcons.texture("menu_edit", 16)
	_pencil.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pencil.tooltip_text = tr("ui.profile.change_avatar")
	_pencil.pressed.connect(toggle_picker)
	holder.add_child(_pencil)
	_picker.hide()
	_picker.add_theme_constant_override("separation", 6)
	_card.add_child(_picker)
	var hint := Label.new()
	hint.text = tr("ui.profile.change_avatar")
	hint.theme_type_variation = &"SmallLabel"
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_picker.add_child(hint)
	_avatars.columns = AVATAR_COLUMNS
	_avatars.size_flags_horizontal = SIZE_SHRINK_CENTER
	_avatars.add_theme_constant_override("h_separation", 8)
	_avatars.add_theme_constant_override("v_separation", 8)
	_picker.add_child(_avatars)
	for index in Avatars.monsters().size():
		var button := Button.new()
		button.custom_minimum_size = AVATAR_SIZE
		button.toggle_mode = true
		Avatars.show_on(button, index)
		button.pressed.connect(_choose.bind(index))
		_avatars.add_child(button)
	_locked.theme_type_variation = &"SmallLabel"
	_locked.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_locked.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_locked.add_theme_color_override("font_color", UiPalette.GOLD)
	_picker.add_child(_locked)
	_name_button.flat = true
	_name_button.custom_minimum_size = Vector2(0, 48)
	_name_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_name_button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	_name_button.theme_type_variation = &"GhostButton"
	_name_button.icon = UiIcons.texture("menu_edit", 16)
	_name_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_name_button.tooltip_text = tr("ui.name.label")
	_name_button.pressed.connect(func() -> void: name_requested.emit())
	_card.add_child(_name_button)
	_build_titles(_card)
	_rank.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_rank.theme_type_variation = &"SectionLabel"
	_card.add_child(_rank)
	var xp_line := HBoxContainer.new()
	xp_line.add_theme_constant_override("separation", 6)
	_card.add_child(xp_line)
	var xp_icon := TextureRect.new()
	xp_icon.texture = UiIcons.texture("xp_storyteller", 16)
	xp_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	xp_line.add_child(xp_icon)
	_xp.show_percentage = false
	_xp.custom_minimum_size = Vector2(0, 8)
	_xp.size_flags_horizontal = SIZE_EXPAND_FILL
	_xp.size_flags_vertical = SIZE_SHRINK_CENTER
	_xp.theme_type_variation = &"EnergyBar"
	xp_line.add_child(_xp)
	_xp_text.theme_type_variation = &"SmallLabel"
	xp_line.add_child(_xp_text)


## The worn title as a labelled chip under the name, and what it is for; a tap opens the title sheet.
func _build_titles(parent: VBoxContainer) -> void:
	_title_button.custom_minimum_size = Vector2(0, 48)
	_title_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_title_button.theme_type_variation = &"GhostButton"
	_title_button.icon = UiIcons.texture("menu_edit", 16)
	_title_button.icon_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_title_button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	_title_button.tooltip_text = tr("ui.title.helper")
	_title_button.pressed.connect(open_titles)
	parent.add_child(_title_button)
	var helper := Label.new()
	helper.text = tr("ui.title.helper")
	helper.theme_type_variation = &"SmallLabel"
	helper.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	helper.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	parent.add_child(helper)


## The title sheet: a bottom panel over a dimmed screen. A tap on the dim, or "Fermer", closes it.
func _build_sheet() -> void:
	_sheet.color = DIM
	_sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_sheet.hide()
	_sheet.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			close_titles())
	add_child(_sheet)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE,
			int(ScreenTemplate.MARGIN))
	panel.grow_vertical = GROW_DIRECTION_BEGIN
	_sheet.add_child(panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	column.add_child(head)
	var heading := Label.new()
	heading.text = tr("ui.title.sheet")
	heading.theme_type_variation = &"SectionLabel"
	heading.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(heading)
	_sheet_count.theme_type_variation = &"SmallLabel"
	head.add_child(_sheet_count)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.custom_minimum_size = Vector2(0, SHEET_LIST_HEIGHT)
	column.add_child(scroll)
	_sheet_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_sheet_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_sheet_list)
	_sheet_close.text = tr("ui.account.close")
	_sheet_close.custom_minimum_size = Vector2(0, 48)
	_sheet_close.pressed.connect(close_titles)
	column.add_child(_sheet_close)


## Icon, value and caption tiles, two per row.
func _build_tiles(body: VBoxContainer) -> void:
	var grid := GridContainer.new()
	grid.columns = TILE_COLUMNS
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for id: String in TILES:
		var tile := PanelContainer.new()
		tile.theme_type_variation = &"Card"
		tile.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(tile)
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		tile.add_child(row)
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture(TILES[id][0], 24)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		row.add_child(icon)
		var texts := VBoxContainer.new()
		texts.add_theme_constant_override("separation", 0)
		texts.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(texts)
		var value := Label.new()
		value.theme_type_variation = &"SectionLabel"
		texts.add_child(value)
		var caption := Label.new()
		caption.text = tr(TILES[id][1])
		caption.theme_type_variation = &"SmallLabel"
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(caption)
		_tiles[id] = value


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_catalog = MonsterCatalog.load_from(loader)


## Without a `profile`, the avatar choice and the name are hidden.
func show_profile(state: PlayerState, profile: PlayerProfile, progress: Dictionary,
		xp_next: int, now: int) -> void:
	_state = state
	_locked.text = ""
	_picker.hide()
	_avatar_holder.visible = profile != null
	_name_button.visible = profile != null
	if profile:
		show_identity(profile)
	_show_titles(state, now)
	_rank.text = tr("ui.home.rank") % state.get_storyteller_rank()
	_xp.max_value = maxi(xp_next, 1)
	_xp.value = state.get_storyteller_xp()
	_xp_text.text = tr("ui.profile.xp") % [state.get_storyteller_xp(), xp_next]
	_tiles["monsters"].text = "%d / %d" % [progress["owned"], progress["total"]]
	_tiles["well"].text = str(progress["well_floor"])
	_tiles["stars"].text = "%d / %d" % [progress["stars"], progress["max_stars"]]
	_tiles["titan"].text = NumberFormat.compact(state.get_titan()["best"])
	_tiles["days"].text = str(state.get_calendar()["days"])
	_show_team(state.get_profile_snapshot(), now)
	show()
	move_to_front()


## Whether the progress is tied to an email; nothing without a server.
func show_account(link: AccountLink) -> void:
	_account_box.visible = link != null
	if link == null:
		return
	var linked := link.is_linked()
	_account_line.text = tr("ui.account.linked") % link.masked_email() if linked \
			else tr("ui.account.unlinked")
	_account_button.text = tr("ui.account.manage" if linked else "ui.account.secure")


func get_account_text() -> String:
	return _account_line.text if _account_box.visible else ""


func get_account_button() -> Button:
	return _account_button


## The chosen avatar and the name.
func show_identity(profile: PlayerProfile) -> void:
	_profile = profile
	_name_button.text = profile.pseudo()
	Avatars.show_on(_avatar_button, profile.avatar())
	for index in _avatars.get_child_count():
		var button: Button = _avatars.get_child(index)
		var chosen := index == profile.avatar()
		button.set_pressed_no_signal(chosen)
		button.modulate = Color.WHITE if chosen else UNCHOSEN
		if _state and not Avatars.is_available(_state, index):
			button.modulate = LOCKED


## Opens or closes the avatar picker under the big avatar.
func toggle_picker() -> void:
	_picker.visible = not _picker.visible
	_locked.text = ""


func is_picker_open() -> bool:
	return _picker.visible


## Which monster to capture to take the locked avatar just tapped, "" otherwise.
func get_locked_text() -> String:
	return _locked.text


func get_avatar_count() -> int:
	return _avatars.get_child_count()


func get_avatar_button(index: int) -> Button:
	return _avatars.get_child(index)


## The big avatar of the card.
func get_current_avatar() -> Button:
	return _avatar_button


func get_pencil_button() -> Button:
	return _pencil


func get_name_button() -> Button:
	return _name_button


func get_close_button() -> Button:
	return _close_button


func get_settings_button() -> Button:
	return _settings_button


## The monsters of the snapshot shown.
func get_team_size() -> int:
	return _team.get_child_count()


## Rank, XP, "caption : value" of each tile, power and age, one per line.
func get_summary_text() -> String:
	var lines := PackedStringArray([_rank.text, _xp_text.text])
	for id: String in TILES:
		lines.append("%s : %s" % [tr(TILES[id][1]), _tiles[id].text])
	lines.append_array([_power.text, _updated.text])
	return "\n".join(lines)


## The worn title on its chip, and the sheet rows: the worn title marked, the owned ones next, then the
## locked ones with their goal and how far the player is.
func _show_titles(state: PlayerState, now: int) -> void:
	var worn: String = state.get_titles()["worn"]
	var has_title := TitleTag.is_known(worn)
	_title_button.text = tr("ui.title.chip") % TitleTag.name_of(worn) if has_title \
			else tr("ui.title.choose")
	_title_button.add_theme_color_override("font_color",
			TitleTag.color_of(worn) if has_title else UiPalette.GOLD)
	for child in _sheet_list.get_children():
		_sheet_list.remove_child(child)
		child.queue_free()
	var rows := TitleTag.titles().items()
	var owned := 0
	for row: Dictionary in rows:
		if state.owns_title(row["id"]):
			owned += 1
	_sheet_count.text = tr("ui.title.count") % [owned, rows.size()]
	_add_row(tr("ui.title.wear_none"), worn == "", UiPalette.TEXT, func() -> void: title_chosen.emit(""))
	for row: Dictionary in rows:
		if state.owns_title(row["id"]):
			_add_title_row(row["id"], worn)
	for row: Dictionary in rows:
		if not state.owns_title(row["id"]):
			_add_locked_row(row["id"], state, now)


func _add_title_row(id: String, worn: String) -> void:
	var button := _add_row(TitleTag.name_of(id), id == worn, TitleTag.color_of(id),
			func() -> void: title_chosen.emit(id))
	if id == worn:
		button.text += "  ·  " + tr("ui.title.worn")


## A row of the sheet; the worn one has a check.
func _add_row(text: String, is_worn: bool, color: Color, on_press: Callable) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 48)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	button.text = text
	button.toggle_mode = true
	button.button_pressed = is_worn
	button.add_theme_color_override("font_color", color)
	button.add_theme_color_override("font_pressed_color", color)
	if is_worn:
		button.icon = UiIcons.texture("menu_mark_on", 16)
	button.pressed.connect(on_press)
	_sheet_list.add_child(button)
	return button


func _add_locked_row(id: String, state: PlayerState, now: int) -> void:
	var goal := TitleTag.condition_of(id)
	var progress := TitleTag.titles().progress(state, id, now)
	if progress["need"] > 1:
		goal += "  (%s)" % (tr("ui.title.progress") % [progress["have"], progress["need"]])
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, 56)
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.auto_translate_mode = AUTO_TRANSLATE_MODE_DISABLED
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.text = "%s\n%s" % [TitleTag.name_of(id), goal]
	button.icon = UiIcons.texture("lock", 16)
	button.add_theme_color_override("font_color", UiPalette.TEXT_DIM)
	button.modulate.a = 0.75
	_sheet_list.add_child(button)


## Opens the title sheet.
func open_titles() -> void:
	_sheet.show()
	_sheet.move_to_front()


func close_titles() -> void:
	_sheet.hide()


func get_title_button() -> Button:
	return _title_button


func is_title_list_open() -> bool:
	return _sheet.visible


func get_title_close_button() -> Button:
	return _sheet_close


func get_title_count_text() -> String:
	return _sheet_count.text


## The sheet's tap-outside layer.
func get_title_dim() -> Control:
	return _sheet


## The rows of the title sheet: "none", the owned titles, then the locked ones.
func get_title_rows() -> Array[Button]:
	var rows: Array[Button] = []
	rows.assign(_sheet_list.get_children())
	return rows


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

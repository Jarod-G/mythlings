class_name PlayerPopup
extends GamePopup
## The public profile of a leaderboard player (E6-43): avatar, name, rank, Mythlings captured and
## team, and their Conteur with the gear worn (E16-17): a tap on the Conteur lists it. A tap outside or "Fermer" closes it; the player's own also offers "Modifier". Display only.

signal edit_requested

const PORTRAIT_SIZE := Vector2(52, 52)
## The island at 2x: two thirds of its 3x.
const ISLET_SCALE := 2.0 / 3.0
const STAGE_HEIGHT := 188.0
const ROW_ICON := 30.0
## The height of the strip of their camp (#780).
const CAMP_HEIGHT := 130.0

var _identity := IdentityCard.new()
var _camp := TextureRect.new()
## Shows the top of the picture: the roofs stay whole, the ground is cut.
var _camp_strip := Control.new()
var _camps: CampStages
var _avatar := TextureRect.new()
var _name := GamePopup.make_line(&"SectionLabel")
## The worn title (E6-42), hidden without one.
var _title_line := GamePopup.make_line(&"SmallLabel")
var _info := GamePopup.make_line()
## The Arena grade of this season, hidden when unknown.
var _grade_row := HBoxContainer.new()
var _grade_emblem := GradeEmblem.new("", 20.0)
var _grade_line := GamePopup.make_line(&"SmallLabel")
var _team := HBoxContainer.new()
var _stage := Control.new()
var _islet := StorytellerIslet.new()
var _gear_list := VBoxContainer.new()
var _stage_button := Button.new()
var _gear: StorytellerGear
var _edit: Button
var _catalog: MonsterCatalog


func _init() -> void:
	super()
	# The name under the avatar is the heading.
	_title.hide()
	_avatar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_avatar.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_identity.avatar.add_child(_avatar)
	_team.alignment = BoxContainer.ALIGNMENT_CENTER
	_team.add_theme_constant_override("separation", 4)
	# A name is the player's own text: never translated.
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	_build_stage()
	for line: Label in [_name, _title_line, _info]:
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		_identity.column.add_child(line)
	_grade_row.add_theme_constant_override("separation", 6)
	_grade_row.add_child(_grade_emblem)
	_grade_line.autowrap_mode = TextServer.AUTOWRAP_OFF
	_grade_row.add_child(_grade_line)
	_grade_row.hide()
	_identity.column.add_child(_grade_row)
	_camp_strip.custom_minimum_size.y = CAMP_HEIGHT
	_camp_strip.clip_contents = true
	_camp_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_camp_strip.resized.connect(func() -> void:
		_camp.size = Vector2(_camp_strip.size.x, roundf(_camp_strip.size.x / 1.5)))
	_camp_strip.add_child(_camp)
	_camp.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_camp.stretch_mode = TextureRect.STRETCH_SCALE
	_camp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	for control: Control in [_camp_strip, _identity, _stage, _team]:
		add_content(control)
	_edit = add_button("", true)
	_edit.pressed.connect(func() -> void:
		hide()
		edit_requested.emit())
	add_button("").pressed.connect(hide)
	hide()


func _ready() -> void:
	_catalog = MonsterCatalog.load_from(DataLoader.new())
	_gear = StorytellerGear.load_from(DataLoader.new())
	_camps = CampStages.load_from(DataLoader.new())
	_edit.text = tr("ui.player.edit")
	get_button(1).text = tr("ui.player.close")


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and button.button_index == MOUSE_BUTTON_LEFT and not button.pressed:
		hide()


func show_loading(pseudo: String, own: bool) -> void:
	_clear(pseudo, own)
	_info.text = tr("ui.leaderboard.loading")
	show()


## `profile` as `PublicProfiles.fetch` gives it.
func show_profile(profile: Dictionary) -> void:
	_clear(_name.text, _edit.visible)
	if not profile["ok"]:
		_info.text = tr("ui.player.unavailable")
		return
	if profile["pseudo"] != "":
		_name.text = profile["pseudo"]
	TitleTag.apply(_title_line, profile.get("title_id", ""))
	_avatar.texture = Avatars.texture(profile["avatar"])
	_avatar.show()
	_camp.texture = load(ProfileScreen.BANNER % _camps.stage_of(int(profile["rank"])))
	_camp_strip.show()
	_info.text = "%s\n%s" % [tr("ui.home.rank") % profile["rank"],
			tr("ui.player.captured") % [profile["captured"], Avatars.monsters().size()]]
	for unit: Dictionary in profile["team"]:
		if not _catalog.has(unit["id"]):
			continue
		var column := VBoxContainer.new()
		var portrait := MonsterPortrait.new()
		portrait.usual_colours = true
		portrait.custom_minimum_size = PORTRAIT_SIZE
		column.add_child(portrait)
		var level := GamePopup.make_line(&"SmallLabel")
		level.autowrap_mode = TextServer.AUTOWRAP_OFF
		level.text = tr("ui.player.level") % unit["level"]
		column.add_child(level)
		_team.add_child(column)
		portrait.show_monster(unit["id"], _catalog.get_def(unit["id"]).element, true)
	_show_storyteller(profile.get("storyteller", {}))


## `standing` is `ArenaSession.standing_of`, {} to show nothing.
func show_grade(standing: Dictionary) -> void:
	_grade_row.visible = not standing.is_empty()
	if _grade_row.visible:
		_grade_emblem.show_grade(standing["grade"])
		_grade_line.text = tr("ui.arena.profile_line") % [
				tr("ui.arena.grade.%s" % standing["grade"]), standing["rating"]]


func get_grade_text() -> String:
	return _grade_line.text if _grade_row.visible else ""


func _build_stage() -> void:
	_stage.custom_minimum_size = Vector2(StorytellerIslet.SIZE.x * ISLET_SCALE, STAGE_HEIGHT)
	_islet.scale = Vector2(ISLET_SCALE, ISLET_SCALE)
	_gear_list.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gear_list.alignment = BoxContainer.ALIGNMENT_CENTER
	_gear_list.add_theme_constant_override("separation", 2)
	_gear_list.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stage_button.flat = true
	_stage_button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stage_button.pressed.connect(func() -> void:
		_islet.visible = not _islet.visible
		_gear_list.visible = not _islet.visible)
	_stage.resized.connect(func() -> void:
		_islet.position.x = roundf((_stage.size.x - StorytellerIslet.SIZE.x * ISLET_SCALE) / 2.0))
	_stage.add_child(_islet)
	_stage.add_child(_gear_list)
	_stage.add_child(_stage_button)


## `storyteller` as `PublicProfiles.fetch` gives it, {} to show nothing. A model the game does not
## know, or in the wrong slot, is not worn.
func _show_storyteller(storyteller: Dictionary) -> void:
	_stage.visible = not storyteller.is_empty()
	if storyteller.is_empty():
		return
	var equipped := {}
	for slot: String in PlayerState.GEAR_SLOTS:
		var key: Variant = storyteller["equipped"].get(slot)
		if key != null and _gear.slot_of(str(key).get_slice(":", 0)) != slot:
			key = null
		equipped[slot] = key
		if key != null:
			_gear_list.add_child(_gear_row(slot, key))
	_islet.set_look(storyteller["look"])
	_islet.set_equipped(equipped)
	_islet.set_aura(_gear.aura_rarity(equipped))


func _gear_row(slot: String, key: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var parts := key.split(":")
	# No "+N" badge: it would hide an icon this small, and the line says it.
	var icon := ItemIcon.new(slot, parts[0], parts[1])
	var plus := int(parts[2])
	icon.custom_minimum_size = Vector2(ROW_ICON, ROW_ICON)
	row.add_child(icon)
	var line := GamePopup.make_line(&"SmallLabel")
	line.autowrap_mode = TextServer.AUTOWRAP_OFF
	line.text = "%s · %s%s" % [tr("gear.%s.name" % icon.model), tr("gear.rarity.%s" % icon.rarity),
			" +%d" % plus if plus > 0 else ""]
	row.add_child(line)
	return row


func get_islet() -> StorytellerIslet:
	return _islet


func is_storyteller_shown() -> bool:
	return _stage.visible


func get_stage_button() -> Button:
	return _stage_button


## The lines of the worn items, shown or not.
func get_gear_lines() -> PackedStringArray:
	var lines := PackedStringArray()
	for row in _gear_list.get_children():
		lines.append((row.get_child(1) as Label).text)
	return lines


## The picture of their camp, "" while none shows.
func get_camp_art() -> String:
	return _camp.texture.resource_path if _camp_strip.visible and _camp.texture else ""


func get_title_text() -> String:
	return _title_line.text if _title_line.visible else ""


func get_name_text() -> String:
	return _name.text


func get_info_text() -> String:
	return _info.text


func get_team_size() -> int:
	return _team.get_child_count()


func get_edit_button() -> Button:
	return _edit


func _clear(pseudo: String, own: bool) -> void:
	_grade_row.hide()
	_name.text = pseudo
	_title_line.visible = false
	_avatar.hide()
	_camp_strip.hide()
	_edit.visible = own
	_stage.hide()
	_islet.show()
	_gear_list.hide()
	for row in _gear_list.get_children():
		_gear_list.remove_child(row)
		row.queue_free()
	for child in _team.get_children():
		_team.remove_child(child)
		child.queue_free()

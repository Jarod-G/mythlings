class_name PlayerPopup
extends GamePopup
## The public profile of a leaderboard player (E6-43): avatar, name, rank, Mythlings captured and
## team. A tap outside or "Fermer" closes it; the player's own also offers "Modifier". Display only.

signal edit_requested

const AVATAR_SIZE := Vector2(96, 96)
const PORTRAIT_SIZE := Vector2(52, 52)

var _avatar := TextureRect.new()
var _name := GamePopup.make_line(&"TitleLabel")
## The worn title (E6-42), hidden without one.
var _title_line := GamePopup.make_line(&"SmallLabel")
var _info := GamePopup.make_line()
var _team := HBoxContainer.new()
var _edit: Button
var _catalog: MonsterCatalog


func _init() -> void:
	super()
	# The name under the avatar is the heading.
	_title.hide()
	_avatar.custom_minimum_size = AVATAR_SIZE
	_avatar.size_flags_horizontal = SIZE_SHRINK_CENTER
	_avatar.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_avatar.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_team.alignment = BoxContainer.ALIGNMENT_CENTER
	_team.add_theme_constant_override("separation", 4)
	# A name is the player's own text: never translated.
	_name.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
	for control: Control in [_avatar, _name, _title_line, _info, _team]:
		add_content(control)
	_edit = add_button("", true)
	_edit.pressed.connect(func() -> void:
		hide()
		edit_requested.emit())
	add_button("").pressed.connect(hide)
	hide()


func _ready() -> void:
	_catalog = MonsterCatalog.load_from(DataLoader.new())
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
	_info.text = "%s\n%s" % [tr("ui.home.rank") % profile["rank"],
			tr("ui.player.captured") % [profile["captured"], Avatars.monsters().size()]]
	for unit: Dictionary in profile["team"]:
		if not _catalog.has(unit["id"]):
			continue
		var column := VBoxContainer.new()
		var portrait := MonsterPortrait.new()
		portrait.custom_minimum_size = PORTRAIT_SIZE
		column.add_child(portrait)
		var level := GamePopup.make_line(&"SmallLabel")
		level.autowrap_mode = TextServer.AUTOWRAP_OFF
		level.text = tr("ui.player.level") % unit["level"]
		column.add_child(level)
		_team.add_child(column)
		portrait.show_monster(unit["id"], _catalog.get_def(unit["id"]).element, true)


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
	_name.text = pseudo
	_title_line.visible = false
	_avatar.hide()
	_edit.visible = own
	for child in _team.get_children():
		_team.remove_child(child)
		child.queue_free()

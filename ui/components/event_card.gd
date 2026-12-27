class_name EventCard
extends Button
## One event of the Événements tab (E17-1, #719), compact: its art at left (boss or icon), name, one
## line (subject and state), a thin progress bar when there is one, an "À faire" tag while something
## waits, a check when done for the period, a lock when locked. Display only.

const HEIGHT := 80
const ART := Vector2(64, 64)
## Smaller than the screen title, so that the name stays on one line.
const TITLE_SIZE := 18
const BAR_HEIGHT := 6
const DIMMED := Color(1, 1, 1, 0.6)
const MARGIN := 8.0
const MARK_SIZE := 24.0

var _portrait := MonsterPortrait.new()
var _icon := TextureRect.new()
var _emblem := GradeEmblem.new()
var _name := _text(&"TitleLabel")
var _line := _text(&"SmallLabel")
var _bar := ProgressBar.new()
var _check := TextureRect.new()
var _lock := Badge.new()
var _tag := PanelContainer.new()


func _init() -> void:
	custom_minimum_size = Vector2(0, HEIGHT)
	var row := HBoxContainer.new()
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.set_anchors_preset(PRESET_FULL_RECT)
	row.offset_left = MARGIN
	row.offset_right = -MARGIN
	row.add_theme_constant_override("separation", int(MARGIN))
	add_child(row)
	var art := Control.new()
	art.custom_minimum_size = ART
	art.size_flags_vertical = SIZE_SHRINK_CENTER
	art.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(art)
	for picture: Control in [_portrait, _icon]:
		picture.set_anchors_preset(PRESET_FULL_RECT)
		picture.mouse_filter = MOUSE_FILTER_IGNORE
		art.add_child(picture)
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_emblem.set_anchors_preset(PRESET_FULL_RECT)
	_emblem.hide()
	art.add_child(_emblem)
	var box := VBoxContainer.new()
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 2)
	row.add_child(box)
	_name.add_theme_font_size_override("font_size", TITLE_SIZE)
	_name.size_flags_horizontal = SIZE_EXPAND_FILL
	_line.add_theme_color_override("font_color", UiPalette.TEXT)
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_line.clip_text = false
	var head := HBoxContainer.new()
	head.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(head)
	head.add_child(_name)
	head.add_child(_build_tag())
	box.add_child(_line)
	_bar.custom_minimum_size = Vector2(0, BAR_HEIGHT)
	_bar.show_percentage = false
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(_bar)
	_check.texture = UiIcons.texture("menu_mark_on", int(MARK_SIZE))
	_check.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	for mark: Control in [_check, _lock]:
		mark.mouse_filter = MOUSE_FILTER_IGNORE
		mark.set_anchors_preset(PRESET_TOP_RIGHT)
		mark.offset_left = -MARK_SIZE - 4.0
		mark.offset_right = -4.0
		mark.offset_top = 4.0
		add_child(mark)
	_lock.show_lock()
	# A Button does not size to its children: the card grows with them.
	row.minimum_size_changed.connect(func() -> void:
		custom_minimum_size.y = maxf(HEIGHT, row.get_combined_minimum_size().y + MARGIN))


## `info`: {title, subject, line, status (EventBoard.STATUSES), alert, progress, total, boss_id,
## element, art (icon id), grade (Arena emblem in place of the art)}.
func show_event(info: Dictionary) -> void:
	var status: String = info["status"]
	var locked := status == "locked"
	_name.text = info["title"]
	_line.text = " · ".join(PackedStringArray([info["subject"], info["line"]].filter(
			func(part: String) -> bool: return part != "")))
	_bar.visible = info["total"] > 0
	_bar.max_value = maxi(info["total"], 1)
	_bar.value = info["progress"]
	_portrait.visible = info["boss_id"] != ""
	_icon.visible = not _portrait.visible
	if _portrait.visible:
		_portrait.usual_colours = true
		_portrait.rare_preview = info.get("rare", false)
		_portrait.show_monster(info["boss_id"], info["element"], not locked)
		_portrait.modulate = BossStage.LOCKED_TINT if locked else Color.WHITE
	else:
		_icon.texture = UiIcons.texture(info["art"], int(MARK_SIZE))
	_emblem.visible = info.get("grade", "") != ""
	if _emblem.visible:
		_emblem.show_grade(info["grade"])
		_icon.visible = false
	disabled = locked or status == "soon" or info.get("disabled", false)
	_check.visible = status == "done"
	_lock.visible = locked
	_tag.visible = info["alert"]
	for child: Control in [_portrait, _icon, _name, _line, _bar]:
		child.self_modulate = DIMMED if status == "done" or status == "soon" else Color.WHITE


func get_portrait() -> MonsterPortrait:
	return _portrait


func get_line() -> Label:
	return _line


func get_progress() -> ProgressBar:
	return _bar


func has_alert() -> bool:
	return _tag.visible


func is_marked_done() -> bool:
	return _check.visible


func is_marked_locked() -> bool:
	return _lock.visible


## Name, subject and state.
func get_info_text() -> String:
	return _name.text if _line.text == "" else "%s\n%s" % [_name.text, _line.text]


func _build_tag() -> PanelContainer:
	var style := StyleBoxFlat.new()
	style.bg_color = UiPalette.GOLD
	style.set_corner_radius_all(6)
	style.content_margin_left = 6
	style.content_margin_right = 6
	_tag.add_theme_stylebox_override(&"panel", style)
	_tag.mouse_filter = MOUSE_FILTER_IGNORE
	_tag.size_flags_vertical = SIZE_SHRINK_CENTER
	var text := Label.new()
	text.theme_type_variation = &"SmallLabel"
	text.text = "ui.events.waiting"
	text.add_theme_color_override("font_color", ScreenBanner.BACKGROUND)
	text.add_theme_constant_override("outline_size", 0)
	_tag.add_child(text)
	_tag.hide()
	return _tag


static func _text(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.clip_text = true
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

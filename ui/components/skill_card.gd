class_name SkillCard
extends PanelContainer
## A skill as a chunky card (E10-22): the icon of its kind, its name, one line of effect and its
## numbers as chips; an ultimate glows gold. Compact: icon and name only. A tap tells everything.
## Display only: the numbers come from `SkillInfo.describe`.

const ICON_SIDE := 24
const MARGIN := 8
const RADIUS := 8
const GLOW := 6
## A finger that moved further than this was scrolling.
const TAP_SLOP := 8.0

var _icon := TextureRect.new()
var _name := Label.new()
var _line := Label.new()
var _chips := HFlowContainer.new()
var _full := ""
var _pressed_at := Vector2.INF


func _init() -> void:
	mouse_filter = MOUSE_FILTER_PASS
	custom_minimum_size = Vector2(0, 48)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", MARGIN)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(row)
	_icon.custom_minimum_size = Vector2.ONE * ICON_SIDE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_icon.size_flags_vertical = SIZE_SHRINK_CENTER
	_icon.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(_icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(column)
	_line.theme_type_variation = &"SmallLabel"
	for label: Label in [_name, _line]:
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	_chips.mouse_filter = MOUSE_FILTER_IGNORE
	_chips.add_theme_constant_override("h_separation", 4)
	_chips.add_theme_constant_override("v_separation", 4)
	column.add_child(_chips)


## The skill `skill_id`, described by `SkillInfo.describe`.
func show_skill(skill_id: String, skill: Dictionary, compact := false) -> void:
	var title := tr("skill.%s.name" % skill_id)
	var description := tr("skill.%s.description" % skill_id)
	_show(skill["kind"], title, "" if compact else description)
	var chips := _chip_texts(skill)
	_full = "%s\n%s" % [description, " · ".join(chips)]
	_set_chips(PackedStringArray() if compact else chips)


## What a kind of skill is ("passive", "ultimate" or "attack"), for the Book.
func show_kind(kind: String) -> void:
	_show(kind, tr("ui.skill.%s" % kind), tr("ui.skill.%s.about" % kind))
	_full = _line.text
	_set_chips(PackedStringArray())


func tap() -> InfoTooltip:
	return InfoTooltip.show_text(self, _name.text, _full)


func get_name_text() -> String:
	return _name.text


func get_line_text() -> String:
	return _line.text


func get_chip_texts() -> PackedStringArray:
	return PackedStringArray(_chips.get_children().map(
			func(chip: Node) -> String: return chip.get_child(0).text))


func is_glowing() -> bool:
	return (get_theme_stylebox("panel") as StyleBoxFlat).shadow_size > 0


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_pressed_at = button.global_position
	elif button.global_position.distance_to(_pressed_at) <= TAP_SLOP:
		tap()


func _show(kind: String, title: String, line: String) -> void:
	_icon.texture = UiIcons.texture("skill_%s" % kind, ICON_SIDE)
	_name.text = title
	_line.text = line
	_line.visible = line != ""
	add_theme_stylebox_override("panel", _frame(kind == SkillInfo.ULTIMATE))


static func _frame(ultimate: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PANEL_LIGHT
	# Flat like the sheet's other blocks; only an ultimate is framed.
	box.border_color = UiPalette.GOLD
	box.set_border_width_all(3 if ultimate else 0)
	box.set_corner_radius_all(RADIUS)
	box.set_content_margin_all(MARGIN)
	if ultimate:
		box.shadow_color = Color(UiPalette.GOLD, 0.35)
		box.shadow_size = GLOW
	return box


func _set_chips(texts: PackedStringArray) -> void:
	for chip in _chips.get_children():
		_chips.remove_child(chip)
		chip.queue_free()
	for text in texts:
		var chip := PanelContainer.new()
		chip.theme_type_variation = &"Chip"
		chip.mouse_filter = MOUSE_FILTER_IGNORE
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.text = text
		chip.add_child(label)
		_chips.add_child(chip)
	_chips.visible = not texts.is_empty()


## The effects, then who they reach and, for an ultimate, the energy it takes.
func _chip_texts(skill: Dictionary) -> PackedStringArray:
	var texts := PackedStringArray()
	for effect: Dictionary in skill["effects"]:
		var amount := String.num(effect["amount"], 1).trim_suffix(".0").replace(".", ",")
		texts.append(tr("ui.skill.effect.%s" % effect["type"]) % amount)
	if skill["shape"] == "self":
		texts.append(tr("ui.skill.shape.self"))
	else:
		texts.append("%s · %s" % [tr("ui.skill.side.%s" % skill["side"]),
				tr("ui.skill.shape.%s" % skill["shape"])])
	if skill["energy"] > 0:
		texts.append(tr("ui.skill.energy") % skill["energy"])
	return texts

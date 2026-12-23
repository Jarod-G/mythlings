class_name EnemySheet
extends ColorRect
## What a tap on an enemy of the placement opens: its name, level and skills. Display only.

const MARGIN := 16

var _name := Label.new()
var _cards := VBoxContainer.new()
var _close := Button.new()
var _info: SkillInfo
var _rows := {}


func _init() -> void:
	color = Color(0, 0, 0, 0.6)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE, PRESET_MODE_MINSIZE, MARGIN)
	card.grow_vertical = GROW_DIRECTION_BEGIN
	add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	card.add_child(box)
	_name.theme_type_variation = &"SectionLabel"
	_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_name)
	_cards.add_theme_constant_override(&"separation", 6)
	box.add_child(_cards)
	_close.custom_minimum_size = Vector2(0, 48)
	_close.pressed.connect(hide)
	box.add_child(_close)


func show_enemy(monster_id: String, level: int) -> void:
	if _info == null:
		var loader := DataLoader.new()
		_info = SkillInfo.load_from(loader)
		_rows = loader.load_table("monsters")
	_close.text = tr("ui.letter.close")
	_name.text = "%s · %s" % [tr("monster.%s.name" % monster_id), tr("ui.placement.level") % level]
	for card in _cards.get_children():
		_cards.remove_child(card)
		card.queue_free()
	for key: String in ["passive_id", "ultimate_id"]:
		var skill_id: String = _rows.get(monster_id, {}).get(key, "")
		if skill_id != "" and not _info.describe(skill_id).is_empty():
			var card := SkillCard.new()
			_cards.add_child(card)
			card.show_skill(skill_id, _info.describe(skill_id))
	# A wild enemy without a skill of its own only hits.
	if _cards.get_child_count() == 0:
		var card := SkillCard.new()
		_cards.add_child(card)
		card.show_kind("attack")
	show()


func get_title_text() -> String:
	return _name.text


func get_cards() -> Array[Node]:
	return _cards.get_children()

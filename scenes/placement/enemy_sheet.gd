class_name EnemySheet
extends PanelContainer
## What a tap on an enemy of the placement opens: its name, level and skills, in the same bottom
## sheet as the orders. Display only.

const MARGIN := 8.0

var _name := Label.new()
var _cards := VBoxContainer.new()
var _close := Button.new()
var _info: SkillInfo
var _rows := {}


func _init() -> void:
	theme_type_variation = &"Card"
	set_anchors_preset(PRESET_BOTTOM_WIDE)
	offset_left = MARGIN
	offset_right = -MARGIN
	offset_bottom = -MARGIN
	grow_vertical = GROW_DIRECTION_BEGIN
	hide()
	var box := VBoxContainer.new()
	box.add_theme_constant_override(&"separation", 8)
	add_child(box)
	_name.theme_type_variation = &"TitleLabel"
	_name.add_theme_font_size_override(&"font_size", PlacementScreen.TITLE_SIZE)
	_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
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

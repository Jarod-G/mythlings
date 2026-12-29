class_name HeartLine
extends PanelContainer
## A heart gained, on the result (`friendship_result.png`): portrait, "vous fait plus
## confiance", the hearts with the new one filling. Display only.

var _portrait := MonsterPortrait.new()
var _name := Label.new()
var _line := Label.new()
var _hearts := HeartsRow.new()


func _init() -> void:
	theme_type_variation = &"Card"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	_portrait.custom_minimum_size = Vector2(32, 32)
	row.add_child(_portrait)
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.add_theme_constant_override(&"separation", 0)
	row.add_child(texts)
	for label: Label in [_name, _line]:
		label.theme_type_variation = &"SmallLabel"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		texts.add_child(label)
	_line.add_theme_color_override(&"font_color", Color("f2a0b4"))
	row.add_child(_hearts)
	hide()


## `best` is `Friendship.best_of`; {} hides the line.
func show_gain(best: Dictionary, element: String) -> void:
	visible = not best.is_empty()
	if best.is_empty():
		return
	var id: String = best["monster_id"]
	_portrait.show_monster(id, element, true)
	_name.text = tr("monster.%s.name" % id)
	_line.text = tr("ui.friendship.trusts")
	if best["others"] == 1:
		_line.text += " " + tr("ui.friendship.and_one")
	elif best["others"] > 1:
		_line.text += " " + tr("ui.friendship.and_others") % best["others"]
	_hearts.fill_new(best["heart"])


func get_text() -> String:
	return "%s · %s" % [_name.text, _line.text] if visible else ""


func get_hearts() -> HeartsRow:
	return _hearts

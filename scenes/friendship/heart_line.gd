class_name HeartLine
extends PanelContainer
## A heart gained, on the result (`friendship_result.png`): portrait, "X vous fait plus
## confiance.", the hearts with the new one filling. Display only.

var _portrait := MonsterPortrait.new()
var _line := Label.new()
var _hearts := HeartsRow.new()


func _init() -> void:
	theme_type_variation = &"Card"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	add_child(row)
	_portrait.custom_minimum_size = Vector2(32, 32)
	row.add_child(_portrait)
	_line.size_flags_horizontal = SIZE_EXPAND_FILL
	_line.theme_type_variation = &"SmallLabel"
	_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(_line)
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
	var friend := tr("monster.%s.name" % id)
	if best["others"] == 0:
		_line.text = tr("ui.friendship.trusts") % friend
	elif best["others"] == 1:
		_line.text = tr("ui.friendship.trusts_and_one") % friend
	else:
		_line.text = tr("ui.friendship.trusts_and_others") % [friend, best["others"]]
	_hearts.fill_new(best["heart"])


func get_text() -> String:
	return _line.text if visible else ""


func get_hearts() -> HeartsRow:
	return _hearts

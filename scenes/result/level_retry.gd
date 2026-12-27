class_name LevelRetry
extends RefCounted
## "Monter l'équipe et réessayer" on a lost fight (#916): the card that tells what levelling gives,
## the main button that pays it and the short show before the same fight starts again. The plan and
## the payment are `TeamLeveling`'s. Display only.

const SHOW_SECONDS := 0.8
const GAIN := Color("6fd06f")
const PORTRAITS := 3

var card := PanelContainer.new()
var button := Button.new()
var _count := Label.new()
var _power := Label.new()
var _short := Label.new()


## `info`: {plan (a `TeamLeveling.plan`), elements: {monster id: element}, short (the new power is
## still well under the advised one)}.
func _init(info: Dictionary) -> void:
	var plan: Dictionary = info["plan"]
	card.theme_type_variation = &"Card"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var paid: Array = plan["levels"].keys().filter(func(id: String) -> bool:
		return plan["levels"][id]["to"] > plan["levels"][id]["from"])
	for id: String in paid.slice(0, PORTRAITS):
		var portrait := MonsterPortrait.new()
		portrait.custom_minimum_size = Vector2(32, 32)
		portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(portrait)
		portrait.show_monster(id, info["elements"].get(id, ""), true)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 0)
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(column)
	var count: int = plan["count"]
	_count.text = card.tr("ui.defeat.levels_one") if count == 1 \
			else card.tr("ui.defeat.levels") % count
	_power.text = card.tr("ui.team_level.power") % [NumberFormat.compact(plan["power_before"]),
			NumberFormat.compact(plan["power_after"])]
	_power.add_theme_color_override(&"font_color", GAIN)
	_short.text = card.tr("ui.defeat.still_short")
	_short.visible = info["short"]
	for label: Label in [_count, _power, _short]:
		label.theme_type_variation = &"SmallLabel"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		column.add_child(label)
	_build_button(plan)


func _build_button(plan: Dictionary) -> void:
	button.theme_type_variation = &"PrimaryButton"
	button.custom_minimum_size = Vector2(0, 64)
	var texts := VBoxContainer.new()
	texts.alignment = BoxContainer.ALIGNMENT_CENTER
	texts.add_theme_constant_override(&"separation", 0)
	texts.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
	button.add_child(texts)
	var title := Label.new()
	title.text = button.tr("ui.defeat.level_retry")
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override(&"font_color", UiPalette.PRIMARY_TEXT)
	title.add_theme_constant_override(&"outline_size", 0)
	texts.add_child(title)
	var cost := CostLabel.new()
	cost.add_theme_font_size_override(&"normal_font_size", UiThemeBuilder.FONT_SIZE_SMALL)
	cost.add_theme_color_override(&"default_color", UiPalette.PRIMARY_TEXT)
	cost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	texts.add_child(cost)
	cost.show_cost("{souls} %s   {gold} %s" % [NumberFormat.compact(plan["souls"]),
			NumberFormat.compact(plan["gold"])])


func get_texts() -> PackedStringArray:
	var texts := PackedStringArray([_count.text, _power.text])
	if _short.visible:
		texts.append(_short.text)
	return texts

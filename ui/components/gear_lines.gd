class_name GearLines
extends RefCounted
## The words of a gear item, the same on every screen (#991): its sentence and number, its main stat
## and "Porté" against "Nouveau". Display only: the values come from StorytellerGear.

const FONT_SIZE := 13
const GAIN := UiPalette.SECONDARY
const LOSS := UiPalette.DANGER


## The colour of an item's name: the light step of the ramp its picture is painted in.
static func name_color(rarity: String) -> Color:
	return ConteurSprite.PALETTES.get(rarity, ConteurSprite.PALETTES["common"])[2]


## "+2,6 %" (no line break before the "%") with a French decimal comma; the flat effects are points.
static func value_text(stat: String, value: int) -> String:
	var number := str(value) if stat in StorytellerGear.FLAT_EFFECTS \
			else "%s\u00a0%%" % String.num(value / 10.0, 1).trim_suffix(".0").replace(".", ",")
	return "%s%s" % ["+" if value >= 0 else "", number]


## "ATQ +4 %".
static func stat_text(stat: String, value: int) -> String:
	return "%s %s" % [TranslationServer.translate("gear.stat.%s" % stat), value_text(stat, value)]


## The sentence of the model's own effect with its number. `parts` is `item_parts`.
static func sentence(model: String, parts: Dictionary) -> RichTextLabel:
	var line := _rich("%s [color=#%s]%s[/color]" % [
			TranslationServer.translate("gear.%s.sentence" % model), UiPalette.GOLD.to_html(false),
			value_text(parts["effect"], parts["value"])])
	line.name = "Sentence"
	return line


## The main stat, small and dim.
static func main_stat(parts: Dictionary) -> Label:
	var label := Label.new()
	label.name = "Main"
	label.text = stat_text(parts["stat"], parts["main"])
	label.theme_type_variation = &"SmallLabel"
	label.add_theme_font_size_override(&"font_size", 11)
	label.add_theme_color_override(&"font_color", UiPalette.TEXT_DIM)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return label


static func best_for(model: String) -> RichTextLabel:
	var line := _rich(TranslationServer.translate("ui.gear.best_for")
			% TranslationServer.translate("gear.%s.best_for" % model))
	line.name = "BestFor"
	line.add_theme_color_override(&"default_color", UiPalette.TEXT_DIM)
	return line


## "Porté : ..." over "Nouveau : ...", one line each, for the two items of a slot (`item_stats`,
## {} for an empty slot): what is gained is green, what is lost red.
static func compare(worn: Dictionary, new: Dictionary) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.name = "Compare"
	box.add_theme_constant_override(&"separation", 2)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for side: Array in [["Worn", "ui.gear.worn", worn, new, LOSS],
			["New", "ui.gear.new", new, worn, GAIN]]:
		var texts := PackedStringArray()
		for stat: String in side[2]:
			var text := stat_text(stat, side[2][stat])
			if side[2][stat] > side[3].get(stat, 0):
				text = "[color=#%s]%s[/color]" % [side[4].to_html(false), text]
			texts.append(text)
		if texts.is_empty():
			texts.append(TranslationServer.translate("ui.gear.nothing"))
		var line := _rich(TranslationServer.translate(side[1]) % ", ".join(texts))
		line.name = side[0]
		box.add_child(line)
	return box


static func _rich(text: String) -> RichTextLabel:
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_theme_font_size_override(&"normal_font_size", FONT_SIZE)
	line.text = text
	return line

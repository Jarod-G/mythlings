class_name CostLabel
extends RichTextLabel
## Text with currency icons inline (E10-51): `{gold}`, `{souls}`, `{scales}`, `{fragments}`,
## `{essences}`, `{mist_shards}`, `{awakening_shards}`, `{xp}` (Storyteller XP) and `{alert}` (the round
## red "!" of the badges, for the lines that speak of it) become the 16 px icon of that currency and
## `{element:flame}` the element's icon, so a cost reads "🪙 120" and never "120 or". The words
## stay in the glossary. Display only.

const ICON_SIZE := 16
const TOKEN := r"\{(element:)?([a-z_]+)\}"
const CENTER := "[center]%s[/center]"

static var _spaces := RegEx.create_from_string(r"[ 	]{2,}")
static var _token := RegEx.create_from_string(TOKEN)


func _init() -> void:
	bbcode_enabled = true
	fit_content = true
	scroll_active = false
	autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# A tap on an icon names it (`meta_clicked`), a drag still scrolls.
	mouse_filter = Control.MOUSE_FILTER_PASS
	meta_underlined = false
	var is_tap := IconTap.guard(self)
	meta_clicked.connect(func(meta: Variant) -> void:
		var term := IconTap.term_of(str(meta))
		if term != "" and is_tap.call():
			InfoTooltip.show_term(self, term))
	size_flags_horizontal = Control.SIZE_EXPAND_FILL


## Takes the place of `label` in its container, with the same look, name and visibility, and
## returns the cost label. The label is freed.
static func replace(label: Label) -> CostLabel:
	var cost := CostLabel.new()
	var variation := label.theme_type_variation
	cost.name = label.name
	cost.unique_name_in_owner = label.unique_name_in_owner
	cost.visible = label.visible
	cost.size_flags_vertical = label.size_flags_vertical
	cost.vertical_alignment = label.vertical_alignment as VerticalAlignment
	cost.centered = label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER
	cost.add_theme_font_size_override(&"normal_font_size", label.get_theme_font_size(&"font_size", variation if variation != &"" else &"Label"))
	cost.add_theme_color_override(&"default_color", label.get_theme_color(&"font_color", variation if variation != &"" else &"Label"))
	var parent := label.get_parent()
	var owner_node := label.owner
	parent.add_child(cost)
	parent.move_child(cost, label.get_index())
	cost.owner = owner_node
	label.free()
	return cost


var centered := true


## Shows `text`, its currency tokens as icons. `short` colours the whole text in the danger colour.
func show_cost(text: String, short := false) -> void:
	var shown := iconize(text)
	if short:
		shown = "[color=#%s]%s[/color]" % [UiPalette.DANGER.to_html(false), shown]
	self.text = CENTER % shown if centered else shown


## The text as shown, the icons left out and the gaps they leave closed.
func get_plain() -> String:
	var plain := get_parsed_text().replace("￼", "")
	return _spaces.sub(plain, " ", true).replace("\n ", "\n").strip_edges()


## `text` with its `{currency}` tokens turned into inline images.
static func iconize(text: String) -> String:
	var result := ""
	var from := 0
	for match in _token.search_all(text):
		var id := match.get_string(2)
		var path := ElementBadge.ICON_PATH % id if match.get_string(1) != "" \
				else UiIcons.PATH % ["xp_storyteller" if id == "xp" else id if id == "alert" else "currency_" + id, 16]
		result += text.substr(from, match.get_start() - from)
		result += "[url=%s][img=%dx%d]%s[/img][/url]" % [id, ICON_SIZE, ICON_SIZE, path] \
				if ResourceLoader.exists(path) else match.get_string()
		from = match.get_end()
	return result + text.substr(from)


## `text`, marked short of what is owned when `short`.
static func danger(text: String, short: bool) -> String:
	return "[color=#%s]%s[/color]" % [UiPalette.DANGER.to_html(false), text] if short else text

class_name TalentPanel
extends ProgressionPanel
## The talent screen of a monster (E7-6, #1011): the three tiers in one tree, the picked talent on a
## parchment and one button under it, held to choose. Choosing another one later pays the tier again.

## The picture of each effect (UiIcons ids).
const ICONS := {
	"hp": "stat_hp", "atk": "stat_atk", "def": "stat_def", "spd": "stat_spd",
	Lineages.START_ENERGY: "skill_ultimate", Lineages.START_SHIELD: "role_guardian",
	Lineages.HEAL_BONUS: "role_support", Lineages.FIRST_ULTIMATE_DISCOUNT: "status_slow",
	Lineages.DODGE_FIRST_CONTROL: "status_stun", Lineages.CANCEL_FIRST_HIT: "role_stalker",
	Lineages.LIFESTEAL: "skill_attack",
}
const BUTTON_HEIGHT := 52.0
const PARCHMENT_HEIGHT := 104.0
const PICTURE := 40

var _talents: Talents
var _selected := ""

var _tree := TalentTree.new()
var _essences := PanelContainer.new()
var _owned := CostLabel.new()
var _picture := TextureRect.new()
var _title := Label.new()
var _sentence := Label.new()
var _ideal := Label.new()
var _action := LongPressButton.new()
var _action_text := Label.new()
var _price := CostLabel.new()


func _ready() -> void:
	super()
	var background := StyleBoxFlat.new()
	background.bg_color = UiPalette.BACKGROUND
	add_theme_stylebox_override("panel", background)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	add_child(column)
	column.add_child(_tree)
	_tree.picked.connect(select)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, int(ScreenTemplate.MARGIN))
	column.add_child(margin)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 4)
	margin.add_child(body)
	_build_header()
	_build_parchment(body)
	_build_action(body)
	_message.reparent(body, false)


func setup(loader: DataLoader) -> void:
	_talents = Talents.load_from(loader)


## `tier` from 1: shows its chosen talent, else its first one.
func select_tier(tier: int) -> void:
	var chosen := _chosen(tier)
	select(chosen if chosen != "" else _talents.options(_definition.role, tier)[0])


## Shows `talent_id` on the parchment.
func select(talent_id: String) -> void:
	_selected = talent_id
	_message.text = tr("ui.monster.hold")
	_refresh()


func choose(talent_id: String) -> void:
	var tier: int = _talents.talent(talent_id)["tier"]
	if talent_id == _chosen(tier):
		_message.text = tr("ui.monster.already")
		return
	var errors := _state.choose_talent(_definition, tier, talent_id, _talents, clock.call())
	_apply(errors)
	if errors.is_empty():
		_tree.grow(tier)


## The tier of the talent shown, from 1.
func get_tier() -> int:
	return _talents.talent(_selected)["tier"]


func get_selected() -> String:
	return _selected


func get_tree_view() -> TalentTree:
	return _tree


func get_action_button() -> LongPressButton:
	return _action


## The words and the price on the button.
func get_action_text() -> String:
	return ("%s %s" % [_action_text.text, _price.get_plain() if _price.visible else ""]).strip_edges()


func get_title_text() -> String:
	return _title.text


func get_sentence_text() -> String:
	return _sentence.text


func _build_header() -> void:
	var header := VBoxContainer.new()
	header.set_anchors_and_offsets_preset(PRESET_TOP_WIDE, PRESET_MODE_MINSIZE,
			int(ScreenTemplate.MARGIN))
	_tree.add_child(header)
	_essences.theme_type_variation = &"Chip"
	_essences.size_flags_vertical = SIZE_SHRINK_CENTER
	_owned.centered = false
	_owned.autowrap_mode = TextServer.AUTOWRAP_OFF
	_owned.custom_minimum_size.x = 76
	_essences.add_child(_owned)
	ScreenTemplate.add_header(header, _name, _back_button, _essences)
	_name.add_theme_constant_override("outline_size", 6)
	_name.add_theme_color_override("font_outline_color", UiPalette.OUTLINE)


func _build_parchment(body: VBoxContainer) -> void:
	var parchment := PanelContainer.new()
	parchment.theme_type_variation = &"Parchment"
	parchment.custom_minimum_size.y = PARCHMENT_HEIGHT
	body.add_child(parchment)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	parchment.add_child(row)
	_picture.custom_minimum_size = Vector2(PICTURE, PICTURE)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_picture)
	var lines := VBoxContainer.new()
	lines.size_flags_horizontal = SIZE_EXPAND_FILL
	lines.alignment = BoxContainer.ALIGNMENT_CENTER
	lines.add_theme_constant_override("separation", 0)
	row.add_child(lines)
	for label: Label in [_title, _sentence, _ideal]:
		label.theme_type_variation = &"ParchmentLabel"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lines.add_child(label)
	_title.add_theme_font_size_override("font_size", 18)
	_sentence.add_theme_font_size_override("font_size", 14)
	_sentence.add_theme_constant_override("line_spacing", -2)
	_ideal.add_theme_font_size_override("font_size", 13)
	_ideal.modulate = Color(1, 1, 1, 0.75)


func _build_action(body: VBoxContainer) -> void:
	_action.theme_type_variation = &"PrimaryButton"
	_action.custom_minimum_size = Vector2(0, BUTTON_HEIGHT)
	body.add_child(_action)
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", ScreenTemplate.SPACING)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	_action.add_child(row)
	_action_text.size_flags_vertical = SIZE_SHRINK_CENTER
	_price.autowrap_mode = TextServer.AUTOWRAP_OFF
	_price.size_flags_horizontal = SIZE_SHRINK_CENTER
	_price.size_flags_vertical = SIZE_SHRINK_CENTER
	_price.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(_action_text)
	row.add_child(_price)
	_hold_to_confirm(_action, func() -> void: choose(_selected))
	# The hold fills the button dark: the words turn light with it.
	_action.button_down.connect(_paint_action.bind(true))
	for released: Signal in [_action.button_up, _action.long_pressed, _action.cancelled]:
		released.connect(_paint_action.bind(false))


func _paint_action(held: bool) -> void:
	var color := UiPalette.TEXT if held else _action.get_theme_color(
			"font_disabled_color" if _action.disabled else "font_color")
	_action_text.add_theme_color_override("font_color", color)
	_price.add_theme_color_override("default_color", color)


## Opens on the first tier without a talent.
func _reset() -> void:
	var chosen: Array = _state.get_monster(_definition.id)["talents"]
	var tier := maxi(chosen.find(null), 0) + 1
	if chosen.find(null) < 0:
		tier = chosen.size()
	_selected = _chosen(tier) if _chosen(tier) != "" else _talents.options(_definition.role, tier)[0]


## The talent chosen at `tier`, "" if none.
func _chosen(tier: int) -> String:
	var talent: Variant = _state.get_monster(_definition.id)["talents"][tier - 1]
	return "" if talent == null else talent


func _refresh() -> void:
	_name.text = tr("ui.monster.talents")
	if _message.text == "":
		_message.text = tr("ui.monster.hold")
	_owned.show_cost("{element:%s}{essences} %s" % [_definition.element,
			NumberFormat.compact(_state.get_essence(_definition.element))])
	_tree.show_monster(_definition.id, _definition.element)
	var level: int = _state.get_monster(_definition.id)["level"]
	var tiers := []
	for tier in range(1, PlayerState.TALENT_TIERS + 1):
		var chosen := _chosen(tier)
		var needed: int = _talents.tier_cost(tier)["min_level"]
		var locked := chosen == "" and level < needed
		var nodes := []
		for id in _talents.options(_definition.role, tier):
			var effect: String = _talents.talent(id)["effect"]
			nodes.append({"id": id, "name": tr("talent.%s.name" % effect),
					"value": _signed_value(id), "icon": UiIcons.texture(ICONS[effect], 24),
					"state": "chosen" if id == chosen else "dim" if chosen != ""
							else "locked" if locked else "open",
					"badge": chosen == "" and _accepts(tier, id)})
		tiers.append({"level": needed, "locked": locked, "nodes": nodes})
	_tree.show_tiers(tiers, _selected)
	_show_selected(level)


func _show_selected(level: int) -> void:
	var row := _talents.talent(_selected)
	var effect: String = row["effect"]
	var tier: int = row["tier"]
	_picture.texture = UiIcons.texture(ICONS[effect], 24)
	_title.text = ("%s %s" % [tr("talent.%s.name" % effect), _signed_value(_selected)]).strip_edges()
	var sentence := tr("talent.%s.description" % effect)
	_sentence.text = sentence if effect in Talents.FLAGS \
			else sentence % _value_text(effect, row["value"])
	_ideal.text = tr("talent.%s.ideal" % effect)
	var cost := _talents.tier_cost(tier)
	var chosen := _chosen(tier)
	var locked: bool = chosen == "" and level < int(cost["min_level"])
	_action_text.text = tr("ui.monster.tier_level") % cost["min_level"] if locked \
			else tr("ui.monster.chosen") if _selected == chosen \
			else tr("ui.monster.talent_open" if chosen == "" else "ui.monster.talent_change")
	_price.visible = not locked and _selected != chosen
	if _price.visible:
		var have := _state.get_essence(_definition.element)
		var essences: int = cost["essences"]
		var amount := NumberFormat.compact(essences)
		if have < essences:
			amount = CostLabel.danger("%s / %s" % [NumberFormat.compact(have), amount], true)
		_price.show_cost("{element:%s}{essences} %s" % [_definition.element, amount])
	_action.disabled = locked or _selected == chosen or not _accepts(tier, _selected)
	_paint_action(false)


## Whether the core would take `id` at `tier` now.
func _accepts(tier: int, id: String) -> bool:
	return _copy().choose_talent(_definition, tier, id, _talents, clock.call()).is_empty()


## The number under a node: "+8 %", "-15 %", "" for a yes-or-no effect.
func _signed_value(id: String) -> String:
	var row := _talents.talent(id)
	var effect: String = row["effect"]
	if effect in Talents.FLAGS:
		return ""
	return ("-" if effect == Lineages.FIRST_ULTIMATE_DISCOUNT else "+") \
			+ _value_text(effect, row["value"])


## Energy points, or a share in percent.
func _value_text(effect: String, value: float) -> String:
	if effect == Lineages.START_ENERGY:
		return str(roundi(value))
	return tr("ui.monster.percent") % NumberFormat.percent(value)

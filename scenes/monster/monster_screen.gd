class_name MonsterScreen
extends ProgressionPanel
## Progression of one owned monster (E7-4): level and awakening, each showing what the player has
## against what it costs, confirmed by a long press (GDD §8: irreversible actions), and the way to
## its relics and talents (E7-6). Embedded in the sheet's stats tab (E10-31): holding "Niveau +1"
## goes on level after level, and the next level's gain shows under its cost.

## The relics screen asks for the unique relics shop (#1031).
signal shop_requested

const LEVEL_GROWTH_ID := "stat_growth_per_level"
const STATS: Array[String] = ["hp", "atk", "def", "spd"]
## Seconds between two levels while the button stays held.
const REPEAT_SECONDS := 0.25
## Room for the cost under the title of a pinned button, above its lower rim.
const COST_ROOM := 22
const RIM := 8
const PINNED_HEIGHT := 72.0
## Room for the gain under the cost, and its smallest letters.
const GAIN_ROOM := 16
const GAIN_MIN_SIZE := 9
const HINT_SECONDS := 1.5
## The danger colour, lightened to read on a button face.
const PINNED_DANGER := Color("ffb0b8")
## The danger colour on the amber face.
const AMBER_DANGER := Color("7a0f1e")
## Side of a relic or talent slot: the touch minimum.
const SLOT := 44.0
## Text on the amber face of the main button (docs/art/ui_kit).
const ON_AMBER := Color("3a1d0c")

## The player tapped a level cap that a region Titan would raise: their campaign level.
signal titan_requested(level_id: String)
## The capped level button was tapped: this Storyteller Rank is needed (#937).
signal rank_requested(rank: int)

## The level cap of the week given by the server, 0 if unknown; set by the owner.
var cap_source: Callable = func() -> int: return 0

var _leveling: Leveling
var _upgrades: Upgrades
var _talents: Talents
var _level_growth := 0.0
var _glossary := GlossaryRow.new()
var _insight: TeamInsight
var _gain := Label.new()
## The "!" on the button of each action that can be paid now, by `TeamInsight.available_actions`.
var _action_badges := {}
var _level_text := ""
var _stars_text := ""
var _repeat := Timer.new()
var _embedded := false
## Pinned only: the cost of the next star in fragments, on its button.
var _awaken_short: CostLabel
## Pinned only: what each button brings, under its cost.
var _level_cost_box: Control
var _level_gain := Label.new()
var _awaken_gain := Label.new()
## Embedded only: the relic slots and talent tiers shown inline, with the "!" of each tier.
var _relic_slots: Array[Button] = []
var _talent_nodes: Array[Button] = []
var _talent_badges: Array[Badge] = []
## Embedded only, in the awakening card: its title, a bar per cost and what the next star gives.
var _awaken_title := Label.new()
var _fragment_bar := ProgressBar.new()
var _essence_bar := ProgressBar.new()
var _next_star := Label.new()

@onready var _portrait: MonsterPortrait = %Portrait
@onready var _stats: Label = %Stats
@onready var _level: Label = %Level
@onready var _level_cost: CostLabel = CostLabel.replace(%LevelCost)
@onready var _stars: Label = %Stars
@onready var _stars_cost: CostLabel = CostLabel.replace(%StarsCost)
@onready var _relics_button: Button = %RelicsButton
@onready var _talents_button: Button = %TalentsButton
@onready var _relics: RelicPanel = %Relics
@onready var _talent_panel: TalentPanel = %TalentChoices
@onready var _awaken_button: LongPressButton = %AwakenButton
@onready var _level_button: LongPressButton = %LevelButton


func _ready() -> void:
	super()
	_stars_cost.add_sibling(_glossary)
	_glossary.show_terms(["stars", "relics", "talents", "gold", "essences", "fragments"])
	%Portrait.custom_minimum_size = MonsterPortrait.LARGE
	_awaken_button.text = tr("ui.monster.awaken")
	_level_button.text = tr("ui.monster.level_up")
	_relics_button.text = tr("ui.monster.relics")
	_talents_button.text = tr("ui.monster.talents")
	_hold_to_confirm(_level_button, level_up)
	_level_button.gui_input.connect(_on_capped_level_input)
	_repeat.wait_time = REPEAT_SECONDS
	_repeat.timeout.connect(_repeat_level)
	add_child(_repeat, false, Node.INTERNAL_MODE_BACK)
	_level_button.long_pressed.connect(func() -> void: _repeat.start())
	_level_button.button_up.connect(_repeat.stop)
	_level_button.cancelled.connect(_repeat.stop)
	_gain.theme_type_variation = &"SmallLabel"
	_gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_level_cost.add_sibling(_gain)
	_action_badges["level"] = Badge.attach_alert(_level_button)
	_action_badges["awaken"] = Badge.attach_alert(_awaken_button)
	_action_badges["talent"] = Badge.attach_alert(_talents_button)
	_hold_to_confirm(_awaken_button, awaken)
	_relics_button.pressed.connect(open_panel.bind(_relics))
	_relics.shop_requested.connect(shop_requested.emit)
	_talents_button.pressed.connect(open_panel.bind(_talent_panel))
	for panel: ProgressionPanel in [_relics, _talent_panel]:
		panel.upgraded.connect(_on_panel_upgraded)


func setup(loader: DataLoader) -> void:
	_leveling = Leveling.load_from(loader)
	_upgrades = Upgrades.load_from(loader)
	_talents = Talents.load_from(loader)
	_level_growth = loader.load_table("balance")[LEVEL_GROWTH_ID]["value"]
	_relics.setup(loader)
	_talent_panel.setup(loader)
	_insight = TeamInsight.load_from(loader)


## Lays the screen out for the sheet's stats tab: no name, portrait, glossary or back button (the
## sheet has them), each action under what it costs. The relic and talent panels, too tall for the
## tab, open over `host`. With `pinned`, the level and awakening buttons go there, their cost on
## them.
func embed(host: Control, pinned: Container = null) -> void:
	quiet = true
	get_relics_button().get_parent().get_parent().add_theme_constant_override("separation", 4)
	_level.get_parent().add_theme_constant_override("separation", 4)
	for panel: ProgressionPanel in [_relics, _talent_panel]:
		panel.quiet = true
		panel.reparent(host)
		panel.owner = host
		panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visibility_changed.connect(func() -> void:
		if not visible:
			_reset())
	_embedded = true
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	# Level and stars are in the sheet's header.
	for node: Control in [%Name, _portrait.get_parent(), _glossary, get_back_button(), _level,
			_stars]:
		node.hide()
	var progress: Container = _level.get_parent()
	_level_cost_box = progress
	for button: Button in [_level_button, _awaken_button]:
		button.custom_minimum_size = Vector2(200, 48)
		button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_awaken_title.theme_type_variation = &"SectionLabel"
	_awaken_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	for bar: ProgressBar in [_fragment_bar, _essence_bar]:
		bar.custom_minimum_size = Vector2(0, 6)
		bar.show_percentage = false
		bar.theme_type_variation = &"ReadyBar"
	_next_star.theme_type_variation = &"SmallLabel"
	_next_star.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_next_star.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_add_card(progress, [_level_cost, _gain, _level_button])
	# Side by side, in the order of the cost line.
	var bars := HBoxContainer.new()
	bars.add_theme_constant_override("separation", 12)
	for bar: ProgressBar in [_fragment_bar, _essence_bar]:
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		bars.add_child(bar)
	_add_card(progress, [_awaken_title, _stars_cost, bars, _next_star, _awaken_button])
	_build_inline()
	# The gain of the next level and the awakening card go under the slots.
	var column := progress.get_parent()
	column.move_child(progress, _relics_button.get_parent().get_index() + 1)
	if pinned:
		_pin(pinned)


func _pin(pinned: Container) -> void:
	for button: Button in [_level_button, _awaken_button]:
		button.reparent(pinned, false)
		button.custom_minimum_size = Vector2(0, PINNED_HEIGHT)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.theme = load("res://ui/themes/main_theme.tres")
	_awaken_short = CostLabel.new()
	for entry: Array in [[_level_button, _level_cost, _level_gain],
			[_awaken_button, _awaken_short, _awaken_gain]]:
		var button: LongPressButton = entry[0]
		var cost: CostLabel = entry[1]
		if cost.get_parent():
			cost.reparent(button, false)
		else:
			button.add_child(cost)
		cost.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		cost.offset_top = -COST_ROOM - GAIN_ROOM - RIM
		cost.offset_bottom = -GAIN_ROOM - RIM
		var gain: Label = entry[2]
		gain.theme_type_variation = &"SmallLabel"
		gain.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		gain.clip_text = true
		gain.add_theme_constant_override(&"outline_size", 0)
		button.add_child(gain)
		gain.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		gain.offset_top = -GAIN_ROOM - RIM
		gain.offset_bottom = -RIM
		gain.resized.connect(_fit_gain.bind(gain))
		for label: Control in [cost, gain]:
			label.mouse_filter = MOUSE_FILTER_IGNORE
		cost.add_theme_font_size_override(&"normal_font_size", UiThemeBuilder.FONT_SIZE_SMALL)
		# The message has no line here (#963): a short tap says it over the button.
		button.tapped.connect(_show_hold_hint.bind(button, gain))
	# The buttons carry all the cards said.
	_level_cost_box.hide()
	_style_pinned(_level_button, true)
	_style_pinned(_awaken_button, false)


## Amber for the main action, wood for the other, with room for the cost under the title.
func _style_pinned(button: Button, main: bool) -> void:
	var variation := &"PrimaryButton" if main else &"Button"
	button.theme_type_variation = &"PrimaryButton" if main else &""
	var theme_file: Theme = load("res://ui/themes/main_theme.tres")
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box: StyleBox = theme_file.get_stylebox(state, variation).duplicate()
		box.content_margin_bottom = COST_ROOM + GAIN_ROOM + RIM
		box.content_margin_top = 2
		button.add_theme_stylebox_override(state, box)
	var cost: CostLabel = _level_cost if button == _level_button else _awaken_short
	var color := ON_AMBER if main and not button.disabled else UiPalette.TEXT
	cost.add_theme_color_override(&"default_color", color)
	var gain := _level_gain if button == _level_button else _awaken_gain
	gain.add_theme_color_override(&"font_color", color)


## A short tap on a hold button: the gain line says to hold, for a moment.
func _show_hold_hint(button: Button, gain: Label) -> void:
	if button.disabled:
		return
	gain.text = tr("ui.monster.hold_short")
	_fit_gain(gain)
	get_tree().create_timer(HINT_SECONDS).timeout.connect(func() -> void:
		if _state and not button.disabled:
			_show_pinned(_state.get_monster(_definition.id)))


## The whole gain on one line: smaller letters when the button is narrow.
func _fit_gain(gain: Label) -> void:
	var font := gain.get_theme_font(&"font")
	var font_size := UiThemeBuilder.FONT_SIZE_SMALL
	while font_size > GAIN_MIN_SIZE and font.get_string_size(gain.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > gain.size.x:
		font_size -= 1
	gain.add_theme_font_size_override(&"font_size", font_size)


## One block of the sheet: `parts` stacked in a card.
func _add_card(parent: Container, parts: Array) -> void:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 0)
	card.add_child(column)
	parent.add_child(card)
	# Thin top and bottom: the level button stays above the fold.
	var style: StyleBox = card.get_theme_stylebox("panel").duplicate()
	style.content_margin_top = 2
	style.content_margin_bottom = 2
	card.add_theme_stylebox_override("panel", style)
	for part: Control in parts:
		if part.get_parent():
			part.reparent(column)
		else:
			column.add_child(part)


## The stars held, a bar for each part of the cost and the gain of the next star.
func _show_awaken_card(stars: int) -> void:
	_awaken_title.text = tr("ui.monster.stars") % [stars, PlayerState.STARS_MAX]
	var maxed := stars >= PlayerState.STARS_MAX
	for part: Control in [_fragment_bar, _essence_bar, _next_star]:
		part.visible = not maxed
	if maxed:
		return
	var cost := _upgrades.awakening_cost(stars + 1)
	_fragment_bar.max_value = cost["fragments"]
	_fragment_bar.value = _state.get_fragments(_definition.id)
	_essence_bar.max_value = cost["essences"]
	_essence_bar.value = _state.get_essence(_definition.element)
	var gain := _upgrades.awakening_bonus(stars + 1) - _upgrades.awakening_bonus(stars)
	_next_star.text = tr("ui.monster.next_star") % tr("ui.show.awaken_gain") 			% NumberFormat.percent(gain)


func get_next_star_text() -> String:
	return _next_star.text if _next_star.visible else ""


## The relic slots and the talent tiers on one line, in the place of their two buttons; a tap opens
## the panel on that slot or tier.
func _build_inline() -> void:
	var links: Control = _relics_button.get_parent()
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	links.add_sibling(row)
	links.hide()
	for i in PlayerState.RELIC_SLOTS:
		_relic_slots.append(Button.new())
		_relic_slots[i].pressed.connect(func() -> void:
			open_panel(_relics)
			_relics.select_slot(i))
	for i in PlayerState.TALENT_TIERS:
		_talent_nodes.append(Button.new())
		_talent_badges.append(Badge.attach_alert(_talent_nodes[i]))
		_talent_nodes[i].pressed.connect(func() -> void:
			open_panel(_talent_panel)
			_talent_panel.select_tier(i + 1))
	var card: StyleBox = (load("res://ui/themes/main_theme.tres") as Theme) \
			.get_stylebox(&"normal", &"CardButton")
	for entry: Array in [["ui.monster.relics", _relic_slots], ["ui.monster.talents", _talent_nodes]]:
		if row.get_child_count() > 0:
			row.add_child(VSeparator.new())
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 0)
		row.add_child(group)
		var title := Label.new()
		title.theme_type_variation = &"SmallLabel"
		title.text = tr(entry[0])
		title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		group.add_child(title)
		var slots := HBoxContainer.new()
		slots.add_theme_constant_override("separation", 4)
		group.add_child(slots)
		for button: Button in entry[1]:
			button.theme_type_variation = &"CardButton"
			button.custom_minimum_size = Vector2(SLOT, SLOT)
			button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			button.add_theme_constant_override(&"icon_max_width", 32)
			for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
				var box: StyleBox = card.duplicate()
				box.set_content_margin_all(2)
				button.add_theme_stylebox_override(state, box)
			button.mouse_filter = MOUSE_FILTER_PASS
			slots.add_child(button)


## A slot is an icon, its words on a long look (tooltip): an empty one a "+", a locked tier the lock.
func _show_inline(owned: Dictionary) -> void:
	for i in _relic_slots.size():
		var relic: Variant = owned["relics"][i]
		var slot := _relic_slots[i]
		slot.icon = null
		slot.text = ""
		if relic == null:
			slot.text = "+"
			slot.tooltip_text = tr("ui.monster.relics")
		elif relic.has("unique"):
			slot.tooltip_text = tr("relic.%s.name" % relic["unique"])
			slot.icon = load(UniqueShopScreen.ICON % relic["unique"])
		else:
			slot.tooltip_text = tr("ui.show.relic_bonus") % [tr("ui.monster.stat_%s" % relic["stat"]),
					NumberFormat.percent(_upgrades.relic_bonus(relic["stat"], relic["plus"]))]
			slot.icon = UiIcons.texture("stat_%s" % relic["stat"], 24)
	for i in _talent_nodes.size():
		var talent: Variant = owned["talents"][i]
		var level: int = _talents.tier_cost(i + 1)["min_level"]
		var locked: bool = talent == null and owned["level"] < level
		var node := _talent_nodes[i]
		node.icon = null
		node.text = ""
		if talent != null:
			node.tooltip_text = tr("talent.%s.name" % _talents.talent(talent)["effect"])
			node.icon = UiIcons.texture("currency_awakening_shards", 24)
		elif locked:
			node.tooltip_text = tr("ui.monster.talent_locked") % level
			node.icon = UiIcons.texture("lock", 24)
		else:
			node.tooltip_text = tr("ui.monster.talent_open")
			node.text = "+"


func get_relic_slot(slot: int) -> Button:
	return _relic_slots[slot]


func get_talent_node(tier: int) -> Button:
	return _talent_nodes[tier - 1]


## True when the node of `tier` shows a "!": the free slot, with a talent that can be paid.
func has_node_badge(tier: int) -> bool:
	return _talent_badges[tier - 1].visible


## True while a relic or talent panel is open.
func has_open_panel() -> bool:
	return _relics.visible or _talent_panel.visible


func get_gain_text() -> String:
	return _gain.text



## Opens the relic or talent panel over this screen.
func open_panel(panel: ProgressionPanel) -> void:
	panel.clock = clock
	panel.show_monster(_definition, _state)


## Closes what is on top: a relic or talent panel, otherwise this screen.
func go_back() -> void:
	for panel: ProgressionPanel in [_relics, _talent_panel]:
		if panel.visible:
			if panel is RelicPanel and panel.step_back():
				return
			panel.hide()
			return
	hide()


func level_up() -> void:
	var errors := _state.level_up(_definition.id, _leveling, _weekly_cap(), clock.call())
	if errors.is_empty():
		AudioDirector.of(self).play_sfx(&"level_up")
	_celebrate(errors)


func awaken() -> void:
	var before := _current_stats()
	var from := _awaken_button.get_global_rect().get_center()
	var errors := _state.awaken(_definition, _upgrades, clock.call())
	_celebrate(errors)
	if not errors.is_empty():
		return
	var stars: int = _state.get_monster(_definition.id)["stars"]
	var next := ""
	if stars < PlayerState.STARS_MAX:
		var cost := _upgrades.awakening_cost(stars + 1)
		next = tr("ui.show.next_cost") % "{fragments} %s   {element:%s} %s" % [
				NumberFormat.compact(cost["fragments"]), _definition.element,
				NumberFormat.compact(cost["essences"])]
	progression_show().play_awaken(_definition.id, _definition.element, stars,
			PlayerState.STARS_MAX, {
		"name": tr("monster.%s.name" % _definition.id),
		"before": before,
		"after": _current_stats(),
		"bonus": tr("ui.show.awaken_gain") % NumberFormat.percent(_upgrades.awakening_bonus(stars)),
		"next_cost": next,
		"from": from,
	})


func _is_capped() -> bool:
	return _state.get_monster(_definition.id)["level"] \
			>= _leveling.max_level(_weekly_cap(), _state.get_storyteller_rank())


## A disabled button still hears the tap.
func _on_capped_level_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if not click or click.pressed or not _is_capped():
		return
	var titan: String = _cap_reason()["titan"]
	var rank: int = _cap_reason()["rank"]
	if titan != "":
		titan_requested.emit(titan)
	elif rank > 0:
		rank_requested.emit(rank)
	elif _embedded:
		InfoTooltip.show_text(self, _level.text, _cap_reason()["text"])


## Why the level of the monster shown is capped and what to do about it: {text, button (the same on
## the two lines of the level button), titan (the level of the Titan that would raise the cap, ""
## otherwise)}.
func _cap_reason() -> Dictionary:
	var level: int = _state.get_monster(_definition.id)["level"]
	var cap := _weekly_cap()
	var reason := {"text": "", "button": "", "titan": "", "rank": 0}
	if level < cap:
		var rank := _leveling.rank_for_level(level + 1)
		reason["rank"] = rank
		reason["text"] = tr("ui.level_cap.rank") % rank
		reason["button"] = tr("ui.level_cap.rank_button") % rank
		return reason
	if level >= PlayerState.LEVEL_MAX:
		reason["text"] = tr("ui.level_cap.top") % level
		reason["button"] = reason["text"]
		return reason
	reason["titan"] = _leveling.raising_titan(_state, cap_source.call())
	if reason["titan"] != "":
		var words := [tr("region.%s.of" % _leveling.titan_region(reason["titan"])),
				roundi(_leveling.cap_titan_step)]
		reason["text"] = tr("ui.level_cap.titan") % words
		reason["button"] = tr("ui.level_cap.titan_button") % words
		return reason
	# What the next week brings, when it passes what the Titans already give.
	var monday := mini(_leveling.effective_cap(cap_source.call())
			+ roundi(_leveling.cap_weekly_step), PlayerState.LEVEL_MAX)
	reason["text"] = tr("ui.level_cap.monday") % monday if monday > cap \
			else tr("ui.level_cap.wait") % cap
	reason["button"] = reason["text"]
	return reason


## One more level while the button is held, until the core refuses.
func _repeat_level() -> void:
	if _level_button.disabled or not is_visible_in_tree():
		_repeat.stop()
	else:
		level_up()



## A level or a star gained sparkles on the portrait.
func _celebrate(errors: PackedStringArray) -> void:
	if errors.is_empty():
		Motion.sparkle(_portrait)
		_portrait.hop()
	_apply(errors)



func get_glossary() -> GlossaryRow:
	return _glossary


func get_stats_text() -> String:
	return _stats.text


func get_level_text() -> String:
	return _level.text


## The currencies ("souls", "gold") the next level of the monster shown lacks, none at the cap.
func get_short_currencies() -> PackedStringArray:
	var short := PackedStringArray()
	if _is_capped():
		return short
	var level: int = _state.get_monster(_definition.id)["level"]
	if _state.get_currency("souls") < _leveling.souls_to_next(level, _weekly_cap()):
		short.append("souls")
	if _state.get_currency("gold") < _leveling.gold_to_next(level, _weekly_cap()):
		short.append("gold")
	return short


func get_level_cost_text() -> String:
	return _level_cost.get_plain()


func get_stars_text() -> String:
	return _stars.text


func get_stars_cost_text() -> String:
	return _stars_cost.get_plain()


func get_level_button() -> LongPressButton:
	return _level_button


func get_awaken_button() -> LongPressButton:
	return _awaken_button


func get_relics_button() -> Button:
	return _relics_button


func get_talents_button() -> Button:
	return _talents_button


func get_relic_panel() -> RelicPanel:
	return _relics


func get_talent_panel() -> TalentPanel:
	return _talent_panel


func _reset() -> void:
	_relics.hide()
	_talent_panel.hide()


func _on_panel_upgraded() -> void:
	_refresh()
	upgraded.emit()


func _refresh() -> void:
	var id := _definition.id
	var owned := _state.get_monster(id)
	_portrait.show_monster(id, _definition.element, true)
	_show_stats(owned)
	_show_level(owned)
	_show_awakening(owned)
	_show_action_badges()
	if _embedded:
		_show_awaken_card(owned["stars"])
		_show_pinned(owned)
		_show_inline(owned)
		# Pinned, no line for a message (#963).
		_message.visible = _message.text != "" and _awaken_short == null
		# The pinned buttons carry their own price; without them the line stays in its card.
		if _awaken_short == null:
			_level_cost.show_cost("" if _is_capped() else _level_text.replace("\n", "  ·  "))
		_stars_cost.show_cost(_stars_text.replace("\n", "  ·  "))
	else:
		_level_cost.show_cost(_level_text)
		_stars_cost.show_cost(_stars_text)


## Pinned: the level to come and the next star on their buttons, each with its whole price, what is
## missing in red. The awakening turns amber when it can be done.
func _show_pinned(owned: Dictionary) -> void:
	if _awaken_short == null:
		return
	var cap := _leveling.max_level(_weekly_cap(), _state.get_storyteller_rank())
	var level: int = owned["level"]
	var capped := level >= cap
	# At the cap the button says why, on two small lines, and what it brings where the price was.
	var reason: PackedStringArray = _cap_reason()["button"].split(" : ") if capped \
			else PackedStringArray()
	_level_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if capped \
			else TextServer.AUTOWRAP_OFF
	if capped:
		_level_button.add_theme_font_size_override(&"font_size", UiThemeBuilder.FONT_SIZE_SMALL)
		# The reading font: the title font overlaps on two lines.
		_level_button.add_theme_font_override(&"font",
				(load("res://ui/themes/main_theme.tres") as Theme).default_font)
	else:
		_level_button.remove_theme_font_size_override(&"font_size")
		_level_button.remove_theme_font_override(&"font")
	_level_button.text = reason[0] if capped \
			else tr("ui.monster.level_next") % (level + 1)
	_level_cost.show_cost((reason[1] if reason.size() > 1 else "") if capped else "%s   %s" % [
			_price("souls", _state.get_currency("souls"), _leveling.souls_to_next(level, _weekly_cap())),
			_price("gold", _state.get_currency("gold"), _leveling.gold_to_next(level, _weekly_cap()))])
	_level_gain.text = "" if capped else _gain.text
	_fit_gain(_level_gain)
	var stars: int = owned["stars"]
	_awaken_button.text = tr("ui.monster.stars") % [stars, PlayerState.STARS_MAX]
	_awaken_gain.text = "" if stars >= PlayerState.STARS_MAX else tr("ui.monster.all_stats") \
			% NumberFormat.percent(_upgrades.awakening_bonus(stars + 1)
					- _upgrades.awakening_bonus(stars))
	_fit_gain(_awaken_gain)
	if stars >= PlayerState.STARS_MAX:
		_awaken_short.show_cost(tr("ui.monster.stars_max"))
	else:
		var cost := _upgrades.awakening_cost(stars + 1)
		var essences := _state.get_essence(_definition.element)
		_awaken_short.show_cost("%s   %s" % [_fragment_line(stars + 1, cost["fragments"]),
				_price("element:%s}{essences" % _definition.element, essences, cost["essences"])])
	_style_pinned(_awaken_button, not _awaken_button.disabled)
	_style_pinned(_level_button, _awaken_button.disabled)
	# The amber face needs a dark red, the wood and grey ones a light red.
	_recolour_danger(_level_cost, _awaken_button.disabled and not _level_button.disabled)
	_recolour_danger(_awaken_short, not _awaken_button.disabled)


func _recolour_danger(cost: CostLabel, on_amber: bool) -> void:
	cost.text = cost.text.replace(UiPalette.DANGER.to_html(false),
			(AMBER_DANGER if on_amber else PINNED_DANGER).to_html(false))


func _price(currency: String, have: int, need: int) -> String:
	return CostLabel.danger("{%s} %s" % [currency, NumberFormat.compact(need)], have < need)


## What the two buttons bring, under their costs.
func get_pinned_gains() -> Array[String]:
	return [_level_gain.text, _awaken_gain.text]


func get_awaken_short_text() -> String:
	return _awaken_short.get_plain() if _awaken_short else ""


func _show_action_badges() -> void:
	var actions := _insight.available_actions(_state, _definition.id, cap_source.call())
	for action: String in _action_badges:
		_action_badges[action].visible = action in actions
	var free: int = _state.get_monster(_definition.id)["talents"].find(null)
	for i in _talent_badges.size():
		_talent_badges[i].visible = i == free and "talent" in actions


## True when the button of `action` ("level", "awaken", "talent") shows its "!".
func has_action_badge(action: String) -> bool:
	return _action_badges[action].visible


## The stats as in a fight: level, awakening and relics, then stat talents.
func _current_stats() -> Dictionary:
	var owned := _state.get_monster(_definition.id)
	var boosted := _talents.boosted(
			_upgrades.combat_definition(_definition, owned, _level_growth), owned["talents"])
	var stats := {}
	for stat in STATS:
		stats[stat] = boosted.get(stat)
	return stats


func _show_stats(_owned: Dictionary) -> void:
	var current := _current_stats()
	var lines: PackedStringArray = []
	for stat in STATS:
		lines.append(tr("ui.grimoire.%s" % stat) % NumberFormat.compact(current[stat]))
	_stats.text = "\n".join(lines)


func _show_level(owned: Dictionary) -> void:
	var level: int = owned["level"]
	var cap := _leveling.max_level(_weekly_cap(), _state.get_storyteller_rank())
	_level.text = tr("ui.monster.level") % [level, cap]
	var maxed := level >= cap
	if maxed:
		_level_text = _cap_reason()["text"]
	else:
		_level_text = "\n".join([
				_have_need("souls", _state.get_currency("souls"), _leveling.souls_to_next(level, _weekly_cap())),
				_have_need("gold", _state.get_currency("gold"),
						_leveling.gold_to_next(level, _weekly_cap()))])
	_gain.visible = not maxed
	if not maxed:
		var gain := _insight.level_gain(_state, _definition.id)
		_gain.text = " · ".join(PackedStringArray(gain.keys().map(
				func(stat: String) -> String:
					return tr("ui.grimoire.%s" % stat) % ("+" + NumberFormat.compact(gain[stat])))))
	_level_button.disabled = not _copy().level_up(_definition.id, _leveling, _weekly_cap(),
			clock.call()).is_empty()


func _show_awakening(owned: Dictionary) -> void:
	var stars: int = owned["stars"]
	_stars.text = tr("ui.monster.stars") % [stars, PlayerState.STARS_MAX]
	if stars >= PlayerState.STARS_MAX:
		_stars_text = tr("ui.monster.stars_max")
	else:
		var cost := _upgrades.awakening_cost(stars + 1)
		_stars_text = "\n".join([_fragment_line(stars + 1, cost["fragments"]),
				_essence_line(cost["essences"])])
	_awaken_button.disabled = not _copy().awaken(_definition, _upgrades, clock.call()).is_empty()


## The fragments owned against the cost, or, when awakening shards make up for the missing ones,
## what would be paid.
func _fragment_line(stars: int, need: int) -> String:
	var held := _state.get_fragments(_definition.id)
	var payment := _upgrades.fragment_payment(stars, held)
	var shards: int = payment["shards"]
	if shards == 0 or not payment["covered"] or _state.get_currency("awakening_shards") < shards:
		return _have_need("fragments", held, need)
	return tr("ui.monster.shard_cost") % [NumberFormat.compact(payment["fragments"]),
			NumberFormat.compact(shards)]


## "<icon> <owned> / <cost>", in the danger colour when the cost is not met.
func _have_need(currency: String, have: int, need: int) -> String:
	return CostLabel.danger("{%s} %s / %s" % [currency, NumberFormat.compact(have),
			NumberFormat.compact(need)], have < need)


## The server's cap (the launch one while unknown), raised by the Titans beaten.
func _weekly_cap() -> int:
	return _leveling.cap_for(_state, cap_source.call())

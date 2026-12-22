class_name MonsterSheet
extends PanelContainer
## One monster (E10-23), from the Grimoire or the team: a header that stays (the monster on the
## islet of its element in its rarity frame (E10-71), element and role, level, stars, power, arrows or a swipe to the neighbours, an "i" recap
## leading to the Book) over three tabs: stats with the upgrades under them (the progression
## screen, put there by the owner, E10-31), skills and story. A monster not owned keeps its stats,
## skills and lore hidden, one never met its name too. Every value comes from the core.

## The stats tab shows an owned monster: the owner fills its upgrades.
signal upgrade_requested(monster_id: String)
## The × of the header: the owner closes the sheet.
signal close_requested
## The player picked the usual or the rare colours of a monster that has both (E4, #736).
signal colours_chosen(monster_id: String, rare: bool)
## The player asked for the monster `step` places away in the list the sheet was opened from.
signal step_requested(step: int)
## The player wants the Book chapter about what the recap names.
signal book_requested(chapter: String)

const TABS: Array[String] = ["stats", "skills", "story"]
const STATS: Array[String] = ["hp", "atk", "def", "spd"]
## The sections of the stats, skills and story tabs.
const SECTIONS: Array[String] = ["stats", "skills", "lore", "lineage", "links", "sources",
		"thread"]
## The sections only an owned monster shows.
const OWNED_ONLY: Array[String] = ["skills", "lore"]
## The Book chapters the recap leads to.
const CHAPTERS: Array[String] = ["elements", "roles", "lineages"]
const UNKNOWN_NAME_KEY := "ui.grimoire.unknown_name"
## Frame colour of each rarity, shared with the cards.
const RARITY_COLORS := MonsterCard.RARITY_COLORS
const SWIPE_DISTANCE := 48.0
const BUTTON := Vector2(48, 48)
const FRAME_BORDER := 4
var _capture: CaptureRules
var _campaign: Campaign
var _shown_state: PlayerState
var _info: Grimoire
var _insight: TeamInsight
var _skill_info: SkillInfo
var _skill_cards: Array[SkillCard] = []
var _monster_id := ""
var _owned := false
var _upgrades := VBoxContainer.new()
## The level cap the server gave, 0 if unknown (see `MonsterScreen.cap_source`).
var cap_source: Callable = func() -> int: return 0
var _tab := TABS[0]
## The "!" of the Stats tab, which holds the upgrade buttons: shown when one of them has one.
var _stats_badge: Badge
var _drag_from := NAN
var _tab_buttons := {}  # tab -> Button
var _pages := {}  # tab -> VBoxContainer
var _sections := {}  # section -> VBoxContainer
var _texts := {}  # section -> Label
## The cards of the story tab: section -> their header button and what it folds.
var _headers := {}
var _bodies := {}
var _stat_cells := {}  # stat -> Button
var _header := HBoxContainer.new()
var _frame := PanelContainer.new()
var _stage := ElementIslet.new()
var _max_awakened := false
var _badge := ElementBadge.new()
var _role := TextureRect.new()
## Element, rarity, lineage and role, one chip each.
var _trait_labels := {}  # "element" | "rarity" | "lineage" | "role" -> Label
## Level pill, awakening stars and power, of an owned monster.
var _progress := HFlowContainer.new()
var _level := Label.new()
var _stars := HBoxContainer.new()
var _power := Label.new()
var _awakening := 0
var _name := Label.new()
var _close_button := Button.new()
var _info_button := Button.new()
var _colours := Button.new()
var _previous := Button.new()
var _next := Button.new()
var _recap := ColorRect.new()
var _recap_text := Label.new()
var _chart := ElementChart.new()
var _chapter_buttons := {}  # chapter -> Button
var _thread := Label.new()
var _thread_bar := ProgressBar.new()
var _thread_hint: Label
var _subtitle: Label
var _scroll := ScrollContainer.new()


func _ready() -> void:
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override(&"separation", 2)
	add_child(layout)
	_build_title(layout)
	_build_header(layout)
	_build_tabs(layout)
	_build_stats()
	_pages["stats"].add_child(_upgrades)
	_build_story()
	_build_recap()


func setup(loader: DataLoader) -> void:
	_capture = CaptureRules.load_from(loader)
	_info = Grimoire.load_from(loader)
	_campaign = Campaign.load_from(loader)
	_insight = TeamInsight.load_from(loader)
	_skill_info = SkillInfo.load_from(loader)
	_chart.setup(loader)


## Shows `definition`; the tab is kept while the sheet stays open.
func show_monster(definition: MonsterDef, state: PlayerState) -> void:
	_shown_state = state
	var id := definition.id
	var owned := state.owns(id)
	if not visible:
		_tab = TABS[0]
	# Another monster starts at the top; a refresh after an upgrade stays where it was.
	if not visible or id != _monster_id:
		_scroll.scroll_vertical = 0
	# A new monster or a new visit: the cards fold again.
	if not visible or id != _monster_id:
		_fold_all_but("lore" if owned else "sources")
	_monster_id = id
	_owned = owned
	_recap.hide()
	var known := Grimoire.status(state, id) != Grimoire.UNKNOWN
	_name.text = tr("monster.%s.name" % id) if known else tr(UNKNOWN_NAME_KEY)
	_stage.show_monster(id, definition.element, owned)
	_frame.add_theme_stylebox_override(&"panel", _rarity_frame(definition.rarity))
	_max_awakened = owned and int(state.get_monster(id)["stars"]) >= PlayerState.STARS_MAX
	if _max_awakened:
		var gold := _rarity_frame(definition.rarity)
		gold.border_color = UiPalette.GLOW
		_frame.add_theme_stylebox_override(&"panel", gold)
	_badge.element_id = definition.element
	_stage.element_id = definition.element if known else ""
	_role.texture = UiIcons.texture("role_%s" % definition.role, 24)
	for kind: String in _trait_labels:
		_trait_labels[kind].text = tr("%s.%s.name" % [kind, definition.get(kind)])
	_trait_labels["rarity"].add_theme_color_override("font_color",
			RARITY_COLORS.get(definition.rarity, UiPalette.TEXT).lightened(0.45))
	_progress.visible = owned
	var monster := state.get_monster(id)
	_colours.visible = owned and monster.get("rare_colours", false)
	if _colours.visible:
		_colours.set_pressed_no_signal(monster["rare_shown"])
		_colours.text = tr("ui.grimoire.colours_rare" if monster["rare_shown"]
				else "ui.grimoire.colours_usual")
	for section in OWNED_ONLY:
		_sections[section].visible = owned
	_tab_buttons["skills"].visible = owned
	_stats_badge.visible = owned and not _insight.available_actions(state, id, cap_source.call()).is_empty()
	_upgrades.visible = owned
	for stat in STATS:
		_stat_cells[stat].visible = owned
	_texts["stats"].visible = not owned
	_texts["stats"].text = tr("ui.grimoire.seen_not_captured"
			if Grimoire.status(state, definition.id) == Grimoire.SEEN else "ui.grimoire.not_captured")
	if owned:
		_show_owned(definition, state)
	_show_story(definition, state)
	_recap_text.text = _recap_of(definition)
	_chart.highlight(definition.element)
	show()
	show_tab(_tab if owned or _tab != "skills" else TABS[0])


func show_tab(tab: String) -> void:
	_tab = tab
	for other in TABS:
		_pages[other].visible = other == tab
		_tab_buttons[other].set_pressed_no_signal(other == tab)
	if tab == "stats" and _owned:
		upgrade_requested.emit(_monster_id)


## Whether there is a monster before and after this one in the list.
func set_neighbours(has_previous: bool, has_next: bool) -> void:
	_previous.disabled = not has_previous
	_next.disabled = not has_next


## Where the owner puts the progression screen, under the stats.
func get_upgrade_box() -> VBoxContainer:
	return _upgrades


func get_scroll() -> ScrollContainer:
	return _scroll


func get_monster_id() -> String:
	return _monster_id


func get_tab() -> String:
	return _tab


## True when the Stats tab shows a "!": an action of its buttons can be paid.
func has_stats_badge() -> bool:
	return _stats_badge.visible


func get_tab_button(tab: String) -> Button:
	return _tab_buttons[tab]


func get_name_text() -> String:
	return _name.text


func get_traits_text() -> String:
	return "%s · %s\n%s · %s" % ["element", "rarity", "lineage", "role"].map(
			func(kind: String) -> String: return _trait_labels[kind].text)


## The current stats, one per line, or that the monster is still to capture.
func get_stats_text() -> String:
	if _texts["stats"].visible:
		return _texts["stats"].text
	return "\n".join(STATS.map(func(stat: String) -> String: return _stat_cells[stat].text))


## Level, stars and power, as the header says them.
func get_progress_text() -> String:
	return "%s · %s · %s" % [_level.text,
			tr("ui.grimoire.awakening") % [_awakening, PlayerState.STARS_MAX], _power.text]


## Awakening stars lit in the header.
func get_lit_stars() -> int:
	return _stars.get_children().filter(func(star: Control) -> bool: return star.modulate == Color.WHITE).size()


func get_subtitle_text() -> String:
	return _subtitle.text


func get_story_text() -> String:
	return _texts["lore"].text


## The text of a section of SECTIONS.
func get_section_text(section: String) -> String:
	return _texts[section].text


func is_section_shown(section: String) -> bool:
	return _sections[section].visible


func get_thread_text() -> String:
	return _thread.text


func get_thread_hint_text() -> String:
	return _thread_hint.text


## The element of the islet under the monster, "" while it is unknown.
func get_backdrop_style() -> String:
	return _stage.element_id


func get_portrait() -> MonsterPortrait:
	return _stage.get_portrait()


func get_stage() -> ElementIslet:
	return _stage


func get_element_badge() -> ElementBadge:
	return _badge


## True while the sheet shows a monster awakened to the last star: its frame is golden.
func is_max_awakened() -> bool:
	return _max_awakened


func get_frame_color() -> Color:
	return (_frame.get_theme_stylebox(&"panel") as StyleBoxFlat).border_color


func get_stat_button(stat: String) -> Button:
	return _stat_cells[stat]


func get_skill_cards() -> Array[SkillCard]:
	return _skill_cards


func get_close_button() -> Button:
	return _close_button


func get_previous_button() -> Button:
	return _previous


func get_next_button() -> Button:
	return _next


func get_colours_button() -> Button:
	return _colours


func get_info_button() -> Button:
	return _info_button


## The line of the arrows and the sprite, where a swipe changes monster.
func get_header() -> Control:
	return _header


func is_recap_shown() -> bool:
	return _recap.visible


## The triangles of the recap, the monster's element lit.
func get_chart() -> ElementChart:
	return _chart


func get_recap_text() -> String:
	return _recap_text.text


func get_chapter_button(chapter: String) -> Button:
	return _chapter_buttons[chapter]


## Closes the recap. False when it was not open.
func close_recap() -> bool:
	var open := _recap.visible
	_recap.hide()
	return open


## Back at the top left, the name, the recap at the top right.
func _build_title(layout: VBoxContainer) -> void:
	_name.theme_type_variation = &"SectionLabel"
	_info_button.text = "i"
	_info_button.theme_type_variation = &"RoundButton"
	_info_button.custom_minimum_size = BUTTON
	_info_button.pressed.connect(func() -> void: _recap.show())
	ScreenTemplate.add_header(layout, _name, _close_button, _info_button)
	# A sheet closes rather than goes back.
	_close_button.pressed.connect(close_requested.emit)
	_close_button.text = "×"
	_close_button.tooltip_text = tr("ui.grimoire.close")


## The arrows around the islet in its rarity frame, then the trait chips and the progress.
func _build_header(layout: VBoxContainer) -> void:
	_header.alignment = BoxContainer.ALIGNMENT_CENTER
	_header.add_theme_constant_override(&"separation", 16)
	_header.mouse_filter = MOUSE_FILTER_STOP
	_header.gui_input.connect(_on_header_input)
	var column := VBoxContainer.new()
	column.add_theme_constant_override(&"separation", 2)
	layout.add_child(column)
	column.add_child(_header)
	for entry: Array in [[_previous, "<", -1], [_next, ">", 1]]:
		var button: Button = entry[0]
		button.text = entry[1]
		button.flat = true
		button.custom_minimum_size = BUTTON
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: step_requested.emit(entry[2]))
	_header.add_child(_previous)
	_stage.jumped.connect(_cry)
	_frame.add_child(_stage)
	_header.add_child(_frame)
	_header.add_child(_next)
	_colours.toggle_mode = true
	_colours.custom_minimum_size = Vector2(160, BUTTON.y)
	_colours.size_flags_horizontal = SIZE_SHRINK_CENTER
	_colours.hide()
	_colours.toggled.connect(func(on: bool) -> void: colours_chosen.emit(_monster_id, on))
	column.add_child(_colours)
	var traits := GridContainer.new()
	traits.columns = 2
	traits.size_flags_horizontal = SIZE_SHRINK_CENTER
	traits.add_theme_constant_override(&"h_separation", 4)
	traits.add_theme_constant_override(&"v_separation", 2)
	column.add_child(traits)
	_badge.custom_minimum_size = Vector2(20, 20)
	_badge.size_flags_vertical = SIZE_SHRINK_CENTER
	_role.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	var icons := {"element": _badge, "role": _role}
	for kind: String in ["element", "rarity", "lineage", "role"]:
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		_trait_labels[kind] = label
		var chip := _chip([icons[kind], label] if icons.has(kind) else [label])
		chip.custom_minimum_size = Vector2(132, 24)
		(chip.get_child(0) as HBoxContainer).alignment = BoxContainer.ALIGNMENT_CENTER
		traits.add_child(chip)
	_progress.alignment = FlowContainer.ALIGNMENT_CENTER
	_progress.add_theme_constant_override(&"h_separation", 8)
	column.add_child(_progress)
	_level.theme_type_variation = &"SmallLabel"
	_level.add_theme_color_override("font_color", UiPalette.GOLD)
	_progress.add_child(_chip([_level]))
	_stars.add_theme_constant_override(&"separation", 2)
	for i in PlayerState.STARS_MAX:
		var star := TextureRect.new()
		star.texture = UiIcons.texture("currency_awakening_shards")
		star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_stars.add_child(star)
	_progress.add_child(_stars)
	_power.theme_type_variation = &"SmallLabel"
	_progress.add_child(_power)


func _cry() -> void:
	var audio := AudioDirector.of(self)
	if audio:
		audio.play_cry(_monster_id)


## A pill holding `parts` in a row.
static func _chip(parts: Array) -> PanelContainer:
	var chip := PanelContainer.new()
	chip.theme_type_variation = &"Chip"
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	for part: Control in parts:
		row.add_child(part)
	chip.add_child(row)
	return chip


func _build_tabs(layout: VBoxContainer) -> void:
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 2)
	layout.add_child(bar)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	# A finger never holds perfectly still: a held button survives that much.
	_scroll.scroll_deadzone = 8
	layout.add_child(_scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	_scroll.add_child(body)
	for tab in TABS:
		var button := Button.new()
		button.text = tr("ui.grimoire.tab.%s" % tab)
		button.toggle_mode = true
		button.custom_minimum_size = BUTTON
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", 13)
		_narrow(button)
		button.pressed.connect(func() -> void:
			_scroll.scroll_vertical = 0
			show_tab(tab))
		bar.add_child(button)
		_tab_buttons[tab] = button
		if tab == "stats":
			_stats_badge = Badge.attach_alert(button)
		var page := VBoxContainer.new()
		page.add_theme_constant_override(&"separation", 4)
		page.hide()
		body.add_child(page)
		_pages[tab] = page
	for section in SECTIONS:
		_add_section(section, section if section in ["stats", "skills"] else "story")


## A tab keeps its whole name: small side margins.
static func _narrow(button: Button) -> void:
	var shared: Theme = load("res://ui/themes/main_theme.tres")
	for state: StringName in [&"normal", &"hover", &"pressed", &"disabled"]:
		var box: StyleBox = shared.get_stylebox(state, &"Button").duplicate()
		box.content_margin_left = 2.0
		box.content_margin_right = 2.0
		button.add_theme_stylebox_override(state, box)



## A box with a text; on the story tab it is a card that its header folds.
func _add_section(section: String, tab: String) -> void:
	var box: Container = PanelContainer.new() if tab == "story" else VBoxContainer.new()
	var body := VBoxContainer.new()
	body.add_theme_constant_override(&"separation", 4)
	_pages[tab].add_child(box)
	if tab == "story":
		box.theme_type_variation = &"Card"
		var column := VBoxContainer.new()
		box.add_child(column)
		var header := Button.new()
		header.flat = true
		header.toggle_mode = true
		header.custom_minimum_size = BUTTON
		header.alignment = HORIZONTAL_ALIGNMENT_LEFT
		header.focus_mode = FOCUS_NONE
		# Lets a finger drag scroll the tab.
		header.mouse_filter = MOUSE_FILTER_PASS
		header.toggled.connect(func(_on: bool) -> void: _fold(section))
		column.add_child(header)
		column.add_child(body)
		_headers[section] = header
		_bodies[section] = body
	else:
		box.add_theme_constant_override(&"separation", 4)
		box.add_child(body)
		body.size_flags_vertical = SIZE_EXPAND_FILL
	var text := _label(&"")
	body.add_child(text)
	_sections[section] = box
	_texts[section] = text


## Shows or hides a story card's content, as its header is down or up.
func _fold(section: String) -> void:
	var open: bool = _headers[section].button_pressed
	_bodies[section].visible = open
	_headers[section].text = "%s  %s" % ["-" if open else "+",
			tr("ui.grimoire.section.%s" % section)]


## One card open: the tale of an owned monster, else where to capture it.
func _fold_all_but(section: String) -> void:
	for other: String in _headers:
		_headers[other].set_pressed_no_signal(other == section)
		_fold(other)


func get_section_button(section: String) -> Button:
	return _headers[section]


func is_section_open(section: String) -> bool:
	return _bodies[section].visible


func _label(variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Two columns of stats, each its icon and value; a tap tells what it means.
func _build_stats() -> void:
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override(&"h_separation", 8)
	grid.add_theme_constant_override(&"v_separation", 2)
	_sections["stats"].add_child(grid)
	for stat in STATS:
		var cell := Button.new()
		cell.theme_type_variation = &"CardButton"
		cell.icon = UiIcons.texture("stat_%s" % stat, 24)
		cell.custom_minimum_size = Vector2(0, 48)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.pressed.connect(func() -> void: InfoTooltip.show_term(cell, stat))
		grid.add_child(cell)
		_stat_cells[stat] = cell


## The subtitle over the lore, and the Thread of Fate with its bar.
func _build_story() -> void:
	_subtitle = _label(&"SmallLabel")
	_bodies["lore"].add_child(_subtitle)
	_bodies["lore"].move_child(_subtitle, 0)
	var box: VBoxContainer = _bodies["thread"]
	_texts["thread"].hide()
	_thread.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(_thread)
	_thread_bar.custom_minimum_size = Vector2(0, 8)
	_thread_bar.show_percentage = false
	box.add_child(_thread_bar)
	_thread_hint = _label(&"SmallLabel")
	box.add_child(_thread_hint)


## Over the sheet: what the element, role and lineage mean, and the way to the Book.
func _build_recap() -> void:
	_recap.color = Color(0, 0, 0, 0.8)
	_recap.hide()
	add_child(_recap)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	_recap.add_child(panel)
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override(&"separation", 8)
	panel.add_child(outer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.add_theme_constant_override(&"separation", 8)
	scroll.add_child(box)
	_recap_text.theme_type_variation = &"SmallLabel"
	_recap_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_recap_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_chart)
	box.add_child(_recap_text)
	var links := VBoxContainer.new()
	links.add_theme_constant_override(&"separation", 8)
	box.add_child(links)
	for chapter in CHAPTERS:
		var button := Button.new()
		button.text = tr("book.%s.title" % chapter)
		button.icon = UiIcons.texture("nav_grimoire")
		button.custom_minimum_size = BUTTON
		button.pressed.connect(func() -> void:
			_recap.hide()
			book_requested.emit(chapter))
		links.add_child(button)
		_chapter_buttons[chapter] = button
	var close := Button.new()
	close.text = tr("ui.grimoire.close")
	close.theme_type_variation = &"PrimaryButton"
	close.custom_minimum_size = BUTTON
	close.pressed.connect(_recap.hide)
	outer.add_child(close)


## Element matchups, then the role and the lineage in their glossary words.
func _recap_of(definition: MonsterDef) -> String:
	return "\n".join(PackedStringArray([
			_elements_line("ui.grimoire.strong", Grimoire.strong_against(definition.element)),
			_elements_line("ui.grimoire.weak", Grimoire.weak_against(definition.element)),
			"", tr(Glossary.title_key(definition.role)),
			tr(Glossary.text_key(definition.role)),
			"", tr(Glossary.title_key(definition.lineage)),
			tr(Glossary.text_key(definition.lineage))]))


static func _rarity_frame(rarity: String) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	# Only the border: nothing behind the islet.
	box.draw_center = false
	box.border_color = RARITY_COLORS.get(rarity, UiPalette.MUTED)
	box.set_border_width_all(FRAME_BORDER)
	box.set_corner_radius_all(8)
	box.set_content_margin_all(FRAME_BORDER)
	return box


func _show_owned(definition: MonsterDef, state: PlayerState) -> void:
	var id := definition.id
	var owned := state.get_monster(id)
	var current := _insight.stats(state, id)
	for stat in STATS:
		_stat_cells[stat].text = tr("ui.grimoire.%s" % stat) \
				% NumberFormat.compact(current.get(stat))
	_level.text = tr("ui.grimoire.level") % owned["level"]
	_awakening = int(owned["stars"])
	for i in PlayerState.STARS_MAX:
		(_stars.get_child(i) as Control).modulate = Color.WHITE if i < _awakening else Color(0, 0, 0, 0.55)
	_power.text = tr("ui.team.power") % NumberFormat.compact(_insight.power(state, id))
	_show_skills(definition)
	_subtitle.text = tr("monster.%s.description" % id)
	var key := "monster.%s.grimoire" % id
	var story := tr(key)
	_texts["lore"].text = tr("ui.grimoire.blank_page") if story == key else story


## A card for the passive and one for the ultimate.
func _show_skills(definition: MonsterDef) -> void:
	for card in _skill_cards:
		card.get_parent().remove_child(card)
		card.queue_free()
	_skill_cards.clear()
	_texts["skills"].hide()
	for skill_id: String in [definition.passive_id, definition.ultimate_id]:
		if skill_id == "":
			continue
		var card := SkillCard.new()
		_sections["skills"].add_child(card)
		card.show_skill(skill_id, _skill_info.describe(skill_id))
		_skill_cards.append(card)


func _show_story(definition: MonsterDef, state: PlayerState) -> void:
	_texts["lineage"].text = tr("lineage.%s.name" % definition.lineage)
	var links: PackedStringArray = []
	for link: Dictionary in _info.found_links(state, definition.id):
		links.append("%s\n%s" % [tr("ui.grimoire.link_with") % [
				tr("link.%s.name" % link["id"]), tr("monster.%s.name" % link["partner"])],
				tr("link.%s.lore" % link["id"])])
	_sections["links"].visible = not links.is_empty()
	_texts["links"].text = "\n\n".join(links)
	_texts["sources"].text = _sources_text(definition.id)
	_show_thread(definition.rarity, state.get_thread_of_fate(definition.id))


func _elements_line(key: String, elements: PackedStringArray) -> String:
	var names := Array(elements).map(
			func(element: String) -> String: return tr("element.%s.name" % element))
	return tr(key) % ", ".join(PackedStringArray(names))


func _sources_text(id: String) -> String:
	var sources := _info.sources(id)
	var lines: PackedStringArray = []
	var in_the_mist := false
	for region: String in sources["campaign"]:
		if _campaign.is_region_open(region, _shown_state):
			lines.append(tr("ui.grimoire.source_levels") % [tr(Campaign.region_key(region, true)),
					_numbers(sources["campaign"][region])])
		else:
			in_the_mist = true
	if in_the_mist:
		lines.append(tr("ui.region.hidden_place"))
	if not sources["well"].is_empty():
		lines.append(tr("ui.grimoire.source_well") % _numbers(sources["well"]))
	return tr("ui.grimoire.source_none") if lines.is_empty() else "\n".join(lines)


func _numbers(numbers: Array) -> String:
	return ", ".join(PackedStringArray(numbers.map(
			func(number: int) -> String: return str(number))))


func _show_thread(rarity: String, thread: int) -> void:
	var guaranteed := _capture.guaranteed_at(rarity)
	_thread.text = tr("ui.grimoire.thread") % [thread, guaranteed]
	_thread_bar.max_value = guaranteed
	_thread_bar.value = thread
	var guardian := rarity == CaptureRules.GUARDIAN_ONLY_RARITY
	_thread_hint.text = tr("ui.grimoire.guardian_only") if guardian else ""
	_thread_hint.visible = guardian


## A swipe to the left goes to the next monster, to the right to the one before.
func _on_header_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_drag_from = button.position.x
	elif not is_nan(_drag_from):
		var moved := button.position.x - _drag_from
		_drag_from = NAN
		var step := 1 if moved < 0.0 else -1
		if absf(moved) >= SWIPE_DISTANCE and not (_next if step > 0 else _previous).disabled:
			step_requested.emit(step)

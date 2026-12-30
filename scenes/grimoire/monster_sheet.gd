class_name MonsterSheet
extends PanelContainer
## One monster (E10-23, #797, #850), from the Grimoire or the team: a header that stays (the landscape
## of its element behind, its name plate in the rarity's colour, the monster at three times its size on
## its islet with a glow of its rarity, arrows or a swipe to the neighbours, a "?" recap leading to the
## Book) over a wood panel with its star plate astride: level, element, role and power on one line, then
## three tabs: stats with the relic and talent slots (the progression screen, put there by the owner,
## E10-31), skills, story with the traits. The level and awakening buttons of an owned monster are
## pinned at the bottom of the stats tab. A monster not owned keeps its skills and lore hidden and says where to find
## it, one never met its name too. Every value comes from the core.

## The stats tab shows an owned monster: the owner fills its upgrades.
signal upgrade_requested(monster_id: String)
## The × of the header: the owner closes the sheet.
signal earn_requested(currency: String)
signal close_requested
## The player picked the usual or the rare colours of a monster that has both (E4, #736).
signal colours_chosen(monster_id: String, rare: bool)
signal form_chosen(monster_id: String, shown: bool)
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
const LANDSCAPE := "res://assets/sprites/ambiance/el_%s.png"
## The islet and its monster, at three times their pixels.
const STAGE_SCALE := 1.5
const STAGE_HEIGHT := 120.0
const STAGE_LIFT := -44.0
## The landscape on a screen with spare height: three times the art, down to the star plate (#975).
const TALL_LANDSCAPE := 1.5
const STAT_TILE_HEIGHT := 62.0
const NAME_SIZE := 20
## A longer name gets a smaller font, down to `NAME_MIN_SIZE`, to stay on one line.
const NAME_WIDTH := 200.0
const NAME_MIN_SIZE := 14
const GLOW_ALPHA := 0.08
const GLOW_RADIUS := 86.0
const STAT_COLORS := {"hp": Color("d9544d"), "atk": Color("ef8a3c"), "def": Color("4d8fd1"),
		"spd": Color("e8c94a")}
const BAR_SECONDS := 0.5
const SIDE_MARGIN := 12
## Between the rows of the Stats tab.
const ROW_GAP := 8
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
var _friendship: Friendship
var _heart_plate := Button.new()
var _heart_badge: Badge
var _page_button := Button.new()
var _friend_card := FriendshipCard.new()
var _story_page := StoryPage.new()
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
var _star_plate := PanelContainer.new()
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
var _stat_values := {}  # stat -> Label
var _stat_bars := {}  # stat -> ProgressBar
var _stat_texts := {}  # stat -> String
var _landscape := ScreenBanner.new(LANDSCAPE % "mist")
var _living := LivingBackground.new()
var _pinned := HBoxContainer.new()
var _glow_color := UiPalette.MUTED
var _glow := Control.new()
var _shown_level := 0
var _header := HBoxContainer.new()
## The header's column and the wood panel's: one of them takes the spare height.
var _top := VBoxContainer.new()
var _bottom := VBoxContainer.new()
var _frame := Control.new()
var _stage := ElementIslet.new()
var _max_awakened := false
var _badge := ElementBadge.new()
var _role := TextureRect.new()
## Element, rarity, lineage and role, one chip each.
var _trait_labels := {}  # "element" | "rarity" | "lineage" | "role" -> Label
## Level pill, awakening stars and power, of an owned monster.
var _progress := HBoxContainer.new()
var _level := Label.new()
var _stars := HBoxContainer.new()
var _power := Label.new()
var _awakening := 0
var _name := Label.new()
var _close_button := Button.new()
var _info_button := Button.new()
var _colours := Button.new()
var _form := Button.new()
var _previous := Button.new()
var _next := Button.new()
## Souls and gold owned, over the arrows.
var _plates := {"souls": OwnedPlate.new(), "gold": OwnedPlate.new()}
var _recap := ColorRect.new()
var _recap_text := Label.new()
var _chart := ElementChart.new()
var _chapter_chip := Button.new()
var _chapter_buttons := {}  # chapter -> Button
var _thread := Label.new()
var _thread_bar := ProgressBar.new()
var _thread_hint: Label
var _subtitle: Label
var _scroll := ScrollContainer.new()


func _ready() -> void:
	theme_type_variation = &"Backdrop"
	# The landscape runs from edge to edge, behind everything.
	var art := Control.new()
	art.mouse_filter = MOUSE_FILTER_IGNORE
	art.add_child(_landscape)
	art.add_child(_living)
	add_child(art)
	var margin := MarginContainer.new()
	for side: String in ["left", "right"]:
		margin.add_theme_constant_override("margin_%s" % side, SIDE_MARGIN)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 4)
	add_child(margin)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override(&"separation", 4)
	margin.add_child(layout)
	_build_title(layout)
	_build_header(layout)
	# The star plate sits astride the top of the panel.
	_bottom.add_theme_constant_override(&"separation", -8)
	layout.add_child(_bottom)
	_build_star_plate(_bottom)
	_top.resized.connect(_fit_scene)
	_star_plate.item_rect_changed.connect(_fit_scene)
	_bottom.item_rect_changed.connect(_fit_scene)
	var panel := PanelContainer.new()
	panel.size_flags_vertical = SIZE_EXPAND_FILL
	# Drawn under the star plate, which is above it in the column: no z_index (#962).
	panel.show_behind_parent = true
	_bottom.add_child(panel)
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override(&"separation", 4)
	panel.add_child(inner)
	_build_level_line(inner)
	_build_tabs(inner)
	_build_stats()
	_pages["stats"].add_child(_upgrades)
	_pages["stats"].add_theme_constant_override(&"separation", ROW_GAP)
	_pages["skills"].add_child(_colours)
	_pages["skills"].add_child(_form)
	_build_traits()
	_build_story()
	_pinned.add_theme_constant_override(&"separation", 8)
	_pinned.hide()
	inner.add_child(_pinned)
	_build_recap()
	_build_friendship()


func setup(loader: DataLoader) -> void:
	_capture = CaptureRules.load_from(loader)
	_info = Grimoire.load_from(loader)
	_campaign = Campaign.load_from(loader)
	_insight = TeamInsight.load_from(loader)
	_skill_info = SkillInfo.load_from(loader)
	_chart.setup(loader)
	_friendship = Friendship.load_from(loader)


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
	# A level gained while looking: the bars grow and the monster hops.
	var leveled: bool = visible and id == _monster_id and owned \
			and int(state.get_monster(id)["level"]) > _shown_level
	_shown_level = int(state.get_monster(id)["level"]) if owned else 0
	_monster_id = id
	_owned = owned
	_recap.hide()
	_story_page.hide()
	if id != _friend_card.get_meta(&"id", ""):
		_friend_card.hide()
	var known := Grimoire.status(state, id) != Grimoire.UNKNOWN
	_name.text = tr("monster.%s.name" % id) if known else tr(UNKNOWN_NAME_KEY)
	_fit_name()
	_name.add_theme_color_override("font_color", RARITY_COLORS.get(definition.rarity,
			UiPalette.MUTED).lightened(0.45) if known else UiPalette.TEXT)
	_stage.show_monster(id, definition.element, owned)
	_fit_monster.call_deferred()
	_landscape.set_art(LANDSCAPE % definition.element)
	_max_awakened = owned and int(state.get_monster(id)["stars"]) >= PlayerState.STARS_MAX
	_glow_color = UiPalette.GLOW if _max_awakened \
			else RARITY_COLORS.get(definition.rarity, UiPalette.MUTED)
	# A common has no glow: its grey read as a disc behind the monster.
	_glow.visible = _max_awakened or definition.rarity != "common"
	_glow.queue_redraw()
	_living.set_element(definition.element,
			_max_awakened and state.get_monster(id)["awakened_shown"])
	_badge.element_id = definition.element
	_stage.element_id = definition.element if known else ""
	_role.texture = UiIcons.texture("role_%s" % definition.role, 24)
	for kind: String in _trait_labels:
		_trait_labels[kind].text = tr("%s.%s.name" % [kind, definition.get(kind)])
	_trait_labels["rarity"].add_theme_color_override("font_color",
			RARITY_COLORS.get(definition.rarity, UiPalette.TEXT).lightened(0.45))
	_level.visible = owned
	_power.visible = owned
	_star_plate.visible = owned
	for currency: String in _plates:
		_plates[currency].visible = owned
		_plates[currency].show_total(currency, state.get_currency(currency))
	var monster := state.get_monster(id)
	_colours.visible = owned and monster.get("rare_colours", false)
	if _colours.visible:
		_colours.set_pressed_no_signal(monster["rare_shown"])
		_colours.text = tr("ui.grimoire.colours_rare" if monster["rare_shown"]
				else "ui.grimoire.colours_usual")
	_form.visible = owned and monster["stars"] >= PlayerState.STARS_MAX
	if _form.visible:
		_form.set_pressed_no_signal(monster["awakened_shown"])
		_form.text = tr("ui.grimoire.form_shown" if monster["awakened_shown"]
				else "ui.grimoire.form_hidden")
	for section in OWNED_ONLY:
		_sections[section].visible = owned
	_tab_buttons["skills"].visible = owned
	_stats_badge.visible = owned and not _insight.available_actions(state, id, cap_source.call()).is_empty()
	_upgrades.visible = owned
	for stat in STATS:
		_stat_cells[stat].visible = owned
		_stat_cells[stat].get_parent().visible = owned
	_texts["stats"].visible = not owned
	_texts["stats"].text = tr("ui.grimoire.seen_not_captured"
			if Grimoire.status(state, definition.id) == Grimoire.SEEN else "ui.grimoire.not_captured")
	if owned:
		_show_owned(definition, state, leveled)
	else:
		_stat_texts.clear()
		_texts["stats"].text += "\n\n" + _sources_text(id)
	_show_story(definition, state)
	_show_friendship()
	_recap_text.text = _recap_of(definition)
	_chart.highlight(definition.element)
	show()
	show_tab(_tab if owned or _tab != "skills" else TABS[0])
	if leveled:
		_stage.get_portrait().hop()


func show_tab(tab: String) -> void:
	_tab = tab
	# Stats never scrolls (#963); the other tabs do when their text is longer, with no bar, which
	# would eat a margin.
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED if tab == "stats" \
			else ScrollContainer.SCROLL_MODE_SHOW_NEVER
	for other in TABS:
		_pages[other].visible = other == tab
		_tab_buttons[other].set_pressed_no_signal(other == tab)
	_pinned.visible = tab == "stats" and _owned
	# Under an owned monster's stats the panel keeps its own height, stuck to the bottom: the
	# spare height goes to the scene, the monster centred in it.
	var compact: bool = _pinned.visible
	_top.size_flags_vertical = SIZE_EXPAND_FILL if compact else SIZE_FILL
	_bottom.size_flags_vertical = SIZE_FILL if compact else SIZE_EXPAND_FILL
	if tab == "stats" and _owned:
		upgrade_requested.emit(_monster_id)


## Whether there is a monster before and after this one in the list.
func set_neighbours(has_previous: bool, has_next: bool) -> void:
	_previous.disabled = not has_previous
	_next.disabled = not has_next


## Where the owner pins the level and awakening buttons.
func get_pinned_box() -> HBoxContainer:
	return _pinned


func get_living() -> LivingBackground:
	return _living


func get_landscape_zoom() -> float:
	return _landscape.get_zoom()


func get_landscape() -> String:
	return _landscape.get_art()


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
		return _texts["stats"].text.get_slice("\n", 0)
	return "\n".join(STATS.map(func(stat: String) -> String: return _stat_texts.get(stat, "")))


## The fill of a stat's bar, from 0 to 1.
func get_stat_share(stat: String) -> float:
	var bar: ProgressBar = _stat_bars[stat]
	return bar.value / bar.max_value


## Level, stars and power, as the header says them.
func get_progress_text() -> String:
	return "%s · %s · %s" % [_level.text,
			tr("ui.grimoire.awakening") % [_awakening, PlayerState.STARS_MAX], _power.text]


## Awakening stars lit in the header.
func get_lit_stars() -> int:
	var off := UiIcons.texture("star_off", 24)
	return _stars.get_children().filter(func(star: TextureRect) -> bool: return star.texture != off).size()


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


## True while the sheet shows a monster awakened to the last star: its glow is golden.
func is_max_awakened() -> bool:
	return _max_awakened


## The colour of the glow: the rarity, gold once fully awakened.
func get_frame_color() -> Color:
	return _glow_color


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


func get_form_button() -> Button:
	return _form


func get_colours_button() -> Button:
	return _colours


func get_info_button() -> Button:
	return _info_button


## The line of the arrows and the sprite, where a swipe changes monster.
func get_header() -> Control:
	return _header


func get_lineage_chip() -> Button:
	return _chapter_chip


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


func _fit_name() -> void:
	var font := _name.get_theme_font(&"font")
	var font_size := NAME_SIZE
	while font_size > NAME_MIN_SIZE and font.get_string_size(_name.text,
			HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > NAME_WIDTH:
		font_size -= 1
	_name.add_theme_font_size_override(&"font_size", font_size)


## The heart plate at the left of the islet (under the souls arrow), the page button of the
## story tab, and the card and page over the sheet.
func _build_friendship() -> void:
	_heart_plate.theme_type_variation = &"RoundButton"
	_heart_plate.custom_minimum_size = BUTTON
	_heart_plate.icon = HeartsRow.TEXTURES["full"]
	_heart_plate.expand_icon = true
	_heart_plate.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_heart_plate.size = Vector2(64, BUTTON.y)
	_heart_plate.position = Vector2(0, BUTTON.y + 4)
	_heart_plate.pressed.connect(_open_friendship)
	_previous.add_child(_heart_plate)
	_heart_badge = Badge.attach_alert(_heart_plate)
	_heart_badge.offset_top = -10.0
	_heart_badge.offset_left = -18.0
	_heart_badge.offset_right = 6.0
	_page_button.text = tr("ui.friendship.read_page")
	_page_button.custom_minimum_size = BUTTON
	_page_button.pressed.connect(_read_page)
	_pages["story"].add_child(_page_button)
	_friend_card.pet_requested.connect(_pet)
	_friend_card.page_requested.connect(_read_page)
	add_child(_friend_card)
	add_child(_story_page)


func _show_friendship() -> void:
	_heart_plate.visible = _owned
	var has_page := _owned and "page" in _friendship.opened(_shown_state, _monster_id)
	_page_button.visible = has_page
	if not _owned:
		return
	_heart_plate.text = str(_friendship.hearts(_shown_state, _monster_id))
	_heart_badge.visible = _friendship.has_new_page(_shown_state, _monster_id)
	if _friend_card.visible:
		_friend_card.show_friendship(_friendship, _shown_state, _monster_id, clock.call())


func _open_friendship() -> void:
	_friend_card.set_meta(&"id", _monster_id)
	_friend_card.show_friendship(_friendship, _shown_state, _monster_id, clock.call())


func _pet() -> void:
	_friendship.pet(_shown_state, _monster_id, clock.call())
	_stage.get_portrait().hop()
	_show_friendship()


func _read_page() -> void:
	_story_page.show_page(_monster_id)
	_friendship.read_page(_shown_state, _monster_id, clock.call())
	_show_friendship()


func get_heart_plate() -> Button:
	return _heart_plate


func get_friendship_card() -> FriendshipCard:
	return _friend_card


func get_story_page() -> StoryPage:
	return _story_page


func has_page_alert() -> bool:
	return _heart_badge.visible


## Closes the page, else the card; false with neither open.
func close_friendship() -> bool:
	for popup: GamePopup in [_story_page, _friend_card]:
		if popup.visible:
			popup.hide()
			return true
	return false


## Back at the top left, the name, the recap at the top right.
func _build_title(layout: VBoxContainer) -> void:
	_name.theme_type_variation = &"TitleLabel"
	_name.add_theme_font_size_override(&"font_size", NAME_SIZE)
	_info_button.text = "?"
	_info_button.theme_type_variation = &"RoundButton"
	_info_button.custom_minimum_size = BUTTON
	_info_button.pressed.connect(func() -> void: _recap.show())
	ScreenTemplate.add_header(layout, _name, _close_button, _info_button)
	# A sheet closes rather than goes back.
	_close_button.pressed.connect(close_requested.emit)
	_close_button.text = "‹"
	_close_button.tooltip_text = tr("ui.grimoire.close")
	# The name on its plate, over the landscape.
	var plate := PanelContainer.new()
	plate.theme_type_variation = &"Card"
	plate.size_flags_horizontal = SIZE_EXPAND_FILL
	plate.size_flags_vertical = SIZE_SHRINK_CENTER
	var header := _name.get_parent()
	var index := _name.get_index()
	header.remove_child(_name)
	header.add_child(plate)
	header.move_child(plate, index)
	plate.add_child(_name)


## On a tall screen the island comes down to the arrows and the landscape grows to the star plate.
func _fit_scene() -> void:
	var spare := _top.size.y - _top.get_combined_minimum_size().y
	var drop := clampf(spare / 2.0, 0.0, -STAGE_LIFT)
	_stage.position.y = STAGE_LIFT + drop
	_glow.position.y = STAGE_HEIGHT / 2.0 + drop
	var plate_y := _star_plate.global_position.y - global_position.y
	_landscape.zoom(TALL_LANDSCAPE if plate_y > ScreenBanner.SIZE.y else 1.0)
	_living.offset_bottom = ScreenBanner.SIZE.y * _landscape.get_zoom()
	_fit_monster.call_deferred()


## The name and the buttons stay above the picture: a tall monster shrinks to fit under them.
func _fit_monster() -> void:
	var feet := _frame.global_position.y + _stage.position.y + ElementIslet.FEET * STAGE_SCALE
	var header_end := _close_button.get_global_rect().end.y
	_stage.fit_height((feet - header_end) / STAGE_SCALE - ElementIslet.FLOAT_PIXELS)


## The arrows around the islet and its glow, then the trait chips and the progress.
func _build_header(layout: VBoxContainer) -> void:
	_header.alignment = BoxContainer.ALIGNMENT_CENTER
	_header.add_theme_constant_override(&"separation", 8)
	_header.mouse_filter = MOUSE_FILTER_STOP
	_header.gui_input.connect(_on_header_input)
	_top.add_theme_constant_override(&"separation", 4)
	_top.alignment = BoxContainer.ALIGNMENT_CENTER
	layout.add_child(_top)
	# Drawn under the name plate and its buttons, like the panel under the star plate: no z_index.
	_top.show_behind_parent = true
	_top.add_child(_header)
	for entry: Array in [[_previous, "<", -1], [_next, ">", 1]]:
		var button: Button = entry[0]
		button.text = entry[1]
		button.theme_type_variation = &"RoundButton"
		button.custom_minimum_size = BUTTON
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		button.pressed.connect(func() -> void: step_requested.emit(entry[2]))
	_header.add_child(_previous)
	_stage.jumped.connect(_cry)
	var stage_size := ElementIslet.SIZE * STAGE_SCALE
	_frame.custom_minimum_size = Vector2(stage_size.x, STAGE_HEIGHT)
	_frame.mouse_filter = MOUSE_FILTER_IGNORE
	_glow.mouse_filter = MOUSE_FILTER_IGNORE
	_glow.position = Vector2(stage_size.x / 2.0, STAGE_HEIGHT / 2.0)
	_glow.draw.connect(func() -> void:
		for i in 4:
			_glow.draw_circle(Vector2.ZERO, GLOW_RADIUS - i * 16.0, Color(_glow_color.lightened(0.4), GLOW_ALPHA)))
	_frame.add_child(_glow)
	_stage.scale = Vector2.ONE * STAGE_SCALE
	_stage.size = ElementIslet.SIZE
	_stage.position.y = STAGE_LIFT
	_frame.add_child(_stage)
	_header.add_child(_frame)
	_header.add_child(_next)
	_build_plates()
	_colours.toggle_mode = true
	_colours.custom_minimum_size = Vector2(160, BUTTON.y)
	_colours.size_flags_horizontal = SIZE_SHRINK_CENTER
	_colours.hide()
	_colours.toggled.connect(func(on: bool) -> void: colours_chosen.emit(_monster_id, on))
	_form.toggle_mode = true
	_form.custom_minimum_size = _colours.custom_minimum_size
	_form.size_flags_horizontal = SIZE_SHRINK_CENTER
	_form.hide()
	_form.toggled.connect(func(on: bool) -> void: form_chosen.emit(_monster_id, on))


## At the height of the monster's head, against the screen edges, above the arrows.
func _build_plates() -> void:
	for entry: Array in [["souls", _previous, 0.0], ["gold", _next, BUTTON.x - OwnedPlate.SIZE.x]]:
		var plate: OwnedPlate = _plates[entry[0]]
		plate.position = Vector2(entry[2], -OwnedPlate.SIZE.y - 4)
		plate.earn_requested.connect(earn_requested.emit)
		(entry[1] as Button).add_child(plate)


## The plate of "souls" or "gold".
func get_plate(currency: String) -> OwnedPlate:
	return _plates[currency]


## A red edge on the plates of the currencies the next level lacks.
func mark_short(currencies: PackedStringArray) -> void:
	for currency: String in _plates:
		var plate: OwnedPlate = _plates[currency]
		plate.show_total(currency, _shown_state.get_currency(currency), currency in currencies)


func _build_star_plate(layout: VBoxContainer) -> void:
	_star_plate.theme_type_variation = &"Card"
	_star_plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	layout.add_child(_star_plate)
	_stars.add_theme_constant_override(&"separation", 8)
	for i in PlayerState.STARS_MAX:
		var star := TextureRect.new()
		star.texture = UiIcons.texture("currency_awakening_shards", 24)
		star.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		_stars.add_child(star)
	_star_plate.add_child(_stars)


## Level, element, role and power.
func _build_level_line(layout: VBoxContainer) -> void:
	_progress.add_theme_constant_override(&"separation", 8)
	layout.add_child(_progress)
	_level.theme_type_variation = &"TitleLabel"
	_level.add_theme_font_size_override(&"font_size", NAME_SIZE)
	_level.add_theme_color_override("font_color", UiPalette.GOLD)
	_progress.add_child(_level)
	_badge.custom_minimum_size = Vector2(24, 24)
	_badge.size_flags_vertical = SIZE_SHRINK_CENTER
	_progress.add_child(_badge)
	_role.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	_progress.add_child(_role)
	_power.theme_type_variation = &"SmallLabel"
	_power.size_flags_horizontal = SIZE_EXPAND_FILL
	_power.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_progress.add_child(_power)


## Element, role, lineage and rarity, at the top of the story.
func _build_traits() -> void:
	var traits := HFlowContainer.new()
	traits.alignment = FlowContainer.ALIGNMENT_CENTER
	traits.add_theme_constant_override(&"h_separation", 4)
	traits.add_theme_constant_override(&"v_separation", 2)
	_pages["story"].add_child(traits)
	_pages["story"].move_child(traits, 0)
	for kind: String in ["element", "role", "lineage", "rarity"]:
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		_trait_labels[kind] = label
		if kind == "lineage":
			traits.add_child(_lineage_chip(label))
			continue
		var chip := _chip([label])
		chip.size_flags_vertical = SIZE_SHRINK_CENTER
		traits.add_child(chip)


## The lineage is a chip that opens its page of the Book.
func _lineage_chip(label: Label) -> Button:
	var chip := _chapter_chip
	chip.custom_minimum_size = Vector2(0, 44)
	chip.size_flags_vertical = SIZE_SHRINK_CENTER
	var box: StyleBox = (load("res://ui/themes/main_theme.tres") as Theme) \
			.get_stylebox(&"panel", &"Chip")
	for state: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		chip.add_theme_stylebox_override(state, box)
	label.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", UiPalette.GOLD)
	chip.add_child(label)
	label.minimum_size_changed.connect(func() -> void:
		chip.custom_minimum_size.x = label.get_minimum_size().x + 20.0)
	chip.pressed.connect(func() -> void: book_requested.emit("lineages"))
	return chip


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
	# One segmented control.
	var segments := PanelContainer.new()
	segments.theme_type_variation = &"Card"
	var tight: StyleBox = (load("res://ui/themes/main_theme.tres") as Theme) \
			.get_stylebox(&"panel", &"Card").duplicate()
	tight.set_content_margin_all(2)
	segments.add_theme_stylebox_override(&"panel", tight)
	layout.add_child(segments)
	var bar := HBoxContainer.new()
	bar.add_theme_constant_override(&"separation", 0)
	segments.add_child(bar)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	# A finger never holds perfectly still: a held button survives that much.
	_scroll.scroll_deadzone = 8
	layout.add_child(_scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = SIZE_EXPAND_FILL
	body.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.add_child(body)
	for tab in TABS:
		var button := Button.new()
		button.text = tr("ui.grimoire.tab.%s" % tab)
		button.toggle_mode = true
		button.custom_minimum_size = BUTTON
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.add_theme_font_size_override(&"font_size", 13)
		_narrow(button)
		button.add_theme_stylebox_override(&"normal", StyleBoxEmpty.new())
		_frame_when_selected(button)
		button.add_theme_constant_override(&"outline_size", 0)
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


## The selected tab wears the frame of the selected segments (#932).
static func _frame_when_selected(button: Button) -> void:
	var shared: Theme = load("res://ui/themes/main_theme.tres")
	var frame: StyleBox = shared.get_stylebox(&"normal", &"SelectedButton").duplicate()
	frame.content_margin_left = 2.0
	frame.content_margin_right = 2.0
	for state: StringName in [&"pressed", &"hover_pressed"]:
		button.add_theme_stylebox_override(state, frame)
	for color: StringName in [&"font_pressed_color", &"font_hover_pressed_color"]:
		button.add_theme_color_override(color, UiThemeBuilder.SELECTED_TEXT)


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


## Four tiles in a row, each the stat's icon, value and a bar against the best of the game at this
## level; a tap tells what it means.
func _build_stats() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 4)
	_sections["stats"].add_child(row)
	for stat in STATS:
		var cell := Button.new()
		cell.theme_type_variation = &"CardButton"
		cell.tooltip_text = tr("ui.monster.stat_%s" % stat)
		cell.custom_minimum_size = Vector2(0, STAT_TILE_HEIGHT)
		cell.size_flags_horizontal = SIZE_EXPAND_FILL
		cell.mouse_filter = Control.MOUSE_FILTER_PASS
		cell.pressed.connect(func() -> void: InfoTooltip.show_term(cell, stat))
		row.add_child(cell)
		_stat_cells[stat] = cell
		_fill_stat(cell, stat)


func _fill_stat(cell: Button, stat: String) -> void:
	var column := VBoxContainer.new()
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 6)
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 2)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	cell.add_child(column)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture("stat_%s" % stat, 24)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	column.add_child(icon)
	var value := _label(&"SmallLabel")
	value.autowrap_mode = TextServer.AUTOWRAP_OFF
	column.add_child(value)
	_stat_values[stat] = value
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = STAT_COLORS[stat]
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override(&"fill", fill)
	column.add_child(bar)
	_stat_bars[stat] = bar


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
			tr(Glossary.text_key(definition.lineage)),
			"", tr("ui.grimoire.bars_hint")]))


func _show_owned(definition: MonsterDef, state: PlayerState, grow: bool) -> void:
	var id := definition.id
	var owned := state.get_monster(id)
	var current := _insight.stats(state, id)
	var best := _insight.best_stats(int(owned["level"]))
	for stat in STATS:
		var value := NumberFormat.compact(current.get(stat))
		_stat_texts[stat] = tr("ui.grimoire.%s" % stat) % value
		_stat_values[stat].text = value
		var bar: ProgressBar = _stat_bars[stat]
		bar.max_value = maxf(best[stat], 1.0)
		bar.step = 0.0
		if grow and not Motion.is_reduced() and is_inside_tree():
			create_tween().tween_property(bar, "value", float(current.get(stat)), BAR_SECONDS)
		else:
			bar.value = current.get(stat)
	_level.text = tr("ui.grimoire.level") % owned["level"]
	_awakening = int(owned["stars"])
	for i in PlayerState.STARS_MAX:
		var icon := "star_off"
		if i < _awakening:
			icon = "star_awakened" if _awakening == PlayerState.STARS_MAX else "currency_awakening_shards"
		(_stars.get_child(i) as TextureRect).texture = UiIcons.texture(icon, 24)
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

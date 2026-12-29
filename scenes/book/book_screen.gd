class_name BookScreen
extends ColorRect
## The Storyteller's Book (E10-9), over any screen: the list of chapters, then one idea per page,
## turned with the arrows or a swipe. Display only: pages and locks come from `StorytellerBook`.

## The player wants to see a tutorial again.
signal replay_requested(tutorial_id: String)
## "Comment y arriver" of a page locked by the Storyteller Rank (#937).
signal rank_requested(rank: int)
## The player wants to see the intro video again.
signal prologue_requested
## The player wants to read a story scene again: its lines, for the `DialoguePanel`.
signal story_requested(lines: Array)
## "Ce que je sais" (#880) was opened: its news are read.
signal notebook_opened

const BANNER := "res://assets/sprites/ambiance/desk.png"
## The list starts under the desk; a page leaves the shelves only.
const DESK_HEIGHT := 136.0
const PAGE_BANNER_HEIGHT := 140.0
## Tall enough for a name on two lines under its icon.
const TILE_SIZE := Vector2(0, 104)
const GROUP_SIZE := 22
const TILE_ICON := 48
const CARD_HEIGHT := 60.0
const PARCHMENT := Color("f0dfb6")
const PARCHMENT_EDGE := Color("c9a35b")
const PAGE_TITLE := Color("7a2f1c")
const PAGE_NUMBER := "9c3a22"
const PAGE_NOTE := Color("6b4a2c")
const PAGE_TEXT_SIZE := 18
const HEADING_SIZE := 26
const TURN_SIZE := Vector2(64, 48)
## The chapters in four groups, three tiles a row.
const GROUPS := {
	"start": ["goal", "fight", "placement"],
	"monsters": ["elements", "roles", "lineages", "skills", "progression", "captures"],
	"modes": ["campaign", "well", "echo", "titan", "events", "expeditions"],
	"economy": ["quests", "currencies", "market"],
}
## The picture of each chapter: [ambiance art, monsters standing on it]. Only the first region's
## art, the later ones are kept secret (#808); a chapter without one keeps its own drawing.
const PICTURES := {
	"goal": ["gate", ["ember_fox", "reef_hippocamp"]],
	"fight": ["ground_dunes", ["ember_fox", "moss_toad"]],
	"placement": ["ground_dunes", ["ember_fox", "granite_ram", "tupilaq"]],
	"skills": ["camp", ["moss_toad"]],
	"progression": ["camp", ["granite_ram"]],
	"captures": ["map_dunes", ["tupilaq"]],
	"campaign": ["map_dunes", []],
	"well": ["gate", []],
	"echo": ["war", []],
	"titan": ["war", []],
	"events": ["gate", []],
	"expeditions": ["camp", []],
	"quests": ["board", []],
	"market": ["market", []],
}
const SWIPE_DISTANCE := 48.0
const BUTTON_SIZE := Vector2(48, 48)
const ICON_SIDE := 48
## The UiIcons of each chapter; a glossary page of an element, role or currency shows its own.
const CHAPTER_ICONS := {
	"goal": "nav_adventure", "fight": "stat_atk", "skills": "skill_ultimate", "placement": "role_guardian",
	"elements": "stat_spd", "roles": "role_blade", "lineages": "nav_team",
	"progression": "currency_awakening_shards", "campaign": "mode_campaign",
	"well": "mode_well", "echo": "mode_echo", "titan": "mode_titan", "events": "nav_events",
	"market": "nav_shop",
	"expeditions": "mode_expeditions", "quests": "mode_quests", "currencies": "currency_gold",
	"captures": "nav_grimoire",
}

var _book: StorytellerBook
var _state: PlayerState
var _chapters_done := 0
var _chapter := ""
var _pages: Array[Dictionary] = []
var _index := 0
## Opened straight on a chapter: back closes the book instead of showing the list.
var _direct := false
var _drag_from := NAN
var _banner := ScreenBanner.new(BANNER)
var _heading := Label.new()
var _desk := Control.new()
var _catalog: MonsterCatalog
var _list := ScrollContainer.new()
var _prologue := Button.new()
var _chapter_buttons := {}  # chapter -> Button
var _chapters := VBoxContainer.new()
## Opens the list of tutorials to see again, hidden without any.
var _replays_button := Button.new()
var _replays := VBoxContainer.new()
var _replay_buttons := {}  # tutorial id -> Button
## Opens the list of story scenes read (E12-9), hidden before the first one.
var _story_button := Button.new()
var _stories := VBoxContainer.new()
var _page := PanelContainer.new()
## "Ce que je sais", hidden before the end of chapter 1.
var _know_button := Button.new()
var _know_badge: Badge
var _notebook := NotebookView.new()
var _picture := BookPicture.new()
var _scroll := ScrollContainer.new()
var _dots := PageDots.new()
## The text of the page without its colours.
var _plain := ""
var _element := ElementBadge.new()
var _skill := SkillCard.new()
var _chart := ElementChart.new()
var _icon := TextureRect.new()
var _title := Label.new()
var _text := RichTextLabel.new()
var _how := Button.new()
var _how_rank := 0
var _turn := HBoxContainer.new()
var _previous := Button.new()
var _next := Button.new()
var _indicator := Label.new()
var _back := Button.new()


func _ready() -> void:
	color = ScreenBanner.BACKGROUND
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_banner)
	var layout := VBoxContainer.new()
	add_child(layout)
	_heading.theme_type_variation = &"TitleLabel"
	# "Livre du Conteur" holds on one line between the two sides of the header.
	_heading.add_theme_font_size_override("font_size", HEADING_SIZE)
	ScreenTemplate.apply(layout, _heading, _back)
	_back.pressed.connect(go_back)
	_desk.custom_minimum_size.y = DESK_HEIGHT
	_desk.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(_desk)
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	ScrollFade.attach(_list)
	layout.add_child(_list)
	var entries := VBoxContainer.new()
	entries.size_flags_horizontal = SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation", 8)
	_list.add_child(entries)
	for box: VBoxContainer in [_chapters, _replays, _stories]:
		box.add_theme_constant_override("separation", 8)
		entries.add_child(box)
	_build_list()
	_build_page(layout)
	layout.add_child(_notebook)
	_notebook.hide()
	_notebook.reread_requested.connect(_show_scenes_to_read)


func _build_list() -> void:
	var cards := HBoxContainer.new()
	cards.add_theme_constant_override("separation", 8)
	_chapters.add_child(cards)
	_dress_card(_prologue, "result_replay")
	_prologue.text = "%s\n%s" % [tr("ui.book.prologue"), tr("ui.book.prologue_hint")]
	_prologue.pressed.connect(prologue_requested.emit)
	cards.add_child(_prologue)
	_dress_card(_story_button, "menu_letter")
	_story_button.pressed.connect(show_stories)
	_story_button.hide()
	cards.add_child(_story_button)
	_dress_card(_know_button, "nav_grimoire")
	_know_button.text = "%s\n%s" % [tr("ui.book.know"), tr("ui.book.know_hint")]
	_know_button.pressed.connect(show_notebook)
	_know_button.hide()
	_chapters.add_child(_know_button)
	_know_badge = Badge.attach_alert(_know_button)
	for group: String in GROUPS:
		var header := Label.new()
		header.theme_type_variation = &"TitleLabel"
		header.add_theme_font_size_override("font_size", GROUP_SIZE)
		header.text = tr("ui.book.group_%s" % group)
		_chapters.add_child(header)
		var grid := GridContainer.new()
		grid.columns = 3
		for side: String in ["h_separation", "v_separation"]:
			grid.add_theme_constant_override(side, 8)
		_chapters.add_child(grid)
		for chapter: String in GROUPS[group]:
			var tile := Button.new()
			tile.custom_minimum_size = TILE_SIZE
			tile.size_flags_horizontal = SIZE_EXPAND_FILL
			tile.theme_type_variation = &"CardButton"
			tile.mouse_filter = MOUSE_FILTER_PASS
			tile.text = tr("book.%s.title" % chapter)
			tile.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
			tile.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
			tile.expand_icon = true
			tile.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			tile.add_theme_constant_override("icon_max_width", TILE_ICON)
			tile.add_theme_font_size_override("font_size", 13)
			tile.pressed.connect(_show_chapter.bind(chapter))
			grid.add_child(tile)
			_chapter_buttons[chapter] = tile
	_replays_button.text = tr("ui.tutorial.replays")
	_replays_button.custom_minimum_size = BUTTON_SIZE
	_replays_button.theme_type_variation = &"CardButton"
	_replays_button.mouse_filter = MOUSE_FILTER_PASS
	_replays_button.pressed.connect(show_replays)
	_replays_button.hide()
	_chapters.add_child(_replays_button)


## One of the two wide cards: an icon, a name and a line under it.
func _dress_card(card: Button, icon: String) -> void:
	card.custom_minimum_size.y = CARD_HEIGHT
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.theme_type_variation = &"CardButton"
	card.mouse_filter = MOUSE_FILTER_PASS
	card.icon = UiIcons.texture(icon, 24)
	card.alignment = HORIZONTAL_ALIGNMENT_LEFT
	card.add_theme_font_size_override("font_size", 14)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_book = StorytellerBook.load_from(loader)
	_chart.setup(loader)
	_catalog = MonsterCatalog.load_from(loader)


## The tutorials the list offers to see again. Call once, in the tree.
func set_tutorials(ids: PackedStringArray) -> void:
	for id in ids:
		var button := Button.new()
		button.text = tr("ui.tutorial.name.%s" % id)
		button.custom_minimum_size = BUTTON_SIZE
		button.theme_type_variation = &"CardButton"
		button.mouse_filter = MOUSE_FILTER_PASS
		button.pressed.connect(func() -> void: replay_requested.emit(id))
		_replays.add_child(button)
		_replay_buttons[id] = button
	_replays_button.visible = not ids.is_empty()


## The story scenes read, from `Dialogues.read_scenes`; call before `open`.
func set_stories(scenes: Array[Dictionary]) -> void:
	for child in _stories.get_children():
		child.queue_free()
	var chapter := 0
	for scene: Dictionary in scenes:
		if scene["chapter"] != chapter:
			chapter = scene["chapter"]
			var header := SectionHeader.new()
			header.set_title(tr("ui.book.story_chapter") % [chapter,
					tr(Campaign.region_key(scene["region"], true))])
			_stories.add_child(header)
		var button := Button.new()
		button.text = story_title(scene)
		button.custom_minimum_size = BUTTON_SIZE
		button.theme_type_variation = &"CardButton"
		button.mouse_filter = MOUSE_FILTER_PASS
		var lines: Array = scene["lines"]
		button.pressed.connect(func() -> void: story_requested.emit(lines))
		_stories.add_child(button)
	_story_button.text = "%s\n%s" % [tr("ui.book.story"),
			tr("ui.book.story_read" if scenes.size() == 1 else "ui.book.story_read_many")
			% scenes.size()]
	_story_button.visible = not scenes.is_empty()


## A scene named by its first moment: a chapter or Titan moment by its kind, a level scene by its
## own title.
func story_title(scene: Dictionary) -> String:
	var moment: String = scene["moment"]
	if moment in ["before", "after"]:
		return tr("dialogue.%s_%s.title" % [scene["level_id"], moment])
	return tr("ui.book.story_%s" % moment)


## The list of story scenes read, one tap to read one again.
func show_stories() -> void:
	_heading.text = tr("ui.book.story")
	_chapters.hide()
	_stories.show()
	_list.scroll_vertical = 0


func get_story_button() -> Button:
	return _story_button


## The buttons of the scenes read, in order.
func get_story_entries() -> Array[Node]:
	return _stories.get_children().filter(func(child: Node) -> bool:
			return child is Button and not child.is_queued_for_deletion())


## The chapter headers of the list, in order.
func get_story_headers() -> Array[Node]:
	return _stories.get_children().filter(func(child: Node) -> bool:
			return child is SectionHeader and not child.is_queued_for_deletion())


## What "Ce que je sais" holds: {open, news, questions, lines}; call before `open`.
func set_notebook(content: Dictionary) -> void:
	_know_button.visible = content["open"]
	_know_badge.visible = content["news"]
	_notebook.show_contents(content["questions"], content["lines"],
			not get_story_entries().is_empty())


func show_notebook() -> void:
	_heading.text = tr("ui.book.know")
	_banner.crop(PAGE_BANNER_HEIGHT, 0.0)
	_desk.hide()
	_list.hide()
	_notebook.show()
	_know_badge.hide()
	notebook_opened.emit()


func is_showing_notebook() -> bool:
	return _notebook.visible


func get_notebook() -> NotebookView:
	return _notebook


func get_notebook_button() -> Button:
	return _know_button


func get_notebook_badge() -> Badge:
	return _know_badge


func _show_scenes_to_read() -> void:
	_show_list()
	show_stories()


## The list of tutorials, one tap to see one again.
func show_replays() -> void:
	_heading.text = tr("ui.tutorial.replays")
	_chapters.hide()
	_replays.show()
	_list.scroll_vertical = 0


## True on the list of tutorials.
func is_showing_replays() -> bool:
	return _list.visible and _replays.visible


func is_showing_stories() -> bool:
	return _list.visible and _stories.visible


func get_replays_button() -> Button:
	return _replays_button


func get_replay_button(tutorial_id: String) -> Button:
	return _replay_buttons.get(tutorial_id)


## Opens the list of chapters, or `chapter` straight away.
func open(state: PlayerState, chapters_done: int, chapter := "") -> void:
	_state = state
	_chapters_done = chapters_done
	_direct = chapter != ""
	if _direct:
		_show_chapter(chapter)
	else:
		_show_list()
	show()
	move_to_front()


## From a chapter or the tutorials to the list; otherwise closes the book.
func go_back() -> void:
	if is_showing_replays() or is_showing_stories() or is_showing_notebook() or (_chapter != "" and not _direct):
		_show_list()
	else:
		hide()


## Turns `step` pages; stops at both ends.
func turn(step: int) -> void:
	if _chapter == "":
		return
	_index = clampi(_index + step, 0, _pages.size() - 1)
	_show_page()


## The chapter shown, "" on the list.
func get_chapter() -> String:
	return _chapter


func get_title_text() -> String:
	return _title.text


func get_page_text() -> String:
	return _plain


func get_indicator_text() -> String:
	return _indicator.text


func get_prologue_button() -> Button:
	return _prologue


func get_chapter_button(chapter: String) -> Button:
	return _chapter_buttons.get(chapter)


## The two triangles shown with the first page of the elements chapter.
func get_chart() -> ElementChart:
	return _chart


func get_skill_card() -> SkillCard:
	return _skill


func get_picture() -> BookPicture:
	return _picture

func get_previous_button() -> Button:
	return _previous


func get_next_button() -> Button:
	return _next


func get_back_button() -> Button:
	return _back


func get_page_area() -> Control:
	return _page


func _build_page(layout: VBoxContainer) -> void:
	_page.size_flags_vertical = SIZE_EXPAND_FILL
	_page.mouse_filter = MOUSE_FILTER_STOP
	_page.gui_input.connect(_on_page_input)
	_page.theme_type_variation = &"Parchment"
	layout.add_child(_page)
	var sheet := VBoxContainer.new()
	sheet.add_theme_constant_override("separation", 8)
	sheet.mouse_filter = MOUSE_FILTER_IGNORE
	_page.add_child(sheet)

	var frame := PanelContainer.new()
	frame.mouse_filter = MOUSE_FILTER_IGNORE
	frame.theme_type_variation = &"Plate"
	sheet.add_child(frame)
	frame.add_child(_picture)
	for drawing: Control in [_element, _icon]:
		drawing.custom_minimum_size = Vector2.ONE * ICON_SIDE * 2
		drawing.size_flags_horizontal = SIZE_SHRINK_CENTER
		drawing.size_flags_vertical = SIZE_SHRINK_CENTER
		drawing.mouse_filter = MOUSE_FILTER_IGNORE
		frame.add_child(drawing)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_chart.mouse_filter = MOUSE_FILTER_IGNORE
	frame.add_child(_chart)

	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override("font_size", HEADING_SIZE)
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.mouse_filter = MOUSE_FILTER_IGNORE
	_title.add_theme_color_override("font_color", PAGE_TITLE)
	_title.add_theme_constant_override("outline_size", 0)
	_title.add_theme_constant_override("shadow_offset_x", 0)
	_title.add_theme_constant_override("shadow_offset_y", 0)
	sheet.add_child(_title)

	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.mouse_filter = MOUSE_FILTER_PASS
	ScrollFade.attach(_scroll)
	sheet.add_child(_scroll)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.mouse_filter = MOUSE_FILTER_PASS
	_scroll.add_child(words)
	_text.bbcode_enabled = true
	_text.fit_content = true
	_text.scroll_active = false
	_text.mouse_filter = MOUSE_FILTER_PASS
	_text.add_theme_color_override("default_color", UiPalette.PRIMARY_TEXT)
	_text.add_theme_font_size_override("normal_font_size", PAGE_TEXT_SIZE)
	_text.add_theme_constant_override("outline_size", 0)
	words.add_child(_text)
	_how.text = tr("ui.rank.how")
	_how.custom_minimum_size = Vector2(0, 48)
	_how.pressed.connect(func() -> void: rank_requested.emit(_how_rank))
	_how.hide()
	words.add_child(_how)
	words.add_child(_skill)

	_indicator.theme_type_variation = &"SmallLabel"
	_indicator.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_indicator.add_theme_color_override("font_color", PAGE_NOTE)
	_indicator.add_theme_constant_override("outline_size", 0)
	sheet.add_child(_indicator)

	_turn.add_theme_constant_override("separation", 8)
	layout.add_child(_turn)
	for entry: Array in [[_previous, "‹", -1], [_next, "›", 1]]:
		var button: Button = entry[0]
		button.text = entry[1]
		button.custom_minimum_size = TURN_SIZE
		button.add_theme_font_size_override("font_size", ScreenTemplate.BACK_FONT_SIZE)
		button.pressed.connect(turn.bind(entry[2]))
	_next.theme_type_variation = &"PrimaryButton"
	_turn.add_child(_previous)
	_turn.add_child(_dots)
	_turn.add_child(_next)


func _show_list() -> void:
	_chapter = ""
	_heading.text = tr("ui.book.title")
	_banner.crop(ScreenBanner.SIZE.y, 0.0)
	_desk.show()
	_chapters.show()
	_replays.hide()
	_stories.hide()
	_list.show()
	_notebook.hide()
	_page.hide()
	_turn.hide()
	for chapter: String in _chapter_buttons:
		var button: Button = _chapter_buttons[chapter]
		var locked := _book.is_locked(chapter, _state)
		button.icon = UiIcons.texture("lock" if locked else CHAPTER_ICONS[chapter], 24)
		for ink: StringName in [&"font_color", &"font_hover_color"]:
			if locked:
				button.add_theme_color_override(ink, UiPalette.TEXT_DIM)
			else:
				button.remove_theme_color_override(ink)


func _show_chapter(chapter: String) -> void:
	_chapter = chapter
	_pages = _book.pages(chapter, _state)
	_index = 0
	_heading.text = tr("book.%s.title" % chapter)
	_banner.crop(PAGE_BANNER_HEIGHT, 0.0)
	_desk.hide()
	_list.hide()
	_replays.hide()
	_stories.hide()
	_notebook.hide()
	_page.show()
	_turn.show()
	_show_page()


func _show_page() -> void:
	var page := _pages[_index]
	var icon: String = CHAPTER_ICONS[_chapter]
	var element := ""
	var title := ""
	var text := ""
	if page.has("term"):
		var term: String = page["term"]
		title = tr(Glossary.title_key(term))
		text = tr(Glossary.text_key(term))
		if term in StorytellerBook.ELEMENT_TERMS:
			element = term
		for prefix: String in ["role_", "currency_"]:
			if prefix + term in UiIcons.IDS:
				icon = prefix + term
	elif page.has("link"):
		title = tr("link.%s.name" % page["link"])
		text = tr("link.%s.lore" % page["link"])
	elif page.has("skill"):
		pass  # The card says it all.
	elif page.has("locked_mode"):
		icon = "lock"
		title = tr("ui.book.locked")
		text = HomeScreen.lock_text(_book.unlock_rules(), page["locked_mode"],
				_state.get_storyteller_rank(), _chapters_done)
	else:
		title = tr(title_key(page["key"]))
		text = tr(page["key"])
		if not page["args"].is_empty():
			text = text % page["args"]
	var rules := _book.unlock_rules()
	_how_rank = rules.required_rank(page["locked_mode"]) \
			if page.has("locked_mode") and rules.required_chapter(page["locked_mode"]) <= 0 else 0
	_how.visible = _how_rank > _state.get_storyteller_rank()
	_skill.visible = page.has("skill")
	if _skill.visible:
		_skill.show_kind(page["skill"])
	_element.element_id = element
	_element.visible = element != ""
	_chart.visible = page.get("key", "") == "book.elements.intro"
	var picture: Array = PICTURES.get(_chapter, ["", []])
	var locked: bool = page.has("locked_mode")
	var monsters: Array = [] if locked or page.has("term") else picture[1].map(
			func(id: String) -> MonsterDef: return _catalog.get_def(id))
	_picture.show_picture("" if locked or page.has("term") else picture[0], monsters)
	_picture.visible = not _chart.visible
	# The chapter's drawing, unless monsters already fill the picture.
	_icon.visible = element == "" and not _chart.visible and monsters.is_empty()
	_text.visible = not _skill.visible
	_icon.texture = UiIcons.texture(icon, 24)
	_title.text = title
	_title.visible = title != ""
	_plain = text
	_text.text = _colour_numbers(text)
	_scroll.scroll_vertical = 0
	_indicator.text = tr("ui.book.page") % [_index + 1, _pages.size()]
	_dots.show_page(_index, _pages.size())
	_previous.disabled = _index == 0
	_next.disabled = _index == _pages.size() - 1


## The key of the title of a page of text.
static func title_key(page_key: String) -> String:
	return "%s_title" % page_key


static func _colour_numbers(text: String) -> String:
	var numbers := RegEx.create_from_string("\\d+(?:\u00a0%)?")
	# A percentage never breaks before its sign.
	return numbers.sub(text.replace(" %", "\u00a0%"),
			"[b][color=#%s]$0[/color][/b]" % PAGE_NUMBER, true)


## A swipe to the left turns to the next page, to the right to the one before.
func _on_page_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_drag_from = button.position.x
	elif not is_nan(_drag_from):
		var moved := button.position.x - _drag_from
		_drag_from = NAN
		if absf(moved) >= SWIPE_DISTANCE:
			turn(1 if moved < 0.0 else -1)

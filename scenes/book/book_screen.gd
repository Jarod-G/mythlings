class_name BookScreen
extends ColorRect
## The Storyteller's Book (E10-9), over any screen: the list of chapters, then one idea per page,
## turned with the arrows or a swipe. Display only: pages and locks come from `StorytellerBook`.

## The player wants to see a tutorial again.
signal replay_requested(tutorial_id: String)
## The player wants to see the intro video again.
signal prologue_requested
## The player wants to read a story scene again: its lines, for the `DialoguePanel`.
signal story_requested(lines: Array)

const DIM := Color(0, 0, 0, 0.7)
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
var _banner := HeaderBanner.new()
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
var _page := VBoxContainer.new()
var _element := ElementBadge.new()
var _skill := SkillCard.new()
var _chart := ElementChart.new()
var _icon := TextureRect.new()
var _title := Label.new()
var _text := Label.new()
var _turn := HBoxContainer.new()
var _previous := Button.new()
var _next := Button.new()
var _indicator := Label.new()
var _back := Button.new()


func _ready() -> void:
	color = DIM
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE,
			int(ScreenTemplate.MARGIN))
	add_child(panel)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	panel.add_child(layout)
	layout.add_child(_banner)
	_list.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_list.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(_list)
	var entries := VBoxContainer.new()
	entries.size_flags_horizontal = SIZE_EXPAND_FILL
	entries.add_theme_constant_override("separation", 8)
	_list.add_child(entries)
	for box: VBoxContainer in [_chapters, _replays, _stories]:
		box.add_theme_constant_override("separation", 8)
		entries.add_child(box)
	_prologue.text = tr("ui.book.prologue")
	_prologue.custom_minimum_size = BUTTON_SIZE
	_prologue.theme_type_variation = &"CardButton"
	_prologue.mouse_filter = MOUSE_FILTER_PASS
	_prologue.pressed.connect(prologue_requested.emit)
	_chapters.add_child(_prologue)
	_story_button.text = tr("ui.book.story")
	_story_button.icon = UiIcons.texture("mode_campaign", 24)
	_story_button.custom_minimum_size = BUTTON_SIZE
	_story_button.theme_type_variation = &"CardButton"
	_story_button.mouse_filter = MOUSE_FILTER_PASS
	_story_button.pressed.connect(show_stories)
	_story_button.hide()
	_chapters.add_child(_story_button)
	for chapter in StorytellerBook.CHAPTERS:
		var button := Button.new()
		button.custom_minimum_size = BUTTON_SIZE
		button.theme_type_variation = &"CardButton"
		button.mouse_filter = MOUSE_FILTER_PASS
		button.text = tr("book.%s.title" % chapter)
		button.pressed.connect(_show_chapter.bind(chapter))
		_chapters.add_child(button)
		_chapter_buttons[chapter] = button
	_replays_button.text = tr("ui.tutorial.replays")
	_replays_button.custom_minimum_size = BUTTON_SIZE
	_replays_button.theme_type_variation = &"CardButton"
	_replays_button.mouse_filter = MOUSE_FILTER_PASS
	_replays_button.pressed.connect(show_replays)
	_replays_button.hide()
	_chapters.add_child(_replays_button)
	_build_page(layout)
	_back.pressed.connect(go_back)
	ScreenTemplate.add_header(layout, _banner, _back)


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_book = StorytellerBook.load_from(loader)
	_chart.setup(loader)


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
	_banner.set_title(tr("ui.book.story"))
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


## The list of tutorials, one tap to see one again.
func show_replays() -> void:
	_banner.set_title(tr("ui.tutorial.replays"))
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
	if is_showing_replays() or is_showing_stories() or (_chapter != "" and not _direct):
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
	return _text.text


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
	_page.alignment = BoxContainer.ALIGNMENT_CENTER
	_page.add_theme_constant_override("separation", 16)
	_page.mouse_filter = MOUSE_FILTER_STOP
	_page.gui_input.connect(_on_page_input)
	layout.add_child(_page)
	_element.custom_minimum_size = Vector2.ONE * ICON_SIDE
	_element.size_flags_horizontal = SIZE_SHRINK_CENTER
	_icon.custom_minimum_size = Vector2.ONE * ICON_SIDE
	_icon.size_flags_horizontal = SIZE_SHRINK_CENTER
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_title.theme_type_variation = &"SectionLabel"
	for label: Label in [_title, _text]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	for child: Control in [_element, _icon, _title, _text]:
		child.mouse_filter = MOUSE_FILTER_IGNORE
		_page.add_child(child)
	_page.add_child(_skill)
	_page.add_child(_chart)
	_turn.alignment = BoxContainer.ALIGNMENT_CENTER
	_turn.add_theme_constant_override("separation", 24)
	layout.add_child(_turn)
	for entry: Array in [[_previous, "<", -1], [_next, ">", 1]]:
		var button: Button = entry[0]
		button.text = entry[1]
		button.custom_minimum_size = BUTTON_SIZE
		button.pressed.connect(turn.bind(entry[2]))
	_turn.add_child(_previous)
	_turn.add_child(_indicator)
	_turn.add_child(_next)


func _show_list() -> void:
	_chapter = ""
	_banner.set_title(tr("ui.book.title"))
	_chapters.show()
	_replays.hide()
	_stories.hide()
	_list.show()
	_page.hide()
	_turn.hide()
	for chapter: String in _chapter_buttons:
		var button: Button = _chapter_buttons[chapter]
		button.icon = UiIcons.texture(
				"lock" if _book.is_locked(chapter, _state) else CHAPTER_ICONS[chapter], 24)


func _show_chapter(chapter: String) -> void:
	_chapter = chapter
	_pages = _book.pages(chapter, _state)
	_index = 0
	_banner.set_title(tr("book.%s.title" % chapter))
	_list.hide()
	_replays.hide()
	_stories.hide()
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
		text = HomeScreen.lock_text(_book.unlock_rules(), page["locked_mode"],
				_state.get_storyteller_rank(), _chapters_done)
	else:
		text = tr(page["key"])
		if not page["args"].is_empty():
			text = text % page["args"]
	_skill.visible = page.has("skill")
	if _skill.visible:
		_skill.show_kind(page["skill"])
	_element.element_id = element
	_element.visible = element != ""
	_chart.visible = page.get("key", "") == "book.elements.intro"
	_icon.visible = element == "" and not _skill.visible and not _chart.visible
	_text.visible = not _skill.visible
	_icon.texture = UiIcons.texture(icon, 24)
	_title.text = title
	_title.visible = title != ""
	_text.text = text
	_indicator.text = "%d / %d" % [_index + 1, _pages.size()]
	_previous.disabled = _index == 0
	_next.disabled = _index == _pages.size() - 1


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

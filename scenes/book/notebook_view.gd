class_name NotebookView
extends PanelContainer
## "Ce que je sais" (#880) on parchment: the open questions, the answered ones, then "La page 1".
## Display only, the content comes from `Notebook`.

## The player wants to read the scenes again.
signal reread_requested

const TITLE_SIZE := 20
const TEXT_SIZE := 17
const NOTE_SIZE := 14

var _scroll := ScrollContainer.new()
var _words := VBoxContainer.new()
var _reread := Button.new()


func _init() -> void:
	size_flags_vertical = SIZE_EXPAND_FILL
	theme_type_variation = &"Parchment"


func _ready() -> void:
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	ScrollFade.attach(_scroll)
	add_child(_scroll)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	_scroll.add_child(column)
	_words.add_theme_constant_override("separation", 6)
	column.add_child(_words)
	_reread.text = tr("ui.book.know_reread")
	_reread.custom_minimum_size.y = 48.0
	_reread.mouse_filter = MOUSE_FILTER_PASS
	_reread.pressed.connect(reread_requested.emit)
	column.add_child(_reread)


## `known` is `Notebook.questions`, `lines` is `Notebook.page_lines`; `can_reread` once a scene was
## read. A season has its own questions and page, named only when there are two.
func show_contents(known: Array, lines: Array, can_reread: bool) -> void:
	for child in _words.get_children():
		_words.remove_child(child)
		child.queue_free()
	var seasons: Array = []
	for entry: Dictionary in lines + known:
		if not entry["season"] in seasons:
			seasons.append(entry["season"])
	seasons.sort()
	for season: int in seasons:
		if seasons.size() > 1:
			_add(tr("ui.book.know_season") % season, TITLE_SIZE, BookScreen.PAGE_TITLE)
		var of_season := func(entry: Dictionary) -> bool: return entry["season"] == season
		_show_questions(known.filter(of_season))
		_show_page_one(lines.filter(of_season))
	_reread.visible = can_reread
	_scroll.scroll_vertical = 0


## Every text shown, top to bottom.
func get_texts() -> PackedStringArray:
	return PackedStringArray(_words.get_children().filter(func(child: Node) -> bool:
			return child is Label).map(func(label: Label) -> String: return label.text))


func get_blurred_lines() -> Array[Node]:
	return _words.get_children().filter(func(child: Node) -> bool: return child is BlurredLine)


func get_reread_button() -> Button:
	return _reread


func _show_questions(known: Array) -> void:
	for answered: bool in [false, true]:
		var part := known.filter(func(question: Dictionary) -> bool:
				return question["answered"] == answered)
		if part.is_empty():
			continue
		_add(tr("ui.book.know_answered" if answered else "ui.book.know_open"), TITLE_SIZE,
				BookScreen.PAGE_TITLE)
		for question: Dictionary in part:
			_add(tr("question.%s.text" % question["id"]), TEXT_SIZE, UiPalette.PRIMARY_TEXT)
			# A question may have no clue: the key then has no text.
			var key := "question.%s.%s" % [question["id"], "answer" if answered else "clue"]
			if tr(key) != key:
				_add(tr(key), NOTE_SIZE, BookScreen.PAGE_NOTE)


func _show_page_one(lines: Array) -> void:
	_add(tr("ui.book.know_page"), TITLE_SIZE, BookScreen.PAGE_TITLE)
	for line: Dictionary in lines:
		if not line["owned"]:
			# A blank line, without a name.
			var rule := ColorRect.new()
			rule.color = BookScreen.PARCHMENT_EDGE
			rule.custom_minimum_size.y = 2.0
			var room := MarginContainer.new()
			room.mouse_filter = MOUSE_FILTER_IGNORE
			room.add_theme_constant_override("margin_top", 26)
			room.add_theme_constant_override("margin_bottom", 6)
			room.add_child(rule)
			_words.add_child(room)
			continue
		var id: String = line["monster_id"]
		_add(tr("monster.%s.name" % id), NOTE_SIZE, BookScreen.PAGE_NOTE)
		var key := "page1.%s.text" % id
		var written := tr(key) != key
		if line["readable"] and written:
			_add(tr(key), TEXT_SIZE, UiPalette.PRIMARY_TEXT)
		else:
			_words.add_child(BlurredLine.new(tr(key) if written else tr("page1.unwritten")))


func _add(text: String, font_size: int, ink: Color) -> void:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", ink)
	label.add_theme_constant_override("outline_size", 0)
	label.add_theme_constant_override("shadow_offset_x", 0)
	label.add_theme_constant_override("shadow_offset_y", 0)
	_words.add_child(label)

class_name LetterPopup
extends ColorRect
## "Nouveautés" (E10-43, E10-66): a mailbox on a letter with a wax seal. It opens on one row per update,
## newest first ("Nouveautés du 3 décembre", the number of changes, a dot while unread); a tap opens
## that update's devlog (new, improved, fixed, with icons) and reads it; "Retour" goes back to the list.
## Display only: the notes come from `PatchNotes`, the read state from `PatchNotesRead`.

signal closed
## A message was opened: its date. The owner marks it read.
signal message_opened(date: String)

const DIM := Color(0, 0, 0, 0.7)
const PAPER := UiPalette.PARCHMENT
const INK := UiPalette.EDGE
const SEAL := UiPalette.DANGER
const SEAL_SIDE := 40.0
const KIND_ICONS := {"new": "note_new", "improved": "note_improved", "fixed": "note_fixed"}

var _body := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _close_button := Button.new()
var _title := Label.new()
var _headings: Array[Label] = []
var _lines: Array[Label] = []
var _messages: Array[Dictionary] = []
var _unread: Array[String] = []
var _open_date := ""
var _rows := {}  # date -> Button


func _ready() -> void:
	color = DIM
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var sheet := PanelContainer.new()
	sheet.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 16)
	var paper := StyleBoxFlat.new()
	paper.bg_color = PAPER
	paper.border_color = UiPalette.FRAME
	paper.set_border_width_all(4)
	paper.set_corner_radius_all(6)
	paper.set_content_margin_all(16)
	sheet.add_theme_stylebox_override(&"panel", paper)
	add_child(sheet)
	var layout := VBoxContainer.new()
	layout.add_theme_constant_override("separation", 8)
	sheet.add_child(layout)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	head.add_theme_constant_override("separation", 12)
	layout.add_child(head)
	_title.text = tr("ui.letter.title")
	_title.theme_type_variation = &"TitleLabel"
	# A long date wraps instead of widening the whole letter.
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ink(_title)
	head.add_child(_title)
	head.add_child(_seal())
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	layout.add_child(_scroll)
	_body.size_flags_horizontal = SIZE_EXPAND_FILL
	_body.add_theme_constant_override("separation", 6)
	_scroll.add_child(_body)
	_close_button.text = tr("ui.letter.close")
	_close_button.theme_type_variation = &"PrimaryButton"
	_close_button.custom_minimum_size = Vector2(0, 56)
	_close_button.pressed.connect(go_back)
	layout.add_child(_close_button)
	hide()


## Shows the list of `messages` (`PatchNotes.messages`), the dates in `unread` with a dot.
func show_messages(messages: Array[Dictionary], unread: Array[String]) -> void:
	_messages = messages
	_unread = unread
	_open_date = ""
	_show_list()
	show()
	move_to_front()


func _show_list() -> void:
	_clear()
	_open_date = ""
	_title.text = tr("ui.letter.title")
	_close_button.text = tr("ui.letter.close")
	for message in _messages:
		var date: String = message["date"]
		var row := Button.new()
		row.custom_minimum_size = Vector2(0, 56)
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.text = "%s
%s" % [tr("ui.letter.message") % long_date(date), _count_text(message["count"])]
		row.pressed.connect(open_message.bind(date))
		_body.add_child(row)
		_rows[date] = row
		var dot := _unread_dot(row)
		dot.visible = date in _unread
		row.set_meta(&"dot", dot)
	_scroll.scroll_vertical = 0


## The devlog of the update `date`; reading it clears its dot.
func open_message(date: String) -> void:
	var found := _messages.filter(func(m: Dictionary) -> bool: return m["date"] == date)
	if found.is_empty():
		return
	_unread.erase(date)
	_open_date = date
	_clear()
	_title.text = tr("ui.letter.message") % long_date(date)
	_close_button.text = tr("ui.letter.back")
	for kind: String in PatchNotes.KINDS:
		var notes: Array = found[0]["notes"].filter(
				func(note: Dictionary) -> bool: return note["kind"] == kind)
		if notes.is_empty():
			continue
		_add_heading(kind)
		for note: Dictionary in notes:
			var line := Label.new()
			line.text = tr(note["text_key"])
			line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			line.size_flags_horizontal = SIZE_EXPAND_FILL
			_ink(line)
			_body.add_child(line)
			_lines.append(line)
	_scroll.scroll_vertical = 0
	message_opened.emit(date)


## The red "!" in the top-right corner of a row, like the other alert badges.
func _unread_dot(row: Control) -> Badge:
	var badge := Badge.new()
	badge.show_alert()
	badge.hide()
	badge.set_anchors_preset(PRESET_TOP_RIGHT)
	badge.offset_left = -28.0
	badge.offset_right = -4.0
	badge.offset_top = 4.0
	row.add_child(badge)
	return badge


func _clear() -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_headings.clear()
	_lines.clear()
	_rows.clear()


## Back from a devlog to the list, else closes the letter.
func go_back() -> void:
	if _open_date != "":
		_show_list()
	else:
		close()


## True while a devlog is shown rather than the list.
func is_reading() -> bool:
	return _open_date != ""


func close() -> void:
	if visible:
		hide()
		closed.emit()


## "2026-12-02" as the French "02/12/2026".
static func format_date(date: String) -> String:
	var parts := date.split("-")
	return "%s/%s/%s" % [parts[2], parts[1], parts[0]] if parts.size() == 3 else date


## "2026-12-03" as "3 décembre", the month from `strings.csv` (never the OS locale).
func long_date(date: String) -> String:
	var parts := date.split("-")
	if parts.size() != 3 or not parts[1].is_valid_int() or not int(parts[1]) in range(1, 13):
		return date
	return "%d %s" % [int(parts[2]), tr("ui.letter.month.%d" % int(parts[1]))]


func _count_text(count: int) -> String:
	return tr("ui.letter.count_one") if count == 1 else tr("ui.letter.count") % count


## The titles of the messages listed, newest first.
func get_message_titles() -> Array[String]:
	var titles: Array[String] = []
	for message in _messages:
		titles.append(tr("ui.letter.message") % long_date(message["date"]))
	return titles


func get_row(date: String) -> Button:
	return _rows[date]


## True when the row of `date` shows its unread dot.
func has_dot(date: String) -> bool:
	return _rows.has(date) and (_rows[date].get_meta(&"dot") as Badge).visible


func get_close_button() -> Button:
	return _close_button


func get_scroll() -> ScrollContainer:
	return _scroll


## The section titles shown, in order.
func get_headings() -> Array[String]:
	var texts: Array[String] = []
	for heading in _headings:
		texts.append(heading.text)
	return texts


func get_line_texts() -> Array[String]:
	var texts: Array[String] = []
	for line in _lines:
		texts.append(line.text)
	return texts


func _add_heading(kind: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(KIND_ICONS[kind], 24)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	var heading := Label.new()
	heading.text = tr("ui.letter.kind.%s" % kind)
	heading.add_theme_font_size_override("font_size", 18)
	_ink(heading)
	row.add_child(heading)
	_body.add_child(row)
	_headings.append(heading)


## Dark ink on the paper, no outline.
func _ink(label: Label) -> void:
	label.add_theme_color_override("font_color", INK)
	label.add_theme_constant_override("outline_size", 0)


## A round wax seal with a ring and a small cross.
func _seal() -> Control:
	var seal := Control.new()
	seal.custom_minimum_size = Vector2.ONE * SEAL_SIDE
	seal.draw.connect(func() -> void:
		var middle := Vector2.ONE * SEAL_SIDE / 2.0
		seal.draw_circle(middle, SEAL_SIDE / 2.0, SEAL.darkened(0.25))
		seal.draw_circle(middle, SEAL_SIDE / 2.0 - 3.0, SEAL)
		seal.draw_arc(middle, SEAL_SIDE / 2.0 - 8.0, 0.0, TAU, 24, SEAL.lightened(0.2), 2.0)
		seal.draw_line(middle + Vector2(-5, 0), middle + Vector2(5, 0), SEAL.lightened(0.3), 2.0)
		seal.draw_line(middle + Vector2(0, -5), middle + Vector2(0, 5), SEAL.lightened(0.3), 2.0))
	return seal

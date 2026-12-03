class_name LetterPopup
extends ColorRect
## "Nouveautés" (E10-43): what changed in the updates, on a letter with a wax seal. Notes are grouped
## by update date, newest first, in three sections (new, improved, fixed) that scroll. Display only:
## the notes come from `PatchNotes`.

signal closed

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
	_close_button.pressed.connect(close)
	layout.add_child(_close_button)
	hide()


## Shows `groups`, what `PatchNotes.unread` returns: [{date, notes: [{kind, text_key}]}].
func show_notes(groups: Array[Dictionary]) -> void:
	for child in _body.get_children():
		_body.remove_child(child)
		child.queue_free()
	_headings.clear()
	_lines.clear()
	for group in groups:
		var date := Label.new()
		date.text = format_date(group["date"])
		date.theme_type_variation = &"SectionLabel"
		_ink(date)
		_body.add_child(date)
		for kind: String in PatchNotes.KINDS:
			var notes: Array = group["notes"].filter(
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
	show()
	move_to_front()


func close() -> void:
	if visible:
		hide()
		closed.emit()


## "2026-12-02" as the French "02/12/2026".
static func format_date(date: String) -> String:
	var parts := date.split("-")
	return "%s/%s/%s" % [parts[2], parts[1], parts[0]] if parts.size() == 3 else date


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


## The dates shown, as written.
func get_dates() -> Array[String]:
	var dates: Array[String] = []
	for child in _body.get_children():
		if child is Label and (child as Label).theme_type_variation == &"SectionLabel":
			dates.append(child.text)
	return dates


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

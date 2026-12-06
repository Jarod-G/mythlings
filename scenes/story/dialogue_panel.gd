class_name DialoguePanel
extends ColorRect
## A story scene (E5-9) over the current screen: one line at a time with its speaker, "next" until
## the last one, "skip" at any time. The lines come from `Dialogues.scene`.

## The scene was read to the end or skipped.
signal finished

var _lines: Array = []
var _index := 0

@onready var _speaker: Label = %Speaker
@onready var _text: CostLabel = CostLabel.replace(%Text)
@onready var _next_button: Button = %NextButton
@onready var _skip_button: Button = %SkipButton


func _ready() -> void:
	# The text takes the room left, so that the buttons stay put from one line to the next.
	_text.fit_content = false
	_next_button.pressed.connect(next)
	_skip_button.pressed.connect(skip)
	_skip_button.text = tr("ui.story.skip")
	hide()


## Shows `lines` ([{speaker_key, text_key}]) from the first; does nothing for an empty scene. A
## scene asked for while one plays follows it.
func show_scene(lines: Array) -> void:
	if lines.is_empty():
		return
	if visible:
		_lines.append_array(lines)
		_show_line()
		return
	_lines = lines.duplicate()
	_index = 0
	_show_line()
	show()


## The next line; after the last one the scene ends.
func next() -> void:
	if _index + 1 >= _lines.size():
		skip()
		return
	_index += 1
	_show_line()


func skip() -> void:
	if not visible:
		return
	hide()
	finished.emit()


func get_speaker_text() -> String:
	return _speaker.text


func get_line_text() -> String:
	return _text.get_plain()


func get_text_alignment() -> int:
	return _text.vertical_alignment


## The text with its icons as markup.
func get_line_markup() -> String:
	return _text.text


func get_next_button() -> Button:
	return _next_button


func get_skip_button() -> Button:
	return _skip_button


func _show_line() -> void:
	_speaker.text = tr(_lines[_index]["speaker_key"])
	# A line may carry one number (`arg`) for a `%d` of its text, and currency tokens (`{souls}`).
	var line := tr(_lines[_index]["text_key"])
	_text.show_cost(line % _lines[_index]["arg"] if _lines[_index].has("arg") else line)
	_next_button.text = tr("ui.story.close" if _index + 1 >= _lines.size() else "ui.story.next")

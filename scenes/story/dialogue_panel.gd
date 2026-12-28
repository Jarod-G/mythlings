class_name DialoguePanel
extends ColorRect
## A story scene (E5-9, #878) over the current screen, played as a small theatre: its steps from
## `Dialogues.steps` in order, "Et après ?" after each line, "Passer" at any time. Stage directions
## run by themselves; a tap ends the current one.

## The scene was read to the end or skipped.
signal finished
## The player picked a button of a choice with two.
signal chosen(scene_id: String, answer: int)

const WRITE_SECONDS_PER_LETTER := 0.08
## Seconds of the slow fade to the lullaby of the Mist.
const MIST_FADE := 1.5
## Decibels taken off the region's music while a scene plays.
const DUCK_DB := 8.0

var _lines: Array = []
var _index := 0
var _scene := ""
## The scene has no stage direction: its speakers just stand there.
var _plain := true
var _answers := {}  # scene id -> answer picked
var _choice: Array = []
var _wait: Tween
var _writing: Tween
var _write_next := false
## The line shown, cut in pages of two lines at most, and the page read.
var _line := ""
var _pages := PackedStringArray()
var _page := 0
var _stage := StoryStage.new()
var _track_before: StringName

@onready var _panel: PanelContainer = %Panel
@onready var _plate: PanelContainer = %Plate
@onready var _speaker: Label = %Speaker
@onready var _text: CostLabel = CostLabel.replace(%Text)
@onready var _choices: VBoxContainer = %Choices
@onready var _next_button: Button = %NextButton
@onready var _skip_button: Button = %SkipButton
@onready var _audio := AudioDirector.of(self)


func _ready() -> void:
	# Room for 17 px lines: the box keeps thin sides (two lines at most, #878).
	var box := _panel.get_theme_stylebox("panel").duplicate() as StyleBox
	box.content_margin_left = 10
	box.content_margin_right = 10
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_stage)
	move_child(_stage, 0)
	_stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The text takes the room left, so that the buttons stay put from one line to the next.
	_text.fit_content = false
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	_next_button.pressed.connect(next)
	_next_button.text = tr("ui.story.next")
	_skip_button.pressed.connect(skip)
	_skip_button.text = tr("ui.story.skip")
	gui_input.connect(_on_gui_input)
	hide()


## Plays `lines` ([{speaker_key, text_key}], or the steps of `Dialogues.steps`) from the first; does
## nothing for an empty scene. A scene asked for while one plays follows it.
func show_scene(lines: Array) -> void:
	if lines.is_empty():
		return
	if visible:
		_lines.append_array(lines)
		return
	_lines = lines.duplicate()
	_index = 0
	_scene = "-"
	_answers.clear()
	_track_before = _audio.current_music()
	show()
	_audio.duck(DUCK_DB)
	_play()


## The button: ends the current direction or the writing of the line, else goes to the next step.
func next() -> void:
	if _wait != null:
		_end_wait()
	elif _writing != null:
		_writing.custom_step(60.0)
		_writing = null
		_text.visible_ratio = 1.0
	elif visible and _page + 1 < _pages.size():
		_page += 1
		_text.show_cost(_pages[_page])
	elif visible and _choice.is_empty():
		_index += 1
		_play()


## Picks the button `answer` (1 or 2) of the choice shown.
func choose(answer: int) -> void:
	if _choice.is_empty():
		return
	if _choice.size() == 2:
		_answers[_scene] = answer
		chosen.emit(_scene, answer)
	_index += _choice.size()
	_choice = []
	_play()


func skip() -> void:
	if not visible:
		return
	_stop_wait()
	_choice = []
	_stage.reset()
	_audio.stop_loop()
	_audio.duck(0.0)
	_audio.play_music(_track_before)
	hide()
	finished.emit()


func get_stage() -> StoryStage:
	return _stage


func get_speaker_text() -> String:
	return _speaker.text


## The whole line of the step, whatever the page shown.
func get_line_text() -> String:
	return _line if _pages.size() > 1 else _text.get_plain()


func get_line_label() -> CostLabel:
	return _text


func get_text_alignment() -> int:
	return _text.vertical_alignment


## The text with its icons as markup.
func get_line_markup() -> String:
	return _text.text


func get_next_button() -> Button:
	return _next_button


func get_skip_button() -> Button:
	return _skip_button


func get_choice_buttons() -> Array[Node]:
	return _choices.get_children().filter(func(node: Node) -> bool:
		return not node.is_queued_for_deletion())


## Plays the steps from `_index` up to the first that waits for the player or takes time.
func _play() -> void:
	_stop_wait()
	for button in _choices.get_children():
		button.queue_free()
	while _index < _lines.size():
		var step: Dictionary = _lines[_index]
		if step.get("scene", "") != _scene:
			_open(step)
		if step.get("answer", 0) != 0 and step["answer"] != _answers.get(_scene, 0):
			_index += 1
			continue
		match step.get("kind", Dialogues.LINE):
			Dialogues.STAGE:
				var seconds := _direct(step)
				if seconds > 0.0:
					_next_button.hide()
					_wait = create_tween()
					_wait.tween_interval(seconds)
					_wait.tween_callback(_end_wait)
					return
				_index += 1
			Dialogues.CHOICE:
				_show_choice()
				return
			_:
				_show_line(step)
				return
	skip()


## The set of a new scene.
func _open(step: Dictionary) -> void:
	_scene = step.get("scene", "")
	var backdrop: String = step.get("backdrop", "")
	_plain = not _lines.any(func(other: Dictionary) -> bool:
		return other.get("scene", "") == _scene and other.get("kind") == Dialogues.STAGE)
	_stage.reset()
	_stage.set_backdrop(backdrop)
	_panel.hide()
	_plate.hide()
	_write_next = false
	_set_backdrop_sound()


func _direct(step: Dictionary) -> float:
	var action: String = step["action"]
	if action == "write":
		_write_next = true
		return 0.0
	var seconds := _stage.apply(action, step["speaker"], step["value"])
	match action:
		"backdrop":
			_set_backdrop_sound()
		"fire":
			if step["value"] == "out":
				_audio.play_sfx(&"story_fire_out")
			_set_backdrop_sound()
		"mist":
			_audio.play_sfx(&"story_notch")
	return seconds


## The fire loop follows the fire of the camp, with the fox's tune.
func _set_backdrop_sound() -> void:
	var backdrop := _stage.get_backdrop()
	if not backdrop.begins_with("camp"):
		_audio.stop_loop()
		return
	_audio.play_music(&"fox")
	if backdrop == "camp_out":
		_audio.stop_loop()
	else:
		_audio.play_loop(&"story_fire", -6.0 if backdrop == "camp_low" else 0.0)


func _show_line(step: Dictionary) -> void:
	_dress(step)
	_next_button.show()
	# A line may carry one number (`arg`) for a `%d` of its text, and currency tokens (`{souls}`).
	var line := tr(step["text_key"])
	_line = line % step["arg"] if step.has("arg") else line
	_text.visible_ratio = 1.0
	_text.remove_theme_font_override("normal_font")
	if _write_next:
		_write_next = false
		_text.add_theme_font_override("normal_font", get_theme_font("font", "TitleLabel"))
	_pages = _cut(_line)
	_page = 0
	_text.show_cost(_pages[0])
	if _text.has_theme_font_override("normal_font"):
		if not Motion.is_reduced():
			_text.visible_ratio = 0.0
			_writing = create_tween()
			_writing.tween_property(_text, "visible_ratio", 1.0,
					_text.get_plain().length() * WRITE_SECONDS_PER_LETTER)
			_writing.tween_callback(func() -> void: _writing = null)
	if step.get("speaker", "") == Dialogues.UNKNOWN:
		_audio.play_music(&"mist_lullaby", MIST_FADE)
		_audio.play_sfx(&"story_mist")


## `line` in pieces of two lines each at most: a long one is read in two goes, its words untouched.
func _cut(line: String) -> PackedStringArray:
	var font := _text.get_theme_font("normal_font")
	var font_size := _text.get_theme_font_size("normal_font_size")
	# The box's offsets and sides, and a little spare.
	var width := size.x - 32.0
	var limit := font.get_height(font_size) * 2.0 + 1.0
	var pages := PackedStringArray()
	var page := ""
	for word in line.split(" "):
		var longer := word if page == "" else "%s %s" % [page, word]
		if page != "" and font.get_multiline_string_size(longer, HORIZONTAL_ALIGNMENT_LEFT, width,
				font_size).y > limit:
			pages.append(page)
			longer = word
		page = longer
	pages.append(page)
	return pages


## The box, the plate and, in a plain scene, the speaker on stage.
func _dress(step: Dictionary) -> void:
	_panel.show()
	_plate.show()
	_speaker.text = tr(step["speaker_key"])
	if _plain and _stage.get_backdrop() != "":
		_stage.stand(step.get("speaker", ""))


func _show_choice() -> void:
	_choice = []
	var at := _index
	while at < _lines.size() and _lines[at].get("kind") == Dialogues.CHOICE and _choice.size() < 2:
		_choice.append(_lines[at])
		at += 1
	_dress(_choice[0])
	_text.text = ""
	_line = ""
	_pages = []
	_next_button.hide()
	for i in _choice.size():
		var button := Button.new()
		button.theme_type_variation = &"PrimaryButton"
		button.custom_minimum_size = Vector2(0, 48)
		button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		button.text = tr(_choice[i]["text_key"])
		button.pressed.connect(choose.bind(i + 1))
		_choices.add_child(button)
	_audio.attach_buttons(_choices)


func _end_wait() -> void:
	_stop_wait()
	_stage.finish()
	_index += 1
	_play()


func _stop_wait() -> void:
	if _wait != null:
		_wait.kill()
		_wait = null
	if _writing != null:
		_writing.kill()
		_writing = null


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		next()

class_name DialoguePanel
extends ColorRect
## A story scene (E5-9, #878) over the current screen, played as a small theatre: its steps from
## `Dialogues.steps` in order, "Suivant" after each line, "Passer" at any time. Stage directions run
## by themselves with the box away: a tap never cuts them. A line writes itself letter by letter; a
## tap shows it whole, the next one goes on. A long line is cut in boxes, each ending on a
## punctuation mark.

## The scene was read to the end or skipped.
signal finished
## The player picked a button of a choice with two.
signal chosen(scene_id: String, answer: int)

const LETTER_SECONDS := 0.032
## A line written by a hand (`write`).
const WRITE_SECONDS_PER_LETTER := 0.09
## Seconds the writing holds its breath after a mark.
const SHORT_BREATH := 0.14
const LONG_BREATH := 0.32
const LONG_MARKS := ".!?…"
const SHORT_MARKS := ",;:"
const MARKS_TAIL := "»\")"
## Lines of text in the box.
const BOX_LINES := 3
## After a tap that shows the whole text, the next one waits: a double tap must not eat a line.
const TAP_GUARD := 0.25
## Between the end of a direction and what follows.
const SETTLE := 0.3
const BOX_FADE := 0.18
const BOX_HEIGHT := 164.0
const BOX_BOTTOM := 8.0
const CHOICE_HEIGHT := 48.0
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
## The line is written on the burnt paper of the stage, not in the box.
var _on_paper := false
var _text_color: Color
## Letters of the page shown so far, -1 when it is whole; `_hold` is the time before the next one.
var _letters := -1
var _hold := 0.0
var _letter_seconds := LETTER_SECONDS
var _guard := 0.0
var _box_tween: Tween
var _write_next := false
## The line shown, cut in boxes, and the box read.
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
	# Room for 17 px lines: the box keeps thin sides.
	var box := _panel.get_theme_stylebox("panel").duplicate() as StyleBox
	box.content_margin_left = 14
	box.content_margin_right = 14
	box.content_margin_top = 18
	_panel.add_theme_stylebox_override("panel", box)
	add_child(_stage)
	move_child(_stage, 0)
	_stage.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# The text takes the room left, so that the buttons stay put from one line to the next.
	_text.fit_content = false
	_text_color = _text.get_theme_color("default_color")
	_text.mouse_filter = MOUSE_FILTER_IGNORE
	# The words are placed first, then shown: none jumps to the next line while it is written.
	_text.visible_characters_behavior = TextServer.VC_CHARS_AFTER_SHAPING
	_next_button.pressed.connect(tap)
	_next_button.text = tr("ui.story.next")
	_skip_button.pressed.connect(skip)
	_skip_button.text = tr("ui.story.skip")
	gui_input.connect(_on_gui_input)
	hide()
	set_process(false)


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
	set_process(true)
	_audio.duck(DUCK_DB)
	_play()


func _process(delta: float) -> void:
	_guard = maxf(_guard - delta, 0.0)
	if _letters < 0:
		return
	_hold -= delta
	var plain := _text.get_parsed_text()
	while _hold <= 0.0 and _letters >= 0:
		_letters += 1
		_text.visible_characters = _letters
		if _letters >= plain.length():
			_show_all()
			return
		_hold += _letter_seconds + _breath(plain, _letters - 1)


## The rest after the letter at `at`: long after a sentence, short after a comma, none inside "…" or
## before a closing quote.
static func _breath(plain: String, at: int) -> float:
	if plain[at] in MARKS_TAIL + " " and at > 0:
		return 0.0
	var after := plain.substr(at + 1, 1)
	if after != "" and after != " ":
		return 0.0
	if plain[at] in LONG_MARKS:
		return LONG_BREATH
	return SHORT_BREATH if plain[at] in SHORT_MARKS else 0.0


func is_writing() -> bool:
	return _letters >= 0


func _show_all() -> void:
	_letters = -1
	_text.visible_characters = -1
	_stage.hush()


## A finger on the button or the screen: shows the whole text, else goes on. The directions play on.
func tap() -> void:
	if _wait != null or _guard > 0.0:
		return
	if is_writing():
		_guard = TAP_GUARD
	next()


## Ends the current direction or the writing of the line, else goes to the next step.
func next() -> void:
	if _wait != null:
		_end_wait()
	elif is_writing():
		_show_all()
	elif visible and _page + 1 < _pages.size():
		_page += 1
		_write(_pages[_page])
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
	set_process(false)
	_choice = []
	_on_paper = false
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
				# Those who come in one after the other come in together.
				while step["action"] == "enter" and _index + 1 < _lines.size() \
						and _lines[_index + 1].get("action", "") == "enter" \
						and _lines[_index + 1].get("scene", "") == _scene \
						and _lines[_index + 1].get("answer", 0) == 0:
					_index += 1
					var other: Dictionary = _lines[_index]
					seconds = maxf(seconds,
							_stage.apply("enter", other["speaker"], other["value"], true))
				if seconds > 0.0:
					_hide_box()
					_wait = create_tween()
					_wait.tween_interval(seconds + (0.0 if Motion.is_reduced() else SETTLE))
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
	_hide_box()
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
		"crackle":
			_audio.play_loop(&"story_fire", -6.0)
		"shadow":
			if step["value"] == "on":
				_audio.play_sfx(&"story_mist")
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
	if _on_paper:
		_stage.keep_on_paper(_line)
	_on_paper = _write_next and _stage.has_paper()
	_dress(step)
	_next_button.show()
	# A line may carry one number (`arg`) for a `%d` of its text, and currency tokens (`{souls}`).
	var line := tr(step["text_key"])
	_line = line % step["arg"] if step.has("arg") else line
	_text.remove_theme_font_override("normal_font")
	_text.add_theme_color_override("default_color", _text_color)
	_text.centered = _on_paper
	if _on_paper:
		_text.add_theme_color_override("default_color", StoryStage.INK)
	_letter_seconds = LETTER_SECONDS
	if _write_next:
		_write_next = false
		_letter_seconds = WRITE_SECONDS_PER_LETTER
		_text.add_theme_font_override("normal_font", get_theme_font("font", "TitleLabel"))
	_pages = _cut(_line)
	_page = 0
	_write(_pages[0])
	if step.get("speaker", "") == Dialogues.UNKNOWN:
		_audio.play_music(&"mist_lullaby", MIST_FADE)
		_audio.play_sfx(&"story_mist")


func _write(page: String) -> void:
	_text.show_cost(page)
	if Motion.is_reduced():
		_show_all()
		return
	_stage.speak()
	_letters = 0
	_hold = BOX_FADE
	_text.visible_characters = 0


## `line` in boxes of `BOX_LINES` lines at most, its words untouched. A box ends on the last sentence
## that fits, else on the last comma, else (a very long clause) on a word.
func _cut(line: String) -> PackedStringArray:
	var pages := PackedStringArray()
	var words := line.split(" ")
	var from := 0
	while from < words.size():
		var fits := from + 1
		while fits < words.size() and _fits_box(" ".join(words.slice(from, fits + 1))):
			fits += 1
		var to := fits
		if fits < words.size():
			to = _last_mark(words, from, fits, LONG_MARKS)
			if to < 0:
				to = _last_mark(words, from, fits, SHORT_MARKS)
			if to < 0:
				to = fits
		pages.append(" ".join(words.slice(from, to)))
		from = to
	return pages


## The end of the last piece of `words` (from, to) that closes on one of `marks`, -1 for none.
static func _last_mark(words: PackedStringArray, from: int, to: int, marks: String) -> int:
	for end in range(to, from, -1):
		var word := words[end - 1].rstrip(MARKS_TAIL)
		if word == "" and end - 2 >= from:  # « … ? » : the mark is the word before the quote
			word = words[end - 2]
		# Never right before a mark that stands alone ("quoi ?").
		if end < words.size() and words[end].length() == 1 and words[end] in LONG_MARKS + SHORT_MARKS + MARKS_TAIL:
			continue
		if word != "" and word.right(1) in marks:
			return end
	return -1


func _fits_box(text: String) -> bool:
	var font := _text.get_theme_font("normal_font")
	var font_size := _text.get_theme_font_size("normal_font_size")
	# The box's offsets and sides, and a little spare.
	var width := size.x - 40.0
	return font.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, width, font_size).y \
			<= font.get_height(font_size) * BOX_LINES + 1.0


func _show_box() -> void:
	if _panel.visible:
		return
	_panel.show()
	_plate.show()
	if _box_tween:
		_box_tween.kill()
	if Motion.is_reduced():
		return
	_panel.modulate.a = 0.0
	_plate.modulate.a = 0.0
	_box_tween = create_tween().set_parallel()
	_box_tween.tween_property(_panel, "modulate:a", 1.0, BOX_FADE)
	_box_tween.tween_property(_plate, "modulate:a", 1.0, BOX_FADE)


func _hide_box() -> void:
	if _box_tween:
		_box_tween.kill()
	_show_all()
	_text.text = ""
	_panel.modulate.a = 1.0
	_plate.modulate.a = 1.0
	_next_button.hide()
	_panel.hide()
	_plate.hide()


## The box, the plate and, in a plain scene, the speaker on stage.
func _dress(step: Dictionary) -> void:
	_show_box()
	var narrator: bool = step["speaker_key"] == ""
	_speaker.text = "" if narrator else tr(step["speaker_key"])
	if _plain and _stage.get_backdrop() != "":
		_stage.stand(step.get("speaker", ""))
	_stage.focus(step.get("speaker", ""))
	# A choice is only as tall as its buttons; alone on black, it stands in the middle, without a box.
	var alone := _choice.size() == 1 and _stage.get_backdrop() == "black"
	_panel.self_modulate.a = 0.0 if alone or _on_paper else 1.0
	_plate.visible = not alone and not _on_paper and not narrator
	_text.visible = _choice.is_empty()
	var height := BOX_HEIGHT if _choice.is_empty() else 0.0
	if not _choice.is_empty():
		height = _panel.get_theme_stylebox("panel").get_minimum_size().y \
				+ _choice.size() * CHOICE_HEIGHT + (_choice.size() - 1) * 8.0
	var bottom := -BOX_BOTTOM if not alone else -(size.y - height) / 2.0
	var side := 4.0
	if _on_paper:
		var paper := _stage.paper_rect()
		side = paper.position.x
		height = paper.size.y
		bottom = paper.end.y - size.y
	_panel.offset_left = side
	_panel.offset_right = -side
	_panel.offset_bottom = bottom
	_panel.offset_top = bottom - height
	_plate.offset_top = _panel.offset_top - 18.0
	_plate.offset_bottom = _panel.offset_top + 10.0


func _show_choice() -> void:
	_choice = []
	var at := _index
	while at < _lines.size() and _lines[at].get("kind") == Dialogues.CHOICE and _choice.size() < 2:
		_choice.append(_lines[at])
		at += 1
	_on_paper = false
	_dress(_choice[0])
	if _choice.size() == 2:
		_stage.pose("think")
	_show_all()
	_text.text = ""
	_line = ""
	_pages = []
	_next_button.hide()
	for i in _choice.size():
		var button := Button.new()
		button.theme_type_variation = &"CampButton"
		button.add_theme_font_size_override(&"font_size", 17)
		button.custom_minimum_size = Vector2(0, CHOICE_HEIGHT)
		# No wrapping: a button without its width yet asks for a line per letter, a screen high.
		button.clip_text = true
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


func _on_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		tap()

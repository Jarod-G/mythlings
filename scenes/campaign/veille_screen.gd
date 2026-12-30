class_name VeilleScreen
extends ColorRect
## The battery saver of the auto mode (#639): an almost black screen over the game, drawn at a few
## frames a second (`AutoFarm` keeps the phone awake). Display only: the fights go on as usual.

signal woken

## Seconds without a touch before the auto mode dims by itself.
const IDLE_SECONDS := 20.0
const MAX_FPS := 5
const TEXT_COLOR := Color(0.42, 0.37, 0.3)
const SECTION := "veille"
## The active screen is in this group: decors stop what they draw in the air (#751).
const DIMMED_GROUP := "veille_dimmed"
const KEY := "auto"
const SPRITE := "res://assets/sprites/storyteller/base_default_south.png"

var _column := VBoxContainer.new()
var _level := Label.new()
var _count := Label.new()
var _gains := Label.new()
var _time := Label.new()
var _end := Label.new()
var _sprite := TextureRect.new()
var _hint := Label.new()
var _paused := false
var _seconds := 0.0
var _previous_fps := 0
var _previous_low := false
var _active := false
var _going := false


static func is_automatic() -> bool:
	var config := ConfigFile.new()
	return config.load(Motion.path) != OK or bool(config.get_value(SECTION, KEY, true))


static func set_automatic(on: bool) -> void:
	var config := ConfigFile.new()
	config.load(Motion.path)
	config.set_value(SECTION, KEY, on)
	config.save(Motion.path)


func _init() -> void:
	color = Color.BLACK
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()
	# Nothing moves (#649): the block is centred by its container.
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	centre.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(centre)
	_column.mouse_filter = MOUSE_FILTER_IGNORE
	_column.add_theme_constant_override(&"separation", 12)
	centre.add_child(_column)
	_sprite.texture = load(SPRITE)
	_sprite.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sprite.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.custom_minimum_size = Vector2(96, 96)
	_sprite.size_flags_horizontal = SIZE_SHRINK_CENTER
	_sprite.modulate = TEXT_COLOR
	_column.add_child(_sprite)
	for label: Label in [_level, _count, _gains, _time, _end]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_color_override(&"font_color", TEXT_COLOR)
		label.custom_minimum_size.x = 280
		_column.add_child(label)
	_hint.text = tr("ui.veille.wake")
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_hint.add_theme_color_override(&"font_color", TEXT_COLOR)
	_column.add_child(_hint)


func start(level: String, runs: int, limit: int, gains: String) -> void:
	_level.text = level
	_end.hide()
	_hint.show()
	_paused = false
	_seconds = 0.0
	show_progress(runs, limit, gains)
	_show_time()
	_going = true
	_active = true
	add_to_group(DIMMED_GROUP)
	_previous_fps = Engine.max_fps
	_previous_low = OS.low_processor_usage_mode
	Engine.max_fps = MAX_FPS
	OS.low_processor_usage_mode = true
	show()


func show_progress(runs: int, limit: int, gains: String) -> void:
	_count.text = tr("ui.auto.count") % [runs, limit]
	_gains.text = tr("ui.auto.gains") % gains if gains != "" else ""


## The run waits for a touch after `fights` fights: the touch wakes on the choice.
func show_paused(fights: int) -> void:
	_paused = true
	_end.text = tr("ui.auto.paused") % fights
	_end.show()
	_hint.hide()


## The auto mode is over: says why.
func show_ended(reason: String) -> void:
	if not _going:
		return
	_going = false
	_hint.show()
	_end.text = tr("ui.auto.stopped_defeat" if reason == AutoFarm.DEFEAT
			else "ui.auto.stopped_capture" if reason == AutoFarm.CAPTURE else "ui.auto.stopped")
	_end.show()


func wake() -> void:
	if not _active:
		return
	_active = false
	if is_in_group(DIMMED_GROUP):
		remove_from_group(DIMMED_GROUP)
	Engine.max_fps = _previous_fps
	OS.low_processor_usage_mode = _previous_low
	hide()
	woken.emit()


func is_active() -> bool:
	return _active


func get_texts() -> PackedStringArray:
	return PackedStringArray([_level.text, _count.text, _gains.text, _time.text,
			_end.text if _end.visible else ""])


func _process(delta: float) -> void:
	if not _active:
		return
	if _going and not _paused:
		_seconds += delta
		_show_time()


func _show_time() -> void:
	var total := int(_seconds)
	_time.text = tr("ui.veille.time") % ("%d:%02d" % [total / 60, total % 60])


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and not event.pressed:
		accept_event()
		wake()

class_name IntroPlayer
extends ColorRect
## The intro video over everything (E10-56): it fills the screen, "Passer" after a second.
## The end, the button and Android back (through `skip`) all emit `finished` once. Display only.

signal finished

const VIDEO := "res://assets/video/intro.ogv"
const VIDEO_SIZE := Vector2(720, 1600)
## The part from the bottom that is never cropped: the titles and subtitles sit in it.
const KEPT_HEIGHT := 1280.0
const SKIP_DELAY := 1.0
const SKIP_SIZE := Vector2(96, 48)
const MARGIN := 12.0

var _video := VideoStreamPlayer.new()
var _skip := Button.new()
var _done := false


func _init() -> void:
	color = UiPalette.BACKGROUND
	set_anchors_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	clip_contents = true
	_video.expand = true
	_video.mouse_filter = MOUSE_FILTER_IGNORE
	_video.stream = load(VIDEO)
	_video.finished.connect(skip)
	add_child(_video)
	resized.connect(_place_video)
	_skip.text = tr("ui.intro.skip")
	_skip.custom_minimum_size = SKIP_SIZE
	_skip.set_anchors_preset(PRESET_TOP_RIGHT)
	_skip.offset_left = -SKIP_SIZE.x - MARGIN
	_skip.offset_right = -MARGIN
	_skip.offset_top = MARGIN
	_skip.offset_bottom = MARGIN + SKIP_SIZE.y
	_skip.modulate.a = 0.0
	_skip.disabled = true
	_skip.pressed.connect(skip)
	add_child(_skip)
	hide()


## Plays from the start. `sound` false mutes the video (the sound setting).
func play(sound := true) -> void:
	_done = false
	_video.volume_db = 0.0 if sound else -80.0
	_skip.modulate.a = 0.0
	_skip.disabled = true
	show()
	move_to_front()
	_video.play()
	get_tree().create_timer(SKIP_DELAY).timeout.connect(_show_skip)


## Leaves the intro; does nothing when it is not playing.
func skip() -> void:
	if _done or not visible:
		return
	_done = true
	_video.stop()
	hide()
	finished.emit()


## Fills the width (a short screen loses sky, never the subtitles); bars on the sides only on a wide one.
static func video_rect(screen: Vector2) -> Rect2:
	var zoom := minf(maxf(screen.x / VIDEO_SIZE.x, screen.y / VIDEO_SIZE.y), screen.y / KEPT_HEIGHT)
	var shown := VIDEO_SIZE * zoom
	return Rect2(Vector2((screen.x - shown.x) / 2.0, screen.y - shown.y), shown)


func is_playing() -> bool:
	return visible and not _done


func get_skip_button() -> Button:
	return _skip


func get_video() -> VideoStreamPlayer:
	return _video


func _show_skip() -> void:
	if is_playing():
		_skip.disabled = false
		_skip.modulate.a = 1.0


func _place_video() -> void:
	var rect := video_rect(size)
	_video.position = rect.position
	_video.size = rect.size

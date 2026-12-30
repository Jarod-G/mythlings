class_name ProgressionShow
extends ColorRect
## The short shows of the monster sheet (E10-68): forging a relic (an anvil, three hammer hits, the
## result on a card), gaining a star, and the max awakening (`AwakenShow`). Display only: the core has already
## decided the result, the show only tells it. A tap skips (an awakening to its result); "Réduire les animations" gives the short
## version (the card or banner at once). No full-screen flash: the burst stays on the anvil or the
## portrait, and nothing flashes more than three times a second (DECISIONS, #291).

signal finished

const DIM := Color(0, 0, 0, 0.78)
const HITS := 3
const HIT_SECONDS := 0.32
const SWING_ANGLE := -55.0
const CARD_SECONDS := 1.5
const SHAKE_PIXELS := 3.0
const ANVIL_SIZE := Vector2(140, 90)

var _playing := false
var _anvil := Control.new()
var _hammer := Control.new()
var _card := PanelContainer.new()
var _card_label := Label.new()
var _card_old := Label.new()
var _ok := Button.new()
var _tween: Tween
var _audio: AudioDirector
var _awaken := AwakenShow.new()


func _ready() -> void:
	color = DIM
	top_level = true
	# Over the sheet's star plate, which is raised.
	z_index = 2
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_audio = AudioDirector.of(self)
	_anvil.custom_minimum_size = ANVIL_SIZE
	_anvil.size = ANVIL_SIZE
	_anvil.draw.connect(_draw_anvil)
	add_child(_anvil)
	_hammer.size = Vector2(24, 80)
	_hammer.pivot_offset = Vector2(12, 76)
	_hammer.draw.connect(_draw_hammer)
	add_child(_hammer)
	_card_label.add_theme_font_size_override("font_size", 24)
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_old.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := VBoxContainer.new()
	box.add_child(_card_old)
	box.add_child(_card_label)
	_ok.text = tr("ui.show.ok")
	_ok.custom_minimum_size = Vector2(120, 48)
	_ok.pressed.connect(skip)
	box.add_child(_ok)
	_card.add_child(box)
	add_child(_card)
	add_child(_awaken)
	_awaken.done.connect(_finish)
	_hide_all()
	hide()


func _exit_tree() -> void:
	Toast.release(get_tree())


## Forges a relic of `stat`; `bonus_text` is what it now gives ("ATQ +12 %"), `old_text` the value it
## replaces ("" for a new relic).
func play_forge(stat: String, bonus_text: String, old_text := "") -> void:
	_begin()
	_card_label.text = bonus_text
	_card_old.text = old_text
	_card_old.visible = old_text != ""
	_card_old.add_theme_color_override("font_color", UiPalette.TEXT_DIM)
	_anvil.show()
	_hammer.show()
	_place(_anvil, Vector2(0, 40))
	_hammer.position = _anvil.position + Vector2(ANVIL_SIZE.x / 2.0 - 12.0, -70.0)
	_hammer.rotation_degrees = 0.0
	_card.hide()
	if Motion.is_reduced():
		_show_card()
		return
	_tween = create_tween()
	for hit in HITS:
		_tween.tween_property(_hammer, "rotation_degrees", SWING_ANGLE, HIT_SECONDS * 0.6)
		_tween.tween_property(_hammer, "rotation_degrees", 12.0, HIT_SECONDS * 0.4) \
				.set_ease(Tween.EASE_IN)
		_tween.tween_callback(_on_hit.bind(hit))
	_tween.tween_callback(_show_card)


## A star gained: `stars` of `max_stars` now. `info` feeds its result (see `AwakenShow.play`). The
## show stays on its result until "Continuer".
func play_awaken(monster_id: String, element_id: String, stars: int, max_stars: int,
		info := {}) -> void:
	_begin()
	Toast.hold(get_tree())
	_awaken.play(monster_id, element_id, stars, max_stars, info)


## Ends the show now; an awakening goes to its result first.
func skip() -> void:
	if not _playing:
		return
	if _awaken.visible and not _awaken.is_showing_result():
		_awaken.show_result()
	else:
		_finish()


func is_playing() -> bool:
	return _playing


func get_card_text() -> String:
	return _card_label.text if _card.visible else ""


## The awakening show, visible while it plays.
func get_awaken() -> AwakenShow:
	return _awaken


func _gui_input(event: InputEvent) -> void:
	if _playing and event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()


func _begin() -> void:
	if _tween:
		_tween.kill()
	_hide_all()
	_playing = true
	show()
	move_to_front()


func _hide_all() -> void:
	for node: CanvasItem in [_anvil, _hammer, _card, _awaken]:
		node.hide()


func _place(node: Control, offset: Vector2, node_size := Vector2.ZERO) -> void:
	if node_size != Vector2.ZERO:
		node.size = node_size
	node.position = (size - node.size) / 2.0 + offset


func _on_hit(hit: int) -> void:
	var last := hit == HITS - 1
	_audio.play_sfx(&"hit", 0.9 + 0.05 * hit)
	_audio.vibrate(25)
	Motion.sparkle(_anvil)
	var rest := _anvil.position
	var shake := create_tween()
	shake.tween_property(_anvil, "position:x", rest.x + SHAKE_PIXELS, 0.04)
	shake.tween_property(_anvil, "position:x", rest.x - SHAKE_PIXELS, 0.04)
	shake.tween_property(_anvil, "position:x", rest.x, 0.04)
	if last:
		_audio.play_sfx(&"capture")


func _show_card() -> void:
	_hammer.hide()
	_card.show()
	_card.reset_size()
	_place(_card, Vector2(0, -90))
	Motion.pop_in(_card)
	_end_after(CARD_SECONDS)


func _end_after(seconds: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(seconds)
	_tween.tween_callback(_finish)


func _finish() -> void:
	if not _playing:
		return
	_playing = false
	if _tween:
		_tween.kill()
	_hide_all()
	hide()
	Toast.release(get_tree())
	finished.emit()


func _draw_anvil() -> void:
	var top := Rect2(0, 0, ANVIL_SIZE.x, 30)
	_anvil.draw_rect(top, UiPalette.MUTED)
	_anvil.draw_rect(Rect2(ANVIL_SIZE.x * 0.3, 30, ANVIL_SIZE.x * 0.4, 30), UiPalette.PANEL_LIGHT)
	_anvil.draw_rect(Rect2(ANVIL_SIZE.x * 0.15, 60, ANVIL_SIZE.x * 0.7, 30), UiPalette.PANEL)
	_anvil.draw_rect(top, UiPalette.OUTLINE, false, 2.0)


func _draw_hammer() -> void:
	draw_hammer(_hammer)


## The forge hammer, 24x80, held at its foot (also the Atelier's craft show).
static func draw_hammer(canvas: Control) -> void:
	canvas.draw_rect(Rect2(8, 24, 8, 56), UiPalette.PRIMARY_EDGE)
	canvas.draw_rect(Rect2(0, 0, 24, 26), UiPalette.TEXT_DIM)
	canvas.draw_rect(Rect2(0, 0, 24, 26), UiPalette.OUTLINE, false, 2.0)

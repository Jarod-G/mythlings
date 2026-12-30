class_name HomeReadyArrows
extends Control
## The winged stars of Home (#907, redrawn 30/12): over a team monster that can level up now, two at most, the
## lowest first. A tap asks for "Monter l'équipe"; the monster under it is still petted. Never over a
## tag, "Jouer" or another monster's face. Display only: who is ready comes from `TeamInsight`.

signal tapped

const TOUCH := Vector2(44, 44)
const MOST := 2
## From the feet of a monster to the middle of its arrow.
const ABOVE := Vector2(0, -92)
const FACE := Vector2(36, 32)
## From the feet to the middle of a face.
const FACE_UP := Vector2(0, -40)
const BOB_PIXELS := 3.0
const BOB_SPEED := 4.0
const STAR := preload("res://assets/sprites/fx/fx_star.png")
const STAR_FRAME := 24
const STAR_SCALE := 2
const STAR_FRAMES := 6
const STAR_FPS := 8.0

## The global rects an arrow never covers.
var avoid: Callable = func() -> Array[Rect2]: return []

## True while the tutorial points somewhere: no arrow then.
var held: Callable = func() -> bool: return false

var _backdrop: HomeBackdrop
var _petting: HomePetting
var _ready_ones: Array[int] = []
var _buttons: Array[Button] = []
var _time := 0.0


func _init(backdrop: HomeBackdrop, petting: HomePetting) -> void:
	_backdrop = backdrop
	_petting = petting
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_preset(PRESET_FULL_RECT)
	for i in MOST:
		var button := Button.new()
		button.focus_mode = Control.FOCUS_NONE
		button.size = TOUCH
		for state: String in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		button.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		button.draw.connect(_draw_arrow.bind(button))
		button.pressed.connect(func() -> void: tapped.emit())
		button.hide()
		add_child(button)
		_buttons.append(button)


## The team indices that can level up, the lowest level first.
func show_ready(indices: Array[int]) -> void:
	_ready_ones = indices.duplicate()
	_backdrop.set_eager(_ready_ones)
	place()


## The team indices with an arrow now.
func get_shown() -> Array[int]:
	var shown: Array[int] = []
	for button in _buttons:
		if button.visible:
			shown.append(button.get_meta(&"monster"))
	return shown


func get_arrow(order: int) -> Button:
	return _buttons[order]


func _process(delta: float) -> void:
	if not is_visible_in_tree() or _ready_ones.is_empty():
		return
	if not Motion.is_reduced():
		_time += delta
	place()


func place() -> void:
	var bodies := _backdrop.get_bodies()
	var feet := _backdrop.get_team_feet()
	var used := 0
	var petted := range(bodies.size()).any(func(i: int) -> bool: return _petting.is_reacting(i))
	if not petted and not held.call():
		var blocked := _blocked()
		for index in _ready_ones:
			if used == MOST or index >= bodies.size():
				continue
			var rect := Rect2((feet[index] + ABOVE - TOUCH / 2.0).round(), TOUCH)
			if not _is_clear(rect, index, feet, blocked):
				continue
			var button := _buttons[used]
			var bob := roundf(sin(_time * BOB_SPEED) * BOB_PIXELS)
			button.position = rect.position + Vector2(0, bob)
			button.set_meta(&"monster", index)
			button.show()
			button.queue_redraw()
			used += 1
	for i in range(used, MOST):
		_buttons[i].hide()


## The rects to avoid, in this layer.
func _blocked() -> Array[Rect2]:
	var rects: Array[Rect2] = []
	for rect: Rect2 in avoid.call():
		rect.position -= global_position
		rects.append(rect)
	return rects


func _is_clear(rect: Rect2, index: int, feet: PackedVector2Array, blocked: Array[Rect2]) -> bool:
	for other: Rect2 in blocked:
		if rect.intersects(other):
			return false
	for i in feet.size():
		if i != index and rect.intersects(Rect2(feet[i] + FACE_UP - FACE / 2.0, FACE)):
			return false
	return true


func _draw_arrow(button: Button) -> void:
	var side := STAR_FRAME * STAR_SCALE
	var frame := int(_time * STAR_FPS) % STAR_FRAMES
	button.draw_texture_rect_region(STAR,
			Rect2(((TOUCH - Vector2.ONE * side) / 2.0).round(), Vector2.ONE * side),
			Rect2(frame * STAR_FRAME, 0, STAR_FRAME, STAR_FRAME))

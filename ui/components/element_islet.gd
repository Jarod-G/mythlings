class_name ElementIslet
extends Control
## The stage of the monster sheet (E10-71): a floating islet of the monster's element, the shadow
## and the monster standing on it, all gently floating together. A tap on the monster makes it jump.
## Display only.

## The monster jumped (a tap on an owned one, not already in the air).
signal jumped

const ISLET := "res://assets/sprites/ui/islets/%s.png"
## Tall enough for the tallest sprite (90 px at 2x above its feet), bob and breath included (#648),
## and no taller: the level button under it must stay above the fold.
const SIZE := Vector2(144, 130)
## The islet at twice its 64×32 pixels, and where its surface row ends up.
const ISLET_RECT := Rect2(8, 71, 128, 64)
const FEET := 97.0
const FLOAT_PIXELS := 2.0
const FLOAT_SECONDS := 3.2
## Time before the monster answers another tap.
const JUMP_REST_MS := 700
## A finger moving more than this swipes to the next monster rather than taps.
const TAP_SLOP := 8.0
const SHADOW := Color(0, 0, 0, 0.35)
const SHADOW_SIZE := Vector2(56, 12)
## An unmet monster stands on a plain grey rock.
const UNKNOWN_TINT := Color(0.45, 0.45, 0.45)

var element_id := "":
	set(value):
		element_id = value
		var known := ResourceLoader.exists(ISLET % value)
		_islet.texture = load(ISLET % (value if known else "rock"))
		_islet.modulate = Color.WHITE if known else UNKNOWN_TINT

var _island := Control.new()
var _islet := TextureRect.new()
var _shadow := Control.new()
var _portrait := MonsterPortrait.new()
var _time := 0.0
var _jumped_at := -JUMP_REST_MS
var _press := Vector2.INF


func _init() -> void:
	custom_minimum_size = SIZE
	mouse_filter = Control.MOUSE_FILTER_PASS
	_island.size = SIZE
	_islet.position = ISLET_RECT.position
	_islet.size = ISLET_RECT.size
	_islet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_islet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shadow.position = Vector2((SIZE.x - SHADOW_SIZE.x) / 2.0, FEET - SHADOW_SIZE.y / 2.0)
	_shadow.size = SHADOW_SIZE
	_shadow.draw.connect(_draw_shadow)
	_portrait.custom_minimum_size = MonsterPortrait.LARGE
	_portrait.size = MonsterPortrait.LARGE
	_portrait.position = Vector2((SIZE.x - MonsterPortrait.LARGE.x) / 2.0,
			FEET - MonsterPortrait.LARGE.y)
	for node: Control in [_island, _islet, _shadow, _portrait]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node: Control in [_islet, _shadow, _portrait]:
		_island.add_child(node)
	add_child(_island)


func get_portrait() -> MonsterPortrait:
	return _portrait


## How far the island is from its resting place, always zero with "reduce motion".
func get_float_offset() -> float:
	return _island.position.y


## The monster of the stage, its feet on the ground whatever its sprite.
func show_monster(monster_id: String, element: String, owned: bool) -> void:
	_portrait.show_monster(monster_id, element, owned)
	_portrait.position.y = roundf(FEET - _portrait.get_feet_height())


## Shrinks a monster taller than `room` pixels above the ground, its feet staying put (#900).
func fit_height(room: float) -> void:
	var feet := _portrait.get_feet_height()
	var tall := feet - _portrait.get_visible_rect().position.y
	_portrait.pivot_offset = Vector2(_portrait.size.x / 2.0, feet)
	_portrait.scale = Vector2.ONE * (minf(room / tall, 1.0) if tall > 0.0 else 1.0)


## Makes an owned monster jump; false while it is still in the air or cannot.
func jump() -> bool:
	var now := Time.get_ticks_msec()
	if _portrait.is_silhouette() or now - _jumped_at < JUMP_REST_MS:
		return false
	_jumped_at = now
	_portrait.jump()
	jumped.emit()
	return true


func _process(delta: float) -> void:
	_time = fmod(_time + delta, FLOAT_SECONDS)
	# Whole pixels: pixel art does not shimmer.
	_island.position.y = 0.0 if Motion.is_reduced() \
			else roundf(sin(TAU * _time / FLOAT_SECONDS) * FLOAT_PIXELS)


func _gui_input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button == null or button.button_index != MOUSE_BUTTON_LEFT:
		return
	if button.pressed:
		_press = button.position
	else:
		if button.position.distance_to(_press) <= TAP_SLOP:
			jump()
		_press = Vector2.INF


func _draw_shadow() -> void:
	_shadow.draw_set_transform(SHADOW_SIZE / 2.0, 0.0, Vector2(1.0, SHADOW_SIZE.y / SHADOW_SIZE.x))
	_shadow.draw_circle(Vector2.ZERO, SHADOW_SIZE.x / 2.0, SHADOW)

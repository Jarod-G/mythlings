class_name StorytellerIslet
extends Control
## The stage of the Conteur tab (#714): the Storyteller, big, on his floating island (lantern tree,
## old books, candle). Island and Conteur float together; a complete set of gear lets an aura rise
## from the ground in the colour of its lowest rarity. The night sky behind is the screen's.
## Everything calm stops with "reduce motion". Display only.

const ISLAND := preload("res://assets/sprites/ambiance/island.png")
const ART_SCALE := 3
## Screen pixels of empty sky cut off the top of the picture.
const CROP := 42.0
## The island's tip runs under the slots: a full set's bonus needs the room.
const SIZE := Vector2(360, 258)
## The feet stand at art pixel (60, 67) of the island.
const FEET := Vector2(60, 67) * ART_SCALE - Vector2(0, CROP)
const SPRITE_SIZE := 144.0
const FLOAT_PIXELS := 3.0
const FLOAT_SECONDS := 3.6
## Where the lantern and the candle flame are, their glow radius.
const GLOWS: Array[Vector3] = [Vector3(112, 100, 28), Vector3(279, 90, 18)]
const FIREFLIES: Array[Vector2] = [Vector2(48, 196), Vector2(132, 62), Vector2(250, 148),
		Vector2(326, 70), Vector2(300, 232)]
const AURA_STREAKS := 20
const AURA_SECONDS := 2.4
const AURA_HEIGHT := 96.0
const BURST_SECONDS := 0.8

var _island := Control.new()
var _picture := TextureRect.new()
var _glow := Control.new()
var _aura := Control.new()
var _sprite := ConteurSprite.new()
var _time := 0.0
var _aura_rarity := ""
var _burst_left := 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_island.size = SIZE
	_picture.position = Vector2(0, -CROP)
	_picture.size = ISLAND.get_size() * ART_SCALE
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.texture = ISLAND
	_sprite.size = Vector2(SPRITE_SIZE, SPRITE_SIZE)
	_sprite.position = (FEET - Vector2(SPRITE_SIZE / 2.0, ConteurSprite.FEET_ROW * ART_SCALE)).round()
	_glow.size = SIZE
	_aura.size = SIZE
	for node: Control in [_island, _picture, _glow, _aura, _sprite]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_glow.draw.connect(_draw_glows)
	_aura.draw.connect(_draw_aura)
	for node: Control in [_picture, _glow, _aura, _sprite, Fireflies.new(FIREFLIES)]:
		_island.add_child(node)
	add_child(_island)


func set_look(look: String) -> void:
	_sprite.set_look(look)


func set_equipped(equipped: Dictionary) -> void:
	_sprite.set_equipped(equipped)


## The aura of the set: `rarity` is "" for none. `burst` plays the short flare of a new tier.
func set_aura(rarity: String, burst := false) -> void:
	_aura_rarity = rarity
	if burst and rarity != "":
		_burst_left = BURST_SECONDS
	_aura.queue_redraw()


func get_aura_rarity() -> String:
	return _aura_rarity


func is_bursting() -> bool:
	return _burst_left > 0.0


func bounce() -> void:
	_sprite.bounce()


func get_sprite() -> ConteurSprite:
	return _sprite


## How far the island is from its resting place, always zero with "reduce motion".
func get_float_offset() -> float:
	return _island.position.y


func _process(delta: float) -> void:
	_time += delta
	_burst_left = maxf(_burst_left - delta, 0.0)
	var reduced := Motion.is_reduced()
	# Whole pixels: pixel art does not shimmer.
	_island.position.y = 0.0 if reduced else roundf(sin(TAU * _time / FLOAT_SECONDS) * FLOAT_PIXELS)
	if not reduced:
		_glow.queue_redraw()
		if _aura_rarity != "":
			_aura.queue_redraw()


## Lantern and candle: a soft breathing light.
func _draw_glows() -> void:
	var still := Motion.is_reduced()
	for i in GLOWS.size():
		var breath := 1.0 if still else 0.85 + 0.15 * sin(_time * 2.6 + i * 1.9)
		var at := Vector2(GLOWS[i].x, GLOWS[i].y)
		for ring in 3:
			_glow.draw_circle(at, GLOWS[i].z * (1.0 - ring * 0.3) * breath,
					Color(UiPalette.PRIMARY, 0.09))


## Soft glow at the feet and light streaks rising from the ground; a flare at a new tier.
func _draw_aura() -> void:
	if _aura_rarity == "" or not ConteurSprite.PALETTES.has(_aura_rarity):
		return
	var ramp: Array = ConteurSprite.PALETTES[_aura_rarity]
	var strength := 1.0 + (_burst_left / BURST_SECONDS) * 0.8
	var glow: Color = ramp[1]
	_aura.draw_set_transform(FEET, 0.0, Vector2(1.0, 0.25))
	_aura.draw_circle(Vector2.ZERO, 60.0, Color(glow, 0.35 * strength))
	_aura.draw_circle(Vector2.ZERO, 40.0, Color(ramp[2], 0.3 * strength))
	_aura.draw_set_transform(Vector2.ZERO)
	var still := Motion.is_reduced()
	for i in AURA_STREAKS:
		var phase := 0.5 if still else fposmod(_time / AURA_SECONDS + i / float(AURA_STREAKS), 1.0)
		var x := FEET.x + (fposmod(i * 37.0, 116.0) - 58.0)
		var rise := phase * AURA_HEIGHT
		var length := 10.0 + fposmod(i * 11.0, 16.0)
		var alpha := sin(PI * phase) * 0.8 * minf(strength, 1.4)
		var top := FEET.y - 4.0 - rise - length
		_aura.draw_rect(Rect2(roundf(x), roundf(top), 4.0, length), Color(ramp[2], alpha))
		_aura.draw_rect(Rect2(roundf(x) - 1.0, roundf(top) + length - 4.0, 5.0, 4.0),
				Color(ramp[1], alpha * 0.6))

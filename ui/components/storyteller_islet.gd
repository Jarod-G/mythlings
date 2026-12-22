class_name StorytellerIslet
extends Control
## The stage of the Conteur tab (E16 polish): the Storyteller, big, standing on his own islet of
## stacked books above the Mist. The whole island floats; wisps of Mist and loose pages drift; a
## complete set of gear lets an aura rise from the ground in the colour of its lowest rarity.
## Everything calm stops with "reduce motion". Display only.

const ISLET := "res://assets/sprites/ui/islets/islet_storyteller.png"
const SIZE := Vector2(344, 320)
## The art is 64x32 pixels, drawn at 4x.
const ART_SCALE := 4
const ISLET_RECT := Rect2(44, 216, 256, 128)
## Row of the islet's surface where the feet stand, 12 art pixels from its top.
const FEET := Vector2(172, 264)
const SPRITE_SIZE := 192.0
const FLOAT_PIXELS := 3.0
const FLOAT_SECONDS := 3.6
const AURA_STREAKS := 20
const AURA_SECONDS := 2.4
const AURA_HEIGHT := 120.0
const BURST_SECONDS := 0.8
const PAGE_COLOR := Color("ead4aa")
const MIST_COLOR := Color(0.78, 0.84, 0.92)

var _island := Control.new()
var _mist := Control.new()
var _islet := TextureRect.new()
var _aura := Control.new()
var _sprite := ConteurSprite.new()
var _pages := Control.new()
var _time := 0.0
var _aura_rarity := ""
var _burst_left := 0.0


func _init() -> void:
	custom_minimum_size = SIZE
	size = SIZE
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_island.size = SIZE
	_islet.position = ISLET_RECT.position
	_islet.size = ISLET_RECT.size
	_islet.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_islet.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_islet.texture = load(ISLET)
	_sprite.size = Vector2(SPRITE_SIZE, SPRITE_SIZE)
	_sprite.position = (FEET - Vector2(SPRITE_SIZE / 2.0, ConteurSprite.FEET_ROW * ART_SCALE)).round()
	for node: Control in [_island, _mist, _islet, _aura, _sprite, _pages]:
		node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for node: Control in [_mist, _aura, _pages]:
		node.size = SIZE
	_mist.draw.connect(_draw_mist)
	_aura.draw.connect(_draw_aura)
	_pages.draw.connect(_draw_pages)
	for node: Control in [_mist, _islet, _aura, _sprite, _pages]:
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
		_mist.queue_redraw()
		_pages.queue_redraw()
		if _aura_rarity != "":
			_aura.queue_redraw()


func _draw_mist() -> void:
	var still := Motion.is_reduced()
	for i in 4:
		var drift := 0.0 if still else sin(TAU * (_time / 7.0 + i * 0.27)) * 14.0
		var centre := Vector2(60.0 + i * 74.0 + drift, 318.0 + (i % 2) * 14.0)
		var width := 70.0 - (i % 2) * 18.0
		for row in 3:
			var strip := Rect2(centre.x - width / 2.0 + row * 6.0, centre.y + row * 6.0 - 14.0,
					width - row * 12.0, 6.0)
			_mist.draw_rect(strip, Color(MIST_COLOR, 0.14 - row * 0.04))


func _draw_pages() -> void:
	var still := Motion.is_reduced()
	for i in 3:
		var phase := 0.0 if still else sin(TAU * (_time / 5.0 + i * 0.33))
		var at := Vector2(52.0 + i * 112.0 + phase * 6.0, 196.0 - i % 2 * 30.0 - phase * 8.0).round()
		_pages.draw_rect(Rect2(at, Vector2(8, 6)), PAGE_COLOR)
		_pages.draw_rect(Rect2(at + Vector2(2, 2), Vector2(4, 1)), Color("c4a46c"))


## Soft glow at the feet and light streaks rising from the ground; a flare at a new tier.
func _draw_aura() -> void:
	if _aura_rarity == "" or not ConteurSprite.PALETTES.has(_aura_rarity):
		return
	var ramp: Array = ConteurSprite.PALETTES[_aura_rarity]
	var strength := 1.0 + (_burst_left / BURST_SECONDS) * 0.8
	var glow: Color = ramp[1]
	_aura.draw_set_transform(FEET, 0.0, Vector2(1.0, 0.25))
	_aura.draw_circle(Vector2.ZERO, 78.0, Color(glow, 0.35 * strength))
	_aura.draw_circle(Vector2.ZERO, 52.0, Color(ramp[2], 0.3 * strength))
	_aura.draw_set_transform(Vector2.ZERO)
	var still := Motion.is_reduced()
	for i in AURA_STREAKS:
		var phase := 0.5 if still else fposmod(_time / AURA_SECONDS + i / float(AURA_STREAKS), 1.0)
		var x := FEET.x + (fposmod(i * 37.0, 150.0) - 75.0)
		var rise := phase * AURA_HEIGHT
		var length := 10.0 + fposmod(i * 11.0, 16.0)
		var alpha := sin(PI * phase) * 0.8 * minf(strength, 1.4)
		var top := FEET.y - 4.0 - rise - length
		_aura.draw_rect(Rect2(roundf(x), roundf(top), 4.0, length), Color(ramp[2], alpha))
		_aura.draw_rect(Rect2(roundf(x) - 1.0, roundf(top) + length - 4.0, 5.0, 4.0),
				Color(ramp[1], alpha * 0.6))

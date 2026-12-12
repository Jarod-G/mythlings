class_name HomeConteur
extends Control
## The Storyteller behind the Home team (E16-15): now and then they raise their grimoire and send a
## glow to each monster in turn, in the colour of the best rarity worn. A picture only: nothing is
## boosted here. The owner steps it, places `fx` over the team and gives the monsters.

## The glow reached monster `index` (team order).
signal monster_boosted(index: int)

## Its own size: the Storyteller is as tall as the monsters.
const SPRITE_SIZE := Vector2(48, 48)
## Feet of the doll, from the top left of the sprite (docs/ART_CONTEUR.md, row 45 of 48).
const FEET := Vector2(24, 45)
const FIRST_CAST_SECONDS := 0.8
const CAST_EVERY := Vector2i(15, 20)
const RAISE_SECONDS := 0.4
const BOLT_GAP := 0.3
const BOLT_SECONDS := 0.35
const POP_SECONDS := 0.45
const LIFT := 3.0
## Height of the arc a glow follows on its way.
const BOLT_ARC := 12.0
const CAST_SEED := 601
## Where the glow leaves from (the grimoire) and where it lands, from the feet.
const BOOK := Vector2(10, -22)
const CHEST := Vector2(0, -24)
const RARITIES: Array[String] = ["common", "rare", "epic", "legendary", "mythic"]

## The glows and pops, drawn over the team.
var fx := Control.new()
var sprite := ConteurSprite.new()

var _rng := Rng.new(CAST_SEED)
var _feet := Vector2.ZERO
var _targets: Array[Control] = []
var _rarity := ""
var _cooldown := FIRST_CAST_SECONDS
var _cast := -1.0  # seconds into the cast, -1 when idle
var _reached := 0
var _still := false


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	size = SPRITE_SIZE
	sprite.size = SPRITE_SIZE
	sprite.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(sprite)
	fx.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fx.set_anchors_preset(Control.PRESET_FULL_RECT)
	fx.draw.connect(_draw_fx)


## The worn gear and the chosen look (PlayerState).
func dress(equipped: Dictionary, look: String) -> void:
	sprite.set_look(look)
	sprite.set_equipped(equipped)
	_rarity = ""
	for key: Variant in equipped.values():
		if key == null:
			continue
		var rarity: String = str(key).get_slice(":", 1)
		if RARITIES.find(rarity) > RARITIES.find(_rarity):
			_rarity = rarity
	queue_redraw()


## The best rarity worn, "" without gear.
func get_rarity() -> String:
	return _rarity


func put(feet: Vector2, targets: Array[Control]) -> void:
	_feet = feet
	_targets = targets.duplicate()
	position = feet - FEET


## Casts again soon (Home just opened).
func rewind() -> void:
	_cast = -1.0
	_cooldown = FIRST_CAST_SECONDS
	sprite.position = Vector2.ZERO
	fx.queue_redraw()


## "Reduce motion": no cast, a steady glow behind them.
func set_still(still: bool) -> void:
	_still = still
	rewind()
	queue_redraw()


func is_casting() -> bool:
	return _cast >= 0.0


func step(delta: float) -> void:
	if _still or _targets.is_empty():
		return
	if _cast < 0.0:
		_cooldown -= delta
		if _cooldown <= 0.0:
			_cast = 0.0
			_reached = 0
		return
	_cast += delta
	while _reached < _targets.size() and _cast >= _arrival(_reached):
		Motion.hop(_targets[_reached])
		monster_boosted.emit(_reached)
		_reached += 1
	var end := _arrival(_targets.size() - 1) + POP_SECONDS
	sprite.position.y = -LIFT if _cast < end else 0.0
	if _cast >= end:
		_cast = -1.0
		_cooldown = _rng.int_range(CAST_EVERY.x, CAST_EVERY.y)
	fx.queue_redraw()


func _arrival(index: int) -> float:
	return RAISE_SECONDS + BOLT_GAP * index + BOLT_SECONDS


func _color() -> Color:
	if _rarity == "":
		return Color(UiPalette.TEXT, 0.5)
	return ConteurSprite.PALETTES[_rarity][2]


## Brighter and bigger in mythic.
func _radius() -> float:
	return 8.0 if _rarity == "mythic" else 5.0 if _rarity != "" else 4.0


func _draw() -> void:
	if _still:
		draw_circle(SPRITE_SIZE / 2.0, SPRITE_SIZE.x * 0.45, Color(_color(), 0.18))


func _draw_fx() -> void:
	if _cast < 0.0:
		return
	var color := _color()
	var radius := _radius()
	var from := _feet + BOOK
	if _cast < _arrival(_targets.size() - 1):
		fx.draw_circle(from, radius * 1.6, Color(color, color.a * 0.4))
		fx.draw_circle(from, radius * 0.6, color)
	for i in _targets.size():
		var to := _targets[i].position + CHEST
		var share := (_cast - RAISE_SECONDS - BOLT_GAP * i) / BOLT_SECONDS
		if share > 0.0 and share < 1.0:
			var at := from.lerp(to, share) + Vector2(0, -sin(share * PI) * BOLT_ARC)
			fx.draw_circle(at, radius * 1.8, Color(color, color.a * 0.35))
			fx.draw_circle(at, radius * 0.8, color)
		var pop := (_cast - _arrival(i)) / POP_SECONDS
		if pop >= 0.0 and pop < 1.0:
			for spark in 6:
				var at := to + Vector2.from_angle(TAU * spark / 6) * (8.0 + radius * 3.0 * pop)
				fx.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)), Color(color, color.a * (1.0 - pop)))

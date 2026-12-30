class_name FightPreview
extends Control
## The two sides of a fight to come, on the ground of the region (#1012): the team on the left, the
## enemies on the right, each on its own cell; a monster alone stands bigger. Display only.

const SIZE_TALL := 64.0
const SIZE_SHORT := 48.0
## How much bigger a monster alone on its side stands.
const ALONE := 1.75
## Across the picture: the front row, then the back row, of the left side; the right side mirrors.
const ROWS: Array[float] = [0.29, 0.12]
## Down the picture, one for each column of a grid.
const LANES: Array[float] = [0.28, 0.5, 0.72]
const GROUND_HEIGHT := 640.0
const MIN_HEIGHT := 96.0
const SHADOW := Color(0, 0, 0, 0.3)

var monster_size := SIZE_TALL:
	set(value):
		monster_size = value
		_place()

var _ground := FightBackdrop.new()
var _overlay: Control
var _units: Array[Dictionary] = []  # {portrait, side, row, col, alone}


func _init() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	clip_contents = true
	custom_minimum_size = Vector2(0, MIN_HEIGHT)
	_ground.set_reduce_motion(true)
	add_child(_ground)
	resized.connect(_place)


## `control` stays over the monsters.
func set_overlay(control: Control) -> void:
	_overlay = control
	add_child(control)


## `team` and `enemies` are C1 units (monster_id, row, col); either may be empty.
func show_sides(region: String, team: Array, enemies: Array, catalog: MonsterCatalog) -> void:
	_ground.set_place(region)
	for unit in _units:
		var old: MonsterPortrait = unit["portrait"]
		remove_child(old)
		old.queue_free()
	_units.clear()
	var sides: Array = [team, enemies]
	for side in sides.size():
		for spec: Dictionary in sides[side]:
			var portrait := MonsterPortrait.new()
			portrait.usual_colours = side == 1
			add_child(portrait)
			# A region Titan is not in the catalog: it brings its element.
			var element: String = spec["element"] if spec.has("element") \
					else catalog.get_def(spec["monster_id"]).element
			portrait.show_monster(spec["monster_id"], element, true)
			_units.append({"portrait": portrait, "side": side, "row": int(spec.get("row", 0)),
					"col": int(spec.get("col", 0)), "alone": sides[side].size() == 1})
	# The lower ones are drawn over the higher ones.
	var order := _units.duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a["col"] < b["col"])
	for unit: Dictionary in order:
		move_child(unit["portrait"], -1)
	if _overlay:
		move_child(_overlay, -1)
	_place()


## The monsters shown on a side: 0 the team, 1 the enemies.
func get_portraits(side: int) -> Array:
	return _units.filter(func(unit: Dictionary) -> bool: return unit["side"] == side).map(
			func(unit: Dictionary) -> MonsterPortrait: return unit["portrait"])


func _place() -> void:
	# The middle of the region's picture, not its sky.
	_ground.position = Vector2(0, roundf((size.y - GROUND_HEIGHT) / 2.0))
	_ground.size = Vector2(size.x, GROUND_HEIGHT)
	for unit in _units:
		var side := monster_size * (ALONE if unit["alone"] else 1.0)
		var across: float = ROWS[clampi(unit["row"], 0, ROWS.size() - 1)]
		var down: float = LANES[clampi(unit["col"], 0, LANES.size() - 1)]
		if unit["alone"]:
			across = 0.23
			down = 0.45
		if unit["side"] == 1:
			across = 1.0 - across
		var portrait: MonsterPortrait = unit["portrait"]
		portrait.custom_minimum_size = Vector2.ONE * side
		portrait.size = Vector2.ONE * side
		portrait.position = Vector2(size.x * across - side / 2.0,
				clampf(size.y * down - side / 2.0, 0.0, maxf(size.y - side, 0.0))).round()
	queue_redraw()


## The shadows go over the ground and under the monsters.
func _ready() -> void:
	var shadows := Control.new()
	shadows.mouse_filter = MOUSE_FILTER_IGNORE
	shadows.set_anchors_preset(PRESET_FULL_RECT)
	shadows.draw.connect(func() -> void:
		for unit in _units:
			var portrait: MonsterPortrait = unit["portrait"]
			var foot := portrait.position + Vector2(portrait.size.x / 2.0, portrait.size.y * 0.9)
			shadows.draw_set_transform(foot, 0.0, Vector2(1, 0.3))
			shadows.draw_circle(Vector2.ZERO, portrait.size.x * 0.33, SHADOW))
	add_child(shadows)
	move_child(shadows, _ground.get_index() + 1)
	draw.connect(shadows.queue_redraw)

class_name Motion
extends RefCounted
## The small moves that make screens feel alive (E10-12), and the "reduce motion" setting that
## stops them all. A device display setting, kept in `user://settings.cfg` like the audio ones.
## Moves only use a Control's offset transform, so they never change the layout. Nothing flashes.
## Display only.

const DEFAULT_PATH := "user://settings.cfg"
const SECTION := "display"
const KEY := "reduce_motion"
## Controls with an endless move, restarted or stopped with the setting.
const LOOP_GROUP := &"motion_loops"
const PRESS_SCALE := 0.94
const BOUNCE_SCALE := 1.05
const PRESS_SECONDS := 0.06
const PULSE_SCALE := Vector2(1.04, 1.04)
const PULSE_SECONDS := 0.7
const BREATH_SCALE := Vector2(1.0, 1.05)
const BREATH_SECONDS := 0.9
const POP_FROM := 0.85
const POP_SECONDS := 0.2
const HOP_PIXELS := 8.0
const HOP_SECONDS := 0.12
const JUMP_PIXELS := 18.0
const JUMP_SECONDS := 0.18
const LANDING_SCALE := Vector2(1.15, 0.85)
const WIGGLE_RADIANS := 0.25
const WIGGLE_SECONDS := 0.06
const SPARKS := 8
const SPARK_SIZE := Vector2(4, 4)
const SPARK_REACH := 28.0
const SPARK_SECONDS := 0.5
const FLIGHT_COINS := 5
const FLIGHT_SECONDS := 0.45

## Where the setting is read and written (tests point it elsewhere, then call `load_setting`).
static var path := DEFAULT_PATH
static var _reduced := false
static var _loaded := false


static func is_reduced() -> bool:
	if not _loaded:
		load_setting()
	return _reduced


static func load_setting() -> void:
	var config := ConfigFile.new()
	_reduced = config.load(path) == OK and bool(config.get_value(SECTION, KEY, false))
	_loaded = true


## Keeps the setting and stops or restarts the endless moves of `tree`.
static func set_reduced(on: bool, tree: SceneTree = null) -> void:
	_reduced = on
	_loaded = true
	var config := ConfigFile.new()
	config.load(path)
	config.set_value(SECTION, KEY, on)
	if config.save(path) != OK:
		push_warning("motion: cannot save the setting")
	if tree:
		for node in tree.get_nodes_in_group(LOOP_GROUP):
			_loop(node)


## An endless gentle swell, for the button of the next action.
static func pulse(control: Control) -> void:
	_start_loop(control, PULSE_SCALE, PULSE_SECONDS, Vector2(0.5, 0.5))


## An endless breath, feet still.
static func breathe(control: Control) -> void:
	_start_loop(control, BREATH_SCALE, BREATH_SECONDS, Vector2(0.5, 1.0))


static func stop_loop(control: Control) -> void:
	if not control.has_meta(&"motion_loop"):
		return
	control.remove_meta(&"motion_loop")
	control.remove_from_group(LOOP_GROUP)
	rest(control)


## Squashed while held.
static func press(control: Control) -> void:
	var tween := _restart(control)
	if tween:
		tween.tween_property(control, "offset_transform_scale", Vector2.ONE * PRESS_SCALE,
				PRESS_SECONDS)


## The release bounce; an endless move then goes on.
static func release(control: Control) -> void:
	var tween := _restart(control)
	if tween:
		tween.tween_property(control, "offset_transform_scale", Vector2.ONE * BOUNCE_SCALE,
				PRESS_SECONDS)
		tween.tween_property(control, "offset_transform_scale", Vector2.ONE, PRESS_SECONDS)
		tween.tween_callback(_loop.bind(control))


## A panel growing in with a small overshoot.
static func pop_in(control: Control) -> void:
	var tween := _restart(control)
	if tween:
		control.offset_transform_scale = Vector2.ONE * POP_FROM
		tween.tween_property(control, "offset_transform_scale", Vector2.ONE, POP_SECONDS) \
				.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## A small happy jump.
static func hop(control: Control) -> void:
	var tween := _restart(control)
	if tween:
		tween.tween_property(control, "offset_transform_position", Vector2(0, -HOP_PIXELS),
				HOP_SECONDS).set_ease(Tween.EASE_OUT)
		tween.tween_property(control, "offset_transform_position", Vector2.ZERO, HOP_SECONDS) \
				.set_ease(Tween.EASE_IN)
		tween.tween_callback(_loop.bind(control))


## A real jump: up, back down, a squash on landing.
static func jump(control: Control) -> void:
	var tween := _restart(control)
	if tween:
		tween.tween_property(control, "offset_transform_position", Vector2(0, -JUMP_PIXELS),
				JUMP_SECONDS).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tween.tween_property(control, "offset_transform_position", Vector2.ZERO, JUMP_SECONDS) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_property(control, "offset_transform_scale", LANDING_SCALE, PRESS_SECONDS)
		tween.tween_property(control, "offset_transform_scale", Vector2.ONE, PRESS_SECONDS)
		tween.tween_callback(_loop.bind(control))


static func wiggle(control: Control) -> void:
	var tween := _restart(control)
	if tween:
		for angle: float in [-WIGGLE_RADIANS, WIGGLE_RADIANS, -WIGGLE_RADIANS / 2.0, 0.0]:
			tween.tween_property(control, "offset_transform_rotation", angle, WIGGLE_SECONDS)


## A few gold specks leaving the middle of `over`, then gone.
static func sparkle(over: Control) -> void:
	if is_reduced() or not over.is_inside_tree():
		return
	var middle := over.get_global_rect().get_center()
	for i in SPARKS:
		var spark := ColorRect.new()
		spark.color = UiPalette.GOLD
		spark.size = SPARK_SIZE
		spark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		spark.top_level = true
		over.add_child(spark, false, Node.INTERNAL_MODE_BACK)
		spark.global_position = middle
		var tween := spark.create_tween().set_parallel()
		tween.tween_property(spark, "global_position",
				middle + Vector2.from_angle(TAU * i / SPARKS) * SPARK_REACH, SPARK_SECONDS) \
				.set_ease(Tween.EASE_OUT)
		tween.tween_property(spark, "modulate:a", 0.0, SPARK_SECONDS)
		tween.chain().tween_callback(spark.queue_free)


## Copies of `icon` flying from `from` (global) into `target`.
static func fly(icon: Texture2D, from: Vector2, target: Control) -> void:
	if is_reduced() or not target.is_inside_tree():
		return
	var to := target.get_global_rect().get_center()
	for i in FLIGHT_COINS:
		var coin := TextureRect.new()
		coin.texture = icon
		coin.mouse_filter = Control.MOUSE_FILTER_IGNORE
		coin.top_level = true
		target.add_child(coin, false, Node.INTERNAL_MODE_BACK)
		coin.global_position = from + Vector2((i - (FLIGHT_COINS - 1) / 2.0) * 16.0, 0)
		var tween := coin.create_tween()
		tween.tween_interval(i * 0.04)
		tween.tween_property(coin, "global_position", to, FLIGHT_SECONDS) \
				.set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tween.tween_callback(coin.queue_free)


## Back to a still control.
static func rest(control: Control) -> void:
	var tween: Variant = control.get_meta(&"motion_tween") if control.has_meta(&"motion_tween") else null
	if tween is Tween:
		tween.kill()
	control.offset_transform_position = Vector2.ZERO
	control.offset_transform_scale = Vector2.ONE
	control.offset_transform_rotation = 0.0


## A fresh tween on `control` at rest, null when nothing may move.
static func _restart(control: Control) -> Tween:
	control.offset_transform_enabled = true
	if not control.has_meta(&"motion_loop"):
		control.offset_transform_pivot_ratio = Vector2(0.5, 0.5)
	rest(control)
	if is_reduced() or not control.is_inside_tree():
		return null
	var tween := control.create_tween()
	control.set_meta(&"motion_tween", tween)
	return tween


static func _start_loop(control: Control, peak: Vector2, seconds: float, pivot: Vector2) -> void:
	control.set_meta(&"motion_loop", [peak, seconds])
	control.add_to_group(LOOP_GROUP)
	control.offset_transform_enabled = true
	control.offset_transform_pivot_ratio = pivot
	_loop(control)


## Runs the endless move of `control`, if it has one and motion is allowed.
static func _loop(control: Control) -> void:
	if not control.has_meta(&"motion_loop"):
		return
	var tween := _restart(control)
	if tween:
		var move: Array = control.get_meta(&"motion_loop")
		tween.set_loops()
		tween.tween_property(control, "offset_transform_scale", move[0], move[1]) \
				.set_trans(Tween.TRANS_SINE)
		tween.tween_property(control, "offset_transform_scale", Vector2.ONE, move[1]) \
				.set_trans(Tween.TRANS_SINE)

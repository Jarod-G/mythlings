class_name Toast
extends PanelContainer
## A short message over the bottom of the screen (E11-5): something saved, an error, a reward.
## It fades in, stays a moment and goes by itself; a new one replaces the one shown. It never
## takes a touch, except one given a `on_tap` action (a tap runs it and removes the toast). Display only.

const KINDS: Array[String] = ["saved", "error", "reward"]
const COLORS := {"saved": UiPalette.CONFIRM, "error": UiPalette.DANGER, "reward": UiPalette.GOLD}
## Seconds on screen, fades included.
const DURATION := 1.8
const FADE := 0.2
## Above the navigation bar.
const BOTTOM := 96.0
const WIDTH := 240.0
const GROUP := &"toast"

## True while something must not be covered: the toasts wait, then play one at a time.
static var _held := false

var kind := "saved"
var _tween: Tween
var _label := Label.new()
var _on_tap := Callable()
## Kept back by a hold: it is not replaced, it plays in its turn.
var _waiting := false


## Shows `text` over `host` (the root screen), removing the toast already there (those kept back by a
## hold stay, and this one waits behind them). A tap on it runs `on_tap`.
static func show_on(host: Control, text: String, toast_kind := "saved",
		on_tap := Callable()) -> Toast:
	var queued := _held
	for old: Toast in host.get_tree().get_nodes_in_group(GROUP):
		if old._waiting:
			queued = true
			continue
		old.remove_from_group(GROUP)
		old.queue_free()
	var toast := Toast.new()
	toast._waiting = queued
	toast.kind = toast_kind if toast_kind in KINDS else "saved"
	toast._label.text = text
	toast._on_tap = on_tap
	if on_tap.is_valid():
		toast.mouse_filter = MOUSE_FILTER_STOP
	host.add_child(toast)
	return toast


## The screen `node` sits in: its highest Control ancestor.
static func hold(tree: SceneTree) -> void:
	_held = true
	for toast: Toast in tree.get_nodes_in_group(GROUP):
		toast._waiting = true
		toast.hide()
		if toast._tween:
			toast._tween.kill()


static func release(tree: SceneTree) -> void:
	_held = false
	_play_next(tree)


## The oldest one kept back, unless one is already playing; the next follows it.
static func _play_next(tree: SceneTree) -> void:
	if _held or tree == null:
		return
	var waiting: Array = tree.get_nodes_in_group(GROUP)
	if waiting.is_empty() or waiting.any(func(toast: Toast) -> bool: return not toast._waiting):
		return
	var toast: Toast = waiting[0]
	toast._waiting = false
	toast.tree_exited.connect(func() -> void: Toast._play_next.call_deferred(tree))
	toast._play()


static func host_of(node: Node) -> Control:
	var host: Control = node as Control
	while host.get_parent() is Control:
		host = host.get_parent()
	return host


func _init() -> void:
	add_to_group(GROUP)
	mouse_filter = MOUSE_FILTER_IGNORE
	z_index = 10
	_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_label)


func _ready() -> void:
	theme_type_variation = &"Card"
	_label.add_theme_color_override("font_color", COLORS[kind].lightened(0.35))
	custom_minimum_size.x = WIDTH
	grow_horizontal = GROW_DIRECTION_BOTH
	grow_vertical = GROW_DIRECTION_BEGIN
	set_anchors_and_offsets_preset(PRESET_CENTER_BOTTOM, PRESET_MODE_MINSIZE, int(BOTTOM))
	move_to_front()
	if _waiting:
		hide()
		return
	_play()


func _play() -> void:
	show()
	modulate.a = 0.0
	_tween = create_tween()
	var fade := 0.0 if Motion.is_reduced() else FADE
	_tween.tween_property(self, "modulate:a", 1.0, fade)
	_tween.tween_interval(DURATION - 2.0 * FADE)
	_tween.tween_property(self, "modulate:a", 0.0, fade)
	_tween.tween_callback(queue_free)


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if _on_tap.is_valid() and click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		remove_from_group(GROUP)
		queue_free()
		_on_tap.call()


func get_text() -> String:
	return _label.text

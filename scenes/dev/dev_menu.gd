class_name DevMenu
extends Control
## TEMPORARY dev menu on the home screen, until the real flow exists (E7-1, #19): one button per
## demo scene, so the demos can be tried from the APK on a phone. A demo opens over the home
## screen; the back button, Android back or Esc closes it. Delete this folder with #19.

## String key -> demo scene. A scene that does not exist yet gets no button.
const DEMOS := {
	"ui.dev.combat": "res://scenes/combat/replay_demo.tscn",
	"ui.dev.placement": "res://scenes/placement/placement_demo.tscn",
	"ui.dev.fight": "res://scenes/fight/fight_demo.tscn",
	"ui.dev.style_guide": "res://scenes/style_guide/style_guide.tscn",
}
const BUTTON_SIZE := Vector2(240, 48)
const GAP := 8

var _list := VBoxContainer.new()
var _buttons := {}  # string key -> Button
var _overlay: Control
var _demo: Node


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	theme = load("res://ui/themes/main_theme.tres")
	_list.add_theme_constant_override("separation", GAP)
	add_child(_list)
	_list.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, 32)
	_list.grow_horizontal = Control.GROW_DIRECTION_BOTH
	for key: String in DEMOS:
		if not ResourceLoader.exists(DEMOS[key]):
			continue
		var button := Button.new()
		button.text = tr(key)
		button.custom_minimum_size = BUTTON_SIZE
		button.pressed.connect(open.bind(key))
		_list.add_child(button)
		_buttons[key] = button
	AudioDirector.of(self).attach_buttons(self)


func get_demo_button(key: String) -> Button:
	return _buttons.get(key)


## The demo scene currently open, or null.
func get_demo() -> Node:
	return _demo


func get_back_button() -> Button:
	return _overlay.get_node("Back") if _overlay else null


func open(key: String) -> void:
	if _overlay or not _buttons.has(key):
		return
	_overlay = Control.new()
	add_child(_overlay)
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var backdrop := ColorRect.new()  # opaque, and keeps touches away from the home screen
	backdrop.color = UiPalette.BACKGROUND
	_overlay.add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_demo = (load(DEMOS[key]) as PackedScene).instantiate()
	_overlay.add_child(_demo)
	var back := Button.new()
	back.name = "Back"
	back.text = tr("ui.dev.back")
	back.custom_minimum_size = Vector2(96, 48)
	_overlay.add_child(back)
	back.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP, Control.PRESET_MODE_MINSIZE, GAP)
	back.grow_horizontal = Control.GROW_DIRECTION_BOTH
	back.pressed.connect(close)
	AudioDirector.of(self).attach_buttons(back)
	_list.hide()
	# While a demo is open, Android back closes it instead of quitting the app.
	get_tree().quit_on_go_back = false


func close() -> void:
	if not _overlay:
		return
	remove_child(_overlay)
	_overlay.queue_free()
	_overlay = null
	_demo = null
	_list.show()
	get_tree().quit_on_go_back = true
	AudioDirector.of(self).play_music(&"menu")


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and _overlay:
		# Deferred: `quit_on_go_back` must stay false until this notification has been handled.
		close.call_deferred()


func _unhandled_input(event: InputEvent) -> void:
	if _overlay and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		close()

class_name ModeCard
extends PanelContainer
## One game mode on the home screen: its name, then either that it is coming or why it is locked.
## A locked card says so in words and is dimmed; an open one emits `tapped`. Display only: the caller
## decides the state.

signal tapped

const LOCKED_ALPHA := 0.8
const MIN_SIZE := Vector2(0, 88)

var _name := Label.new()
var _status := Label.new()
var _locked := false


func _init() -> void:
	custom_minimum_size = MIN_SIZE
	size_flags_horizontal = SIZE_EXPAND_FILL
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	# Taps reach the card.
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(box)
	for label: Label in [_name, _status]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(label)
	_status.theme_type_variation = &"SmallLabel"


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.button_index == MOUSE_BUTTON_LEFT and not click.pressed and not _locked \
			and Rect2(Vector2.ZERO, size).has_point(click.position):
		tapped.emit()


func show_mode(title: String, status: String, locked: bool) -> void:
	_name.text = title
	_status.text = status
	_locked = locked
	modulate.a = LOCKED_ALPHA if locked else 1.0


func get_title() -> String:
	return _name.text


func get_status() -> String:
	return _status.text


func is_locked() -> bool:
	return _locked

class_name ProgressionPanel
extends PanelContainer
## Base of the monster progression screens (E7-4, E7-6): one owned monster, actions confirmed by a
## long press and run by the core on its `PlayerState`. Whether an action is possible is asked to
## the core on a copy of the state, so that no rule lives here.

## The state changed through this panel.
signal upgraded

## Current Unix time in seconds, given by the owner (the state records when it changed).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## No standing hint: on the sheet the hold shows by itself (the button fills).
var quiet := false

var _definition: MonsterDef
var _show: ProgressionShow
var _state: PlayerState

@onready var _name: Label = %Name
@onready var _message: Label = %Message
@onready var _back_button: Button = %BackButton


func _ready() -> void:
	_back_button.text = tr("ui.monster.back")
	_back_button.pressed.connect(hide)


## Shows the panel for a monster `state` owns.
func show_monster(definition: MonsterDef, state: PlayerState) -> void:
	_definition = definition
	_state = state
	_name.text = tr("monster.%s.name" % definition.id)
	_message.text = "" if quiet else tr("ui.monster.hold")
	_reset()
	_refresh()
	show()


func get_message_text() -> String:
	return _message.text


func get_back_button() -> Button:
	return _back_button


## Selections to set when the panel opens.
func _reset() -> void:
	pass


## Redraws from the state.
func _refresh() -> void:
	pass


## A button that confirms by long press: a short tap only says so.
func _hold_to_confirm(button: LongPressButton, action: Callable) -> void:
	button.long_pressed.connect(func() -> void:
		if not button.disabled:
			action.call())
	button.tapped.connect(func() -> void: _message.text = tr("ui.monster.hold"))


## After a core action that returned `errors`.
## The shows of forging and awakening (E10-68), created on first use over the whole screen.
func progression_show() -> ProgressionShow:
	if _show == null:
		_show = ProgressionShow.new()
		add_child(_show)
	return _show


func _apply(errors: PackedStringArray) -> void:
	if errors.is_empty():
		_message.text = tr("ui.monster.done")
		_refresh()
		upgraded.emit()
	else:
		push_warning("monster: %s" % "; ".join(errors))


## A throwaway state, to ask the core whether an action would be accepted.
func _copy() -> PlayerState:
	return PlayerState.from_dict(_state.to_dict())


## "Essences <element> : <owned> / <cost>"
func _essence_line(cost: int) -> String:
	var have := _state.get_essence(_definition.element)
	return CostLabel.danger("{element:%s}{essences} %s / %s" % [_definition.element,
			NumberFormat.compact(have), NumberFormat.compact(cost)], have < cost)


## Shows `index` as the pressed one of a row of choices.
static func mark_choice(buttons: Array[Button], index: int) -> void:
	for i in buttons.size():
		buttons[i].set_pressed_no_signal(i == index)


## A row of toggle buttons, one pressed; `chosen` is called with the index.
static func make_choices(box: HBoxContainer, texts: Array, chosen: Callable) -> Array[Button]:
	var group := ButtonGroup.new()
	var buttons: Array[Button] = []
	for i in texts.size():
		var button := Button.new()
		button.text = texts[i]
		button.toggle_mode = true
		button.button_group = group
		button.custom_minimum_size = Vector2(48, 48)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.theme_type_variation = &"NavButton"
		button.pressed.connect(chosen.bind(i))
		box.add_child(button)
		buttons.append(button)
	return buttons

class_name ResultScreen
extends Control
## Fight result (E2-4): victory, defeat or time up, read from the C1 `end` event, a single main
## "Replay" button, bottom center, and a secondary "Home" button above it (E7-1). Display only;
## rewards come in M2.

signal replay_requested
signal home_requested

@onready var _outcome_label: Label = %OutcomeLabel
@onready var _replay_button: Button = %ReplayButton
@onready var _home_button: Button = %HomeButton


func _ready() -> void:
	_replay_button.text = tr("ui.result.replay")
	_replay_button.pressed.connect(func() -> void: replay_requested.emit())
	_home_button.text = tr("ui.result.home")
	_home_button.pressed.connect(func() -> void: home_requested.emit())


## Shows the outcome of `end_event`, the last event of a C1 log.
func show_result(end_event: Dictionary) -> void:
	_outcome_label.text = tr(CombatReplay.RESULT_KEYS.get(end_event.get("winner", ""), ""))
	show()


func get_outcome_text() -> String:
	return _outcome_label.text


func get_replay_button() -> Button:
	return _replay_button


func get_home_button() -> Button:
	return _home_button

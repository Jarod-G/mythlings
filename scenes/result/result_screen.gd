class_name ResultScreen
extends Control
## Fight result (E2-4): victory, defeat or time up, read from the C1 `end` event, and a single
## main "Replay" button, bottom center. Display only; rewards come in M2.

signal replay_requested

@onready var _outcome_label: Label = %OutcomeLabel
@onready var _replay_button: Button = %ReplayButton


func _ready() -> void:
	_replay_button.text = tr("ui.result.replay")
	_replay_button.pressed.connect(func() -> void: replay_requested.emit())


## Shows the outcome of `end_event`, the last event of a C1 log.
func show_result(end_event: Dictionary) -> void:
	_outcome_label.text = tr(CombatReplay.RESULT_KEYS.get(end_event.get("winner", ""), ""))
	show()


func get_outcome_text() -> String:
	return _outcome_label.text


func get_replay_button() -> Button:
	return _replay_button

class_name ResultScreen
extends Control
## Fight result (E2-4): victory, defeat or time up, read from the C1 `end` event, the main "Edit
## team" button (E2-6), bottom center, and above it the secondary "Replay" and "Home" buttons.
## Display only; rewards come in M2.

signal replay_requested
signal home_requested
signal edit_team_requested

@onready var _outcome_label: Label = %OutcomeLabel
@onready var _replay_button: Button = %ReplayButton
@onready var _home_button: Button = %HomeButton
@onready var _edit_team_button: Button = %EditTeamButton


func _ready() -> void:
	_replay_button.text = tr("ui.result.replay")
	_replay_button.pressed.connect(func() -> void: replay_requested.emit())
	_home_button.text = tr("ui.result.home")
	_home_button.pressed.connect(func() -> void: home_requested.emit())
	_edit_team_button.text = tr("ui.result.edit_team")
	_edit_team_button.pressed.connect(func() -> void: edit_team_requested.emit())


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


func get_edit_team_button() -> Button:
	return _edit_team_button

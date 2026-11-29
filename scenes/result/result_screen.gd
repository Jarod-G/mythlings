class_name ResultScreen
extends Control
## Fight result (E2-4): victory, defeat or time up, read from the C1 `end` event, the main "Edit
## team" button (E2-6), bottom center, and above it the secondary "Replay" and "Home" buttons.
## Display only; rewards come in M2.

signal replay_requested
signal home_requested
signal edit_team_requested
## The player asked for the next campaign level.
signal next_requested

@onready var _outcome_label: Label = %OutcomeLabel
@onready var _replay_button: Button = %ReplayButton
@onready var _home_button: Button = %HomeButton
@onready var _edit_team_button: Button = %EditTeamButton
@onready var _next_button: Button = %NextButton


func _ready() -> void:
	_replay_button.text = tr("ui.result.replay")
	_replay_button.pressed.connect(func() -> void: replay_requested.emit())
	_home_button.text = tr("ui.result.home")
	_home_button.pressed.connect(func() -> void: home_requested.emit())
	_edit_team_button.text = tr("ui.result.edit_team")
	_edit_team_button.pressed.connect(func() -> void: edit_team_requested.emit())
	_next_button.pressed.connect(func() -> void: next_requested.emit())


## For a won campaign level (E5-10): "home" becomes the map, and `next_label`, unless empty, is the
## main button to the next level, the team edit then being secondary.
func offer_campaign(next_label: String) -> void:
	_home_button.text = tr("ui.result.map")
	_next_button.visible = next_label != ""
	_next_button.text = next_label
	if _next_button.visible:
		_edit_team_button.theme_type_variation = &""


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


func get_next_button() -> Button:
	return _next_button


func get_edit_team_button() -> Button:
	return _edit_team_button

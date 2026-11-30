class_name ResultScreen
extends Control
## Fight result (E2-4): victory, defeat or time up, read from the C1 `end` event, the main "Edit
## team" button (E2-6), bottom center, and above it the secondary "Replay" and "Home" buttons.
## Between the outcome and the buttons, the gains of the fight (E5-11) or a hint after a defeat.
## Display only.

signal replay_requested
signal home_requested
signal edit_team_requested
## The player asked for the next campaign level or Well floor.
signal next_requested

@onready var _outcome_label: Label = %OutcomeLabel
@onready var _replay_button: Button = %ReplayButton
@onready var _home_button: Button = %HomeButton
@onready var _edit_team_button: Button = %EditTeamButton
@onready var _next_button: Button = %NextButton
@onready var _gains: VBoxContainer = %Gains
@onready var _hint: Label = %Hint

var _rewards := RewardList.new()
var _guide_slot := Control.new()
## A defeat in a mode with rewards shows the hint.
var _has_rewards := false


func _ready() -> void:
	_gains.add_child(_rewards)
	_home_button.add_sibling(_guide_slot)
	_guide_slot.get_parent().move_child(_guide_slot, _home_button.get_index())
	_hint.text = tr("ui.reward.defeat_hint")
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
	_offer_next(next_label)


## For a cleared Well floor (E5-14): "home" leads back to the Well, and `next_label`, unless empty,
## is the main button to the next floor. The team edit is not offered.
func offer_well(next_label: String) -> void:
	_home_button.text = tr("ui.result.back")
	_edit_team_button.hide()
	_offer_next(next_label)


func _offer_next(next_label: String) -> void:
	_next_button.visible = next_label != ""
	_next_button.text = next_label
	if _next_button.visible:
		_edit_team_button.theme_type_variation = &""


## Shows the outcome of `end_event`, the last event of a C1 log.
func show_result(end_event: Dictionary) -> void:
	_outcome_label.text = tr(CombatReplay.RESULT_KEYS.get(end_event.get("winner", ""), ""))
	if not visible:
		_hint.visible = _has_rewards and _rewards.get_child_count() == 0 \
				and end_event.get("winner", "") == "enemy"
		show()
		_rewards.play()


func get_outcome_text() -> String:
	return _outcome_label.text


func get_replay_button() -> Button:
	return _replay_button


func get_home_button() -> Button:
	return _home_button


## The gains of this fight (`RewardSummary` entries), shown with the result; `speed` is the
## replay speed they follow.
func set_rewards(entries: Array) -> void:
	_has_rewards = true
	_rewards.show_entries(entries)


func set_reward_speed(speed: float) -> void:
	_rewards.speed = speed


func get_rewards() -> RewardList:
	return _rewards


## Empty room above the buttons, for the bubble of the tutorial (it gives it its height).
func get_guide_slot() -> Control:
	return _guide_slot


func get_hint_text() -> String:
	return _hint.text if _hint.visible else ""


func get_next_button() -> Button:
	return _next_button


func get_edit_team_button() -> Button:
	return _edit_team_button

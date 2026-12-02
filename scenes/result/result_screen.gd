class_name ResultScreen
extends Control
## Fight result (E2-4, E10-17): the outcome, read from the C1 `end` event, on a ribbon; the gains
## of the fight (E5-11) or a tip after a defeat; one main button, bottom center (the next level or
## floor when one is offered, else "Continue", which leaves), over the secondary icon buttons:
## replay, team, map or Well beside a next step, and always home. Display only.

signal replay_requested
## The player leaves the result: "Continue", or the map / Well button.
signal leave_requested
## The player goes straight home (E10-26).
signal home_requested
signal edit_team_requested
## The player asked for the next campaign level or Well floor.
signal next_requested

@onready var _replay_button: Button = %ReplayButton
@onready var _leave_button: Button = %LeaveButton
@onready var _home_button: Button = %HomeButton
@onready var _edit_team_button: Button = %EditTeamButton
@onready var _next_button: Button = %NextButton
@onready var _continue_button: Button = %ContinueButton
@onready var _gains: VBoxContainer = %Gains
@onready var _hint: Label = %Hint

var _banner := ResultBanner.new()
var _rewards := RewardList.new()
var _guide_slot := Control.new()
## A defeat in a mode with rewards shows the hint.
var _has_rewards := false


func _ready() -> void:
	var layout: Control = %Scroll.get_parent()
	layout.add_child(_banner)
	layout.move_child(_banner, 0)
	_gains.add_child(_rewards)
	%Scroll.add_sibling(_guide_slot)
	_hint.text = tr("ui.reward.defeat_hint")
	_set_button(_replay_button, "ui.result.replay", "result_replay")
	_set_button(_home_button, "ui.result.home", "nav_home")
	_set_button(_edit_team_button, "ui.result.edit_team", "nav_team")
	_continue_button.text = tr("ui.result.continue")
	_replay_button.pressed.connect(func() -> void: replay_requested.emit())
	_leave_button.pressed.connect(func() -> void: leave_requested.emit())
	_home_button.pressed.connect(func() -> void: home_requested.emit())
	_continue_button.pressed.connect(func() -> void: leave_requested.emit())
	_edit_team_button.pressed.connect(func() -> void: edit_team_requested.emit())
	_next_button.pressed.connect(func() -> void: next_requested.emit())
	_offer_next("")


## For a won campaign level (E5-10): leaving leads to the map, and `next_label`, unless empty, is
## the main button to the next level.
func offer_campaign(next_label: String) -> void:
	_set_button(_leave_button, "ui.result.map", "mode_campaign")
	_offer_next(next_label)


## For a cleared Well floor (E5-14): leaving leads back to the Well, and `next_label`, unless empty,
## is the main button to the next floor. The team edit is not offered.
func offer_well(next_label: String) -> void:
	_set_button(_leave_button, "ui.result.back", "mode_well")
	_edit_team_button.hide()
	_offer_next(next_label)


## Without a next step, "Continue" does what the map or Well button would: only one of them shows.
func _offer_next(next_label: String) -> void:
	_next_button.text = next_label
	Motion.pulse(_next_button)
	_next_button.visible = next_label != ""
	_continue_button.visible = not _next_button.visible
	_leave_button.visible = _next_button.visible


## Shows the outcome of `end_event`, the last event of a C1 log.
func show_result(end_event: Dictionary) -> void:
	var winner: String = end_event.get("winner", "")
	_banner.show_outcome(tr(CombatReplay.RESULT_KEYS.get(winner, "")), winner == "player")
	if not visible:
		_hint.visible = _has_rewards and _rewards.get_texts().is_empty() and winner == "enemy"
		show()
		_banner.pop()
		_rewards.play()


func get_outcome_text() -> String:
	return _banner.get_text()


func get_banner() -> ResultBanner:
	return _banner


func get_replay_button() -> Button:
	return _replay_button


## The map or Well button, shown beside a next step.
func get_leave_button() -> Button:
	return _leave_button


## Always there: straight home.
func get_home_button() -> Button:
	return _home_button


## The main button when there is no next step.
func get_continue_button() -> Button:
	return _continue_button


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


func _set_button(button: Button, key: String, icon_id: String) -> void:
	button.text = tr(key)
	button.icon = UiIcons.texture(icon_id, 16)

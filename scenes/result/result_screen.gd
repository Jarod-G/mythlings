class_name ResultScreen
extends Control
## Fight result (E2-4, E10-17): the outcome, read from the C1 `end` event, on a ribbon; the gains
## of the fight (E5-11) or a tip after a defeat; one main button, bottom center (the next level or
## floor when one is offered, else "Continue", which leaves), over the secondary icon buttons:
## replay, team, map or Well beside a next step, and always home. "Bilan", beside the ribbon, says
## who did what. Display only.

signal replay_requested
## The player leaves the result: "Continue", or the map / Well button.
signal leave_requested
## The player goes straight home (E10-26).
signal home_requested
signal edit_team_requested
## The player asked for the next campaign level or Well floor.
signal next_requested
## The player fights the lost level again.
signal retry_requested
## The player follows a tip of the defeat (a `DefeatTips` entry).
signal tip_requested(tip: Dictionary)
## The countdown of the auto mode ran out: the same level again.
signal auto_continue
## The player stopped the auto mode.
signal auto_stopped
## The player asked for the battery saver.
signal veille_requested

const AUTO_SECONDS := 3
## The "Bilan" button, beside the ribbon.
const SUMMARY_WIDTH := 56.0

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
var _goal := Label.new()
var _reveal := CaptureReveal.new()
## The capture entries of this fight, revealed one by one before the summary.
var _captures: Array = []
## True once this fight's reveal played: "Revoir" does not play it again.
var _revealed := false
var _auto_box := VBoxContainer.new()
var _auto_count := Label.new()
var _auto_next := Label.new()
var _auto_stop := Button.new()
var _veille_button := Button.new()
var _auto_timer := Timer.new()
var _auto_left := 0
## The countdown starts once the result shows, after the replay.
var _auto_going := false
## A defeat in a mode with rewards shows the hint.
var _has_rewards := false
var _defeat_box := VBoxContainer.new()
var _retry_button := Button.new()
var _summary_button := Button.new()
## Built at its first opening.
var _summary_panel: SummaryPanel
## {summary, share, elements} of this fight, {} without one.
var _summary := {}


func _ready() -> void:
	var layout: Control = %Scroll.get_parent()
	layout.add_child(_banner)
	layout.move_child(_banner, 0)
	_gains.add_child(_rewards)
	%Scroll.add_sibling(_guide_slot)
	_goal.theme_type_variation = &"SmallLabel"
	_goal.add_theme_color_override("font_color", UiPalette.GOLD)
	_goal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_goal.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_goal.hide()
	%Scroll.add_sibling(_goal)
	_hint.text = tr("ui.reward.defeat_hint")
	_defeat_box.add_theme_constant_override("separation", 8)
	_defeat_box.hide()
	_gains.add_child(_defeat_box)
	_set_button(_replay_button, "ui.result.replay", "result_replay")
	_set_button(_home_button, "ui.result.home", "nav_home")
	_set_button(_edit_team_button, "ui.result.edit_team", "nav_team")
	_continue_button.text = tr("ui.result.continue")
	_replay_button.pressed.connect(func() -> void:
		# A rewatch is not cut by the next fight; the countdown starts again with the result.
		_auto_timer.stop()
		replay_requested.emit())
	_leave_button.pressed.connect(func() -> void: leave_requested.emit())
	_home_button.pressed.connect(func() -> void: home_requested.emit())
	_continue_button.pressed.connect(func() -> void: leave_requested.emit())
	_edit_team_button.pressed.connect(func() -> void: edit_team_requested.emit())
	_next_button.pressed.connect(func() -> void: next_requested.emit())
	_offer_next("")
	_build_auto(layout)
	_build_summary()
	add_child(_reveal)
	_reveal.finished.connect(_on_reveal_finished)


## Who did what in this fight (a `FightSummary`); `share` shows the part of the total damage.
func set_summary(summary: Dictionary, share: bool, elements: Dictionary) -> void:
	_summary = {"summary": summary, "share": share, "elements": elements}
	_summary_button.show()
	_banner.inset = SUMMARY_WIDTH + 4.0
	if _summary_panel:
		_summary_panel.hide()


func get_summary_button() -> Button:
	return _summary_button


func get_summary_panel() -> SummaryPanel:
	return _summary_panel


## Top right, beside the ribbon: the screen has no free row left.
func _build_summary() -> void:
	_summary_button.text = tr("ui.summary.title")
	_summary_button.theme_type_variation = &"GhostButton"
	_summary_button.add_theme_font_size_override("font_size", UiThemeBuilder.FONT_SIZE_SMALL)
	_summary_button.set_anchors_preset(PRESET_TOP_RIGHT)
	_summary_button.offset_left = -16.0 - SUMMARY_WIDTH
	_summary_button.offset_right = -16.0
	_summary_button.offset_top = 16.0 + ResultBanner.BAND_TOP
	_summary_button.offset_bottom = _summary_button.offset_top + ResultBanner.BAND_HEIGHT
	_summary_button.hide()
	_summary_button.pressed.connect(open_summary)
	add_child(_summary_button)


func open_summary() -> void:
	if _summary_panel == null:
		_summary_panel = SummaryPanel.new()
		_summary_panel.closed.connect(func() -> void:
			if _auto_going:
				_auto_timer.start())
		add_child(_summary_panel)
	# Reading is not cut by the next fight of the auto mode.
	_auto_timer.stop()
	_summary_panel.open(_summary["summary"], _summary["share"], _summary["elements"])


## For a lost campaign level: {line (level, zone, time), team, recommended (powers), tips: [a
## `DefeatTips` entry with "text" and "icon" (a `UiIcons` id)]}. The team edit becomes the main
## button, over "Rejouer", "Revoir" and home.
func set_defeat(info: Dictionary) -> void:
	_defeat_box.show()
	_defeat_box.add_child(_centered(info["line"]))
	_defeat_box.add_child(_power_card(info["team"], info["recommended"]))
	if not info["tips"].is_empty():
		var title := _centered(tr("ui.defeat.tips"))
		title.add_theme_color_override("font_color", UiPalette.GOLD)
		_defeat_box.add_child(title)
		for tip: Dictionary in info["tips"]:
			_defeat_box.add_child(_tip_row(tip))
	_continue_button.hide()
	_edit_team_button.get_parent().remove_child(_edit_team_button)
	_continue_button.add_sibling(_edit_team_button)
	_edit_team_button.theme_type_variation = &"PrimaryButton"
	_edit_team_button.custom_minimum_size = _continue_button.custom_minimum_size
	_edit_team_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	_edit_team_button.remove_theme_font_size_override("font_size")
	_edit_team_button.text = tr("ui.result.edit_team_long")
	_set_button(_retry_button, "ui.result.again", "result_replay")
	_retry_button.theme_type_variation = &"GhostButton"
	_retry_button.custom_minimum_size = _home_button.custom_minimum_size
	_retry_button.size_flags_horizontal = SIZE_EXPAND_FILL
	for button: Button in [_retry_button, _replay_button, _home_button]:
		button.add_theme_font_size_override("font_size", UiThemeBuilder.FONT_SIZE_SMALL)
	_retry_button.pressed.connect(func() -> void: retry_requested.emit())
	_replay_button.add_sibling(_retry_button)
	_replay_button.get_parent().move_child(_retry_button, 0)


func get_retry_button() -> Button:
	return _retry_button


## The texts of the defeat summary, top to bottom; empty without one.
func get_defeat_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for label: Label in _defeat_box.find_children("*", "Label", true, false):
		texts.append(label.text)
	return texts


func get_tip_buttons() -> Array:
	return _defeat_box.find_children("*", "Button", true, false)


func _centered(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _power_card(team: int, recommended: int) -> Control:
	var card := PanelContainer.new()
	var box := VBoxContainer.new()
	card.add_child(box)
	box.add_child(_centered(tr("ui.defeat.team_power") % NumberFormat.compact(team)))
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = maxi(recommended, 1)
	bar.value = mini(team, recommended)
	box.add_child(bar)
	box.add_child(_centered(tr("ui.defeat.recommended") % NumberFormat.compact(recommended)))
	return card


func _tip_row(tip: Dictionary) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(tip["icon"])
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	row.add_child(icon)
	var text := _centered(tip["text"])
	text.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	text.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(text)
	var button := Button.new()
	button.text = tr("ui.defeat.go")
	button.custom_minimum_size = Vector2(72, 48)
	button.pressed.connect(func() -> void: tip_requested.emit(tip))
	row.add_child(button)
	return row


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


## For a Titan or Echo attempt (#680): "Continue" goes back to the Events and `retry_label`, unless
## empty (no attempt left), is the main button to another attempt, where the team can be changed.
func offer_boss(retry_label: String) -> void:
	_set_button(_leave_button, "ui.result.continue", "nav_events")
	_edit_team_button.hide()
	_offer_next(retry_label)


## Without a next step, "Continue" does what the map or Well button would: only one of them shows.
func _offer_next(next_label: String) -> void:
	_next_button.text = next_label
	Motion.pulse(_next_button)
	_next_button.visible = next_label != ""
	_continue_button.visible = not _next_button.visible
	_leave_button.visible = _next_button.visible


## The counter of the auto mode under the gains: the fight number, the gains so far and, while it
## goes on, the countdown to the next fight with its "Arrêter" button.
func show_auto(run: int, gains: String, going: bool) -> void:
	_auto_box.show()
	_auto_count.text = tr("ui.auto.count") % run + ("
" + tr("ui.auto.gains") % gains if gains != "" else "")
	_auto_next.visible = going
	_auto_stop.visible = going
	_veille_button.visible = going
	_auto_timer.stop()
	_auto_going = going
	_auto_left = AUTO_SECONDS
	if going:
		_show_countdown()


## The auto mode ended: says why (`reason` is an AutoFarm constant) and offers nothing more.
func show_auto_stopped(reason: String) -> void:
	_auto_going = false
	_auto_timer.stop()
	_auto_next.show()
	_auto_next.text = tr("ui.auto.stopped_defeat" if reason == AutoFarm.DEFEAT
			else "ui.auto.stopped_capture" if reason == AutoFarm.CAPTURE else "ui.auto.stopped")
	_auto_stop.hide()
	_veille_button.hide()
	_auto_box.show()


func hide_auto() -> void:
	_auto_going = false
	_auto_timer.stop()
	_auto_box.hide()


func get_veille_button() -> Button:
	return _veille_button


func get_auto_text() -> String:
	return _auto_count.text if _auto_box.visible else ""


func get_auto_status_text() -> String:
	return _auto_next.text if _auto_next.visible else ""


func get_auto_stop_button() -> Button:
	return _auto_stop


func is_auto_counting() -> bool:
	return not _auto_timer.is_stopped()


func _build_auto(layout: Control) -> void:
	_auto_box.hide()
	_auto_box.add_theme_constant_override("separation", 4)
	for label: Label in [_auto_count, _auto_next]:
		label.theme_type_variation = &"SmallLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_auto_box.add_child(label)
	_auto_stop.text = tr("ui.auto.stop")
	_auto_stop.custom_minimum_size = Vector2(0, 48)
	_auto_stop.pressed.connect(_on_auto_stop)
	_auto_stop.hide()
	_auto_box.add_child(_auto_stop)
	_veille_button.text = tr("ui.veille.enter")
	_veille_button.custom_minimum_size = Vector2(0, 48)
	_veille_button.pressed.connect(func() -> void: veille_requested.emit())
	_veille_button.hide()
	_auto_box.add_child(_veille_button)
	_auto_timer.wait_time = 1.0
	add_child(_auto_timer)
	_auto_timer.timeout.connect(_on_auto_tick)
	layout.add_child(_auto_box)
	layout.move_child(_auto_box, _next_button.get_index())


func _show_countdown() -> void:
	_auto_next.text = tr("ui.auto.next") % _auto_left


func _on_auto_tick() -> void:
	_auto_left -= 1
	if _auto_left <= 0:
		_auto_timer.stop()
		auto_continue.emit()
	else:
		_show_countdown()


func _on_auto_stop() -> void:
	_auto_timer.stop()
	auto_stopped.emit()


func get_reveal() -> CaptureReveal:
	return _reveal


func _on_reveal_finished() -> void:
	_rewards.play()


## Shows the outcome of `end_event`, the last event of a C1 log.
func show_result(end_event: Dictionary) -> void:
	var winner: String = end_event.get("winner", "")
	_banner.show_outcome(tr(CombatReplay.RESULT_KEYS.get(winner, "")), winner == "player")
	if not visible:
		_hint.visible = _has_rewards and _rewards.get_texts().is_empty() and winner == "enemy" \
				and not _defeat_box.visible
		show()
		_banner.pop()
		# A new monster comes first, on its own; the gains play once "Suivant" was pressed.
		if _revealed or not _reveal.play(_captures):
			_rewards.play()
		_revealed = true
		if _auto_going:
			_auto_left = AUTO_SECONDS
			_show_countdown()
			_auto_timer.start()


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
	_revealed = false
	_captures = entries.filter(func(entry: Dictionary) -> bool: return entry["kind"] == "capture")
	_rewards.show_entries(entries)


func set_reward_speed(speed: float) -> void:
	_rewards.speed = speed


func get_rewards() -> RewardList:
	return _rewards


## The next goal, one line under the gains (E13-5); "" shows nothing.
func set_goal(text: String) -> void:
	_goal.text = text
	_goal.visible = text != ""


func get_goal_text() -> String:
	return _goal.text if _goal.visible else ""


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

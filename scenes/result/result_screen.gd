class_name ResultScreen
extends Control
## Fight result (E2-4, E10-17, #796): the team on its hill (`TeamScene`), the outcome, read from
## the C1 `end` event, on a ribbon; the stars, the gains of the fight (E5-11), the best fighter
## with its "Bilan" and the chapter progress, or after a defeat the life the enemies had left, the
## powers and two tips; one main button, bottom center (the next level or floor, "Réessayer", else
## "Continue", which leaves), over the secondary buttons: replay, team, map or Well, and always
## home. Display only.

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
## The player asked to level the team and fight again; then `show_level_up` plays the gain.
signal level_retry_requested
## The show of the levels is over: the same fight starts again.
signal level_retry_shown
## The player follows a tip of the defeat (a `DefeatTips` entry).
signal tip_requested(tip: Dictionary)
## The countdown of the auto mode ran out: the same level again.
signal auto_continue
## The player stopped the auto mode.
signal auto_stopped
## "Continuer" at the pause of the auto mode, and the pause coming on screen.
signal auto_resumed
signal auto_pause_shown
## The player asked for the battery saver.
signal veille_requested

const AUTO_SECONDS := 3
## Room left to the scene under the ribbon.
const STAGE_HEIGHT := 140.0
const TIPS_SHOWN := 2
const LIFE_COLOR := Color("d9544d")
## With five secondary buttons, they lose their icons and get narrower.
const ROW_ICONS := 4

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
var _auto_resume := Button.new()
var _auto_paused := false
## The exits (and the chapter bar, for room) hidden while paused: only those shown come back.
var _held_for_pause: Array[Control] = []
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
var _level_retry: LevelRetry
var _power_bar: ProgressBar
var _level_line: Label
var _power_text: Label
var _scene := TeamScene.new()
var _stage := VBoxContainer.new()
var _best := PanelContainer.new()
var _best_portrait := MonsterPortrait.new()
var _best_text := Label.new()
var _progress := HBoxContainer.new()
var _heart_line := HeartLine.new()
var _progress_name := Label.new()
var _progress_bar := ProgressBar.new()
var _progress_count := Label.new()
var _victory := false


func _ready() -> void:
	var layout: Control = %Scroll.get_parent()
	layout.add_child(_banner)
	layout.move_child(_banner, 0)
	$Background.add_sibling(_scene)
	_stage.custom_minimum_size.y = STAGE_HEIGHT
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	_banner.add_sibling(_stage)
	_rewards.hero_host = _stage
	_rewards.hero_shown.connect(_scene.hop)
	_gains.add_child(_rewards)
	_gains.alignment = BoxContainer.ALIGNMENT_BEGIN
	_build_best()
	_build_progress()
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
	add_child(_reveal)
	_reveal.finished.connect(_on_reveal_finished)


## Who did what in this fight (a `FightSummary`); `share` shows the part of the total damage.
func set_summary(summary: Dictionary, share: bool, elements: Dictionary) -> void:
	_summary = {"summary": summary, "share": share, "elements": elements}
	_summary_button.show()
	_show_best()
	if _summary_panel:
		_summary_panel.hide()


func get_summary_button() -> Button:
	return _summary_button


func get_summary_panel() -> SummaryPanel:
	return _summary_panel


## The monster that dealt the most damage, with the "Bilan" beside it.
func _build_best() -> void:
	_best.theme_type_variation = &"TightCard"
	_best.hide()
	_gains.add_child(_best)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	_best.add_child(row)
	_best_portrait.custom_minimum_size = Vector2(40, 40)
	_best_portrait.size_flags_vertical = SIZE_SHRINK_CENTER
	row.add_child(_best_portrait)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	row.add_child(column)
	var caption := Label.new()
	caption.text = tr("ui.result.best_fighter")
	caption.theme_type_variation = &"SmallLabel"
	column.add_child(caption)
	_best_text.theme_type_variation = &"SmallLabel"
	_best_text.clip_text = true
	column.add_child(_best_text)
	_summary_button.text = tr("ui.summary.title")
	_summary_button.theme_type_variation = &"GhostButton"
	_summary_button.custom_minimum_size = Vector2(60, 48)
	_summary_button.add_theme_font_size_override("font_size", UiThemeBuilder.FONT_SIZE_SMALL)
	_summary_button.hide()
	_summary_button.pressed.connect(open_summary)
	row.add_child(_summary_button)


func _show_best() -> void:
	var best := {}
	for unit: Dictionary in _summary["summary"]["units"]:
		if best.is_empty() or unit["damage"] > best["damage"]:
			best = unit
	if best.is_empty():
		return
	var id: String = best["monster_id"]
	_best_portrait.show_monster(id, _summary["elements"].get(id, ""), true)
	_best_text.text = tr("ui.result.best_damage") % [tr("monster.%s.name" % id),
			NumberFormat.compact(best["damage"])]


func get_best_text() -> String:
	return _best_text.text if _best.visible else ""


func _build_progress() -> void:
	_progress.add_theme_constant_override("separation", 8)
	_progress.hide()
	_gains.add_child(_progress)
	_gains.add_child(_heart_line)
	_progress_name.theme_type_variation = &"SmallLabel"
	_progress.add_child(_progress_name)
	_progress_bar.show_percentage = false
	_progress_bar.custom_minimum_size.y = 8
	_progress_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	_progress_bar.size_flags_vertical = SIZE_SHRINK_CENTER
	_progress.add_child(_progress_bar)
	_progress_count.theme_type_variation = &"SmallLabel"
	_progress.add_child(_progress_count)


## Hearts gained in this fight (`Friendship.best_of`): the line takes the chapter bar's place.
func set_heart_gain(best: Dictionary) -> void:
	var element := ""
	if not best.is_empty():
		element = _summary.get("elements", {}).get(best["monster_id"], "")
	_heart_line.show_gain(best, element)
	if not best.is_empty():
		_progress.hide()
		_fit()


func get_heart_line() -> HeartLine:
	return _heart_line


## The levels won of chapter `chapter`.
func set_progress(chapter: int, done: int, total: int) -> void:
	_progress.visible = not _heart_line.visible
	_progress_name.text = tr("ui.result.chapter") % chapter
	_progress_bar.max_value = maxi(total, 1)
	_progress_bar.value = done
	_progress_count.text = "%d / %d" % [done, total]


func get_progress_text() -> String:
	return "%s · %s" % [_progress_name.text, _progress_count.text] if _progress.visible else ""


func get_scene() -> TeamScene:
	return _scene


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


## For a lost campaign level: {line (level, zone, time), life (share of the enemies' life left, in
## percent), team, recommended (powers), tips: [a `DefeatTips` entry with "text", "icon" (a
## `UiIcons` id) and maybe "sub"]}. "Réessayer" becomes the main button, the map beside the team.
func set_defeat(info: Dictionary) -> void:
	_defeat_box.show()
	if info.has("life"):
		_show_life(info["life"])
	_level_line = _centered(info["line"])
	_defeat_box.add_child(_level_line)
	_defeat_box.add_child(_power_card(info["team"], info["recommended"]))
	if not info["tips"].is_empty():
		_add_tips_title()
		for tip: Dictionary in info["tips"].slice(0, TIPS_SHOWN):
			_defeat_box.add_child(_tip_row(tip))
	_set_button(_leave_button, "ui.result.map", "mode_campaign")
	offer_retry(true)


func _add_tips_title() -> void:
	var title := _centered(tr("ui.defeat.tips"))
	title.add_theme_color_override("font_color", UiPalette.GOLD)
	_defeat_box.add_child(title)


## A lost fight the team can level for (#916, `info` as `LevelRetry` takes it, plus {team,
## recommended}): call after `set_defeat` or `offer_retry`. The card is the first tip, the main
## button pays and fights again, "Réessayer" moves to the bottom row and a tap on the power card
## opens the "Bilan".
func offer_level_retry(info: Dictionary) -> void:
	_level_retry = LevelRetry.new(info)
	# The offer takes the room of the level line.
	if _level_line:
		_level_line.hide()
	if not _defeat_box.visible:
		# The Well has no defeat summary: the power card comes with the offer.
		_defeat_box.show()
		_defeat_box.add_child(_power_card(info["team"], info["recommended"]))
	var card: Control = _power_bar.get_parent().get_parent()
	card.mouse_filter = MOUSE_FILTER_STOP
	card.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
			open_summary())
	var title: Array = _defeat_box.get_children().filter(func(child: Node) -> bool:
		return child is Label and child.text == tr("ui.defeat.tips"))
	if title.is_empty():
		_add_tips_title()
		title = [_defeat_box.get_child(-1)]
	_defeat_box.add_child(_level_retry.card)
	_defeat_box.move_child(_level_retry.card, title[0].get_index() + 1)
	_continue_button.add_sibling(_level_retry.button)
	_level_retry.button.pressed.connect(_on_level_retry)
	_retry_button.theme_type_variation = &"GhostButton"
	_retry_button.custom_minimum_size = Vector2(0, 48)
	_retry_button.size_flags_horizontal = SIZE_EXPAND_FILL
	_retry_button.reparent(_replay_button.get_parent(), false)
	_replay_button.get_parent().move_child(_retry_button, 0)


func _on_level_retry() -> void:
	# One tap pays once.
	if _level_retry.button.disabled:
		return
	_level_retry.button.disabled = true
	level_retry_requested.emit()


## The levels are paid: the numbers and the bar run to the new power (1 s at most), then
## `level_retry_shown`. Nothing else can be pressed meanwhile.
func show_level_up(from: int, to: int) -> void:
	for button: Button in find_children("*", "Button", true, false):
		button.disabled = true
	AudioDirector.of(self).play_sfx(&"level_up")
	if Motion.is_reduced():
		level_retry_shown.emit()
		return
	var tween := create_tween()
	tween.tween_method(_show_power, from, to, LevelRetry.SHOW_SECONDS)
	tween.tween_callback(func() -> void:
		if is_visible_in_tree():
			level_retry_shown.emit())


func _show_power(value: int) -> void:
	_power_bar.value = mini(value, int(_power_bar.max_value))
	_power_text.text = tr("ui.defeat.team_power") % NumberFormat.compact(value)


func get_level_retry() -> LevelRetry:
	return _level_retry


## A lost fight that can be played again at once: "Réessayer" is the main button, and `leave` keeps
## the map or Well button beside it.
func offer_retry(leave := false) -> void:
	_retry_button.text = tr("ui.result.again")
	_retry_button.theme_type_variation = &"PrimaryButton"
	_retry_button.custom_minimum_size = _continue_button.custom_minimum_size
	_retry_button.size_flags_horizontal = SIZE_SHRINK_CENTER
	if _retry_button.get_parent() == null:
		_retry_button.pressed.connect(func() -> void: retry_requested.emit())
		_continue_button.add_sibling(_retry_button)
	_continue_button.hide()
	_next_button.hide()
	_leave_button.visible = leave
	_edit_team_button.show()


func _show_life(percent: int) -> void:
	var label := _centered(tr("ui.defeat.life_left") % percent)
	label.theme_type_variation = &""
	_stage.add_child(label)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(220, 10)
	bar.size_flags_horizontal = SIZE_SHRINK_CENTER
	bar.value = percent
	bar.theme_type_variation = &"HpBar"
	_stage.add_child(bar)


func get_life_text() -> String:
	for child in _stage.get_children():
		if child is Label:
			return child.text
	return ""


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
	card.theme_type_variation = &"Card"
	var box := VBoxContainer.new()
	card.add_child(box)
	var line := HBoxContainer.new()
	box.add_child(line)
	var mine := _centered(tr("ui.defeat.team_power") % NumberFormat.compact(team))
	mine.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	var advised := _centered(tr("ui.defeat.recommended") % NumberFormat.compact(recommended))
	advised.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	advised.add_theme_color_override("font_color", UiPalette.GOLD)
	for label: Label in [mine, advised]:
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		line.add_child(label)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = maxi(recommended, 1)
	bar.value = mini(team, recommended)
	box.add_child(bar)
	_power_bar = bar
	_power_text = mine
	return card


## The whole row opens the screen of the tip.
func _tip_row(tip: Dictionary) -> Control:
	var button := Button.new()
	button.theme_type_variation = &"GhostButton"
	button.tooltip_text = tr("ui.defeat.go")
	button.pressed.connect(func() -> void: tip_requested.emit(tip))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, 8)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(row)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture(tip["icon"])
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.custom_minimum_size.x = 32
	row.add_child(icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(column)
	for text: String in [tip["text"], tip.get("sub", "")]:
		if text == "":
			continue
		var label := _centered(text)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		column.add_child(label)
	var chevron := Label.new()
	chevron.text = "›"
	chevron.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	row.add_child(chevron)
	button.custom_minimum_size.y = 56
	row.minimum_size_changed.connect(func() -> void:
		button.custom_minimum_size.y = maxf(56.0, row.get_combined_minimum_size().y + 16.0))
	return button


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
func show_auto(run: int, limit: int, gains: String, going: bool) -> void:
	_end_pause()
	_auto_box.show()
	_auto_count.text = tr("ui.auto.count") % [run, limit] + ("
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
	_end_pause()
	_auto_going = false
	_auto_timer.stop()
	_auto_next.show()
	_auto_next.text = tr("ui.auto.stopped_defeat" if reason == AutoFarm.DEFEAT
			else "ui.auto.stopped_capture" if reason == AutoFarm.CAPTURE else "ui.auto.stopped")
	_auto_stop.hide()
	_veille_button.hide()
	_auto_box.show()


## The run waits for a touch after `fights` fights: "Continuer" or "Arrêter", nothing else.
func show_auto_paused(fights: int) -> void:
	_auto_going = false
	_auto_timer.stop()
	_auto_paused = true
	_auto_next.text = tr("ui.auto.paused") % fights
	_auto_next.show()
	_auto_resume.show()
	_auto_stop.show()
	_veille_button.hide()
	_auto_box.show()
	if visible:
		_hold_for_pause()


func get_auto_resume_button() -> Button:
	return _auto_resume


func _hold_for_pause() -> void:
	for control: Control in [_next_button, _continue_button, _leave_button, _progress]:
		if control.visible:
			_held_for_pause.append(control)
			control.hide()
	auto_pause_shown.emit()


func _end_pause() -> void:
	_auto_paused = false
	_auto_resume.hide()
	for control in _held_for_pause:
		control.show()
	_held_for_pause.clear()


func hide_auto() -> void:
	_end_pause()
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
	_auto_box.add_theme_constant_override("separation", 2)
	for label: Label in [_auto_count, _auto_next]:
		label.theme_type_variation = &"SmallLabel"
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_auto_box.add_child(label)
	_auto_resume.text = tr("ui.result.continue")
	_auto_resume.theme_type_variation = &"PrimaryButton"
	_auto_resume.custom_minimum_size = Vector2(0, 48)
	_auto_resume.pressed.connect(func() -> void: auto_resumed.emit())
	_auto_resume.hide()
	_auto_box.add_child(_auto_resume)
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
	_victory = winner == "player"
	_banner.show_outcome(tr(CombatReplay.RESULT_KEYS.get(winner, "")), _victory)
	_show_scene()
	if not visible:
		_hint.visible = _has_rewards and _rewards.get_texts().is_empty() and winner == "enemy" \
				and not _defeat_box.visible
		show()
		_banner.pop()
		_fit()
		# A new monster comes first, on its own; the gains play once "Suivant" was pressed.
		if _revealed or not _reveal.play(_captures):
			_rewards.play()
		_revealed = true
		if _auto_going:
			_auto_left = AUTO_SECONDS
			_show_countdown()
			_auto_timer.start()
		if _auto_paused:
			_hold_for_pause()


## The team that fought, and where the "Bilan" is: with the best fighter after a victory, in the
## bottom row otherwise.
func _show_scene() -> void:
	var units: Array = _summary.get("summary", {}).get("units", [])
	_scene.show_team(units.map(func(unit: Dictionary) -> String: return unit["monster_id"]),
			_summary.get("elements", {}), _victory)
	if _summary.is_empty():
		return
	# After a defeat with tips, the room goes to them.
	_move_summary(_defeat_box.visible)
	# With the offer, the power card opens it.
	if _level_retry:
		_summary_button.hide()
		# "Réessayer" joins the row: "Revoir" leaves it the room (mockup of #916).
		_replay_button.hide()
	_fit_row()


func _move_summary(to_row: bool) -> void:
	var row: Control = _replay_button.get_parent() if to_row else _best.get_child(0)
	if _summary_button.get_parent() != row:
		_summary_button.reparent(row, false)
	if to_row:
		row.move_child(_summary_button, 0)
		_summary_button.size_flags_horizontal = SIZE_EXPAND_FILL
	else:
		_summary_button.size_flags_horizontal = SIZE_FILL
	_best.visible = not to_row and _best_text.text != ""


## Five secondary buttons fit the 360 px screen without their icons.
func _fit_row() -> void:
	var row := _replay_button.get_parent()
	var shown := row.get_children().filter(
			func(button: Button) -> bool: return button.visible)
	var crowded := shown.size() > ROW_ICONS or _level_retry != null
	for button: Button in shown:
		button.add_theme_font_size_override("font_size", UiThemeBuilder.FONT_SIZE_SMALL)
		if crowded:
			button.icon = null
			button.custom_minimum_size.x = 56


## When the gains do not all fit (several captures), the best fighter gives up its place: its
## "Bilan" goes to the bottom row.
func _fit() -> void:
	# The sizes are known once the screen was laid out.
	for i in 2:
		await get_tree().process_frame
	if _best.visible and _gains.get_combined_minimum_size().y > %Scroll.size.y:
		_move_summary(true)
		_fit_row()


## A tap anywhere shows everything at once, and still presses what it touched.
func _input(event: InputEvent) -> void:
	var button := event as InputEventMouseButton
	if button and not button.pressed and is_visible_in_tree() and not _rewards.is_finished():
		_rewards.finish()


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

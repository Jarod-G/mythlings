class_name CombatReplay
extends Control
## Replays a contract C1 combat log (E2-1): enemy grid on top, player grid at the bottom, speeds
## x1 / x2 / x4 and "skip to result" for a fight already won (GDD §5). Display only: every value
## comes from the log through ReplayTimeline.

## Emitted once, when the replay reaches the `end` event (played or skipped).
signal finished(end_event: Dictionary)

## Playback speeds, GDD §5.
const SPEEDS: Array[int] = [1, 2, 4]
const RESULT_KEYS := {
	"player": "ui.combat.result.victory",
	"enemy": "ui.combat.result.defeat",
	"none": "ui.combat.result.time_up",
}

var speed := 1
var playing := false

var _timeline: ReplayTimeline
var _elements := {}
var _views := {}  # uid -> CombatUnitView
var _finished_emitted := false
var _popups := CombatPopups.new()
## Plays sounds, music and vibration. Set it before the node enters the tree to inject one
## (tests); otherwise the shared AudioDirector is used.
var audio: AudioDirector

@onready var _enemy_grid: GridContainer = %EnemyGrid
@onready var _player_grid: GridContainer = %PlayerGrid
@onready var _speed_button: Button = %SpeedButton
@onready var _skip_button: Button = %SkipButton
@onready var _result_label: Label = %ResultLabel


func _ready() -> void:
	add_child(_popups)
	_popups.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_speed_button.pressed.connect(cycle_speed)
	_skip_button.pressed.connect(skip_to_result)
	_skip_button.text = tr("ui.combat.skip")
	_skip_button.visible = false
	_result_label.text = ""
	_update_speed_text()
	if audio == null:
		audio = AudioDirector.of(self)
	audio.attach_buttons(self)
	audio.play_music(&"combat")


func _process(delta: float) -> void:
	if playing:
		step(delta)


## Starts the replay of `combat_log`. `elements` maps monster_id -> element id, for the badges
## (built by the caller from the catalog). `allow_skip`: the caller says whether this fight was
## already won, so the "skip to result" button may show.
func setup(combat_log: Dictionary, elements: Dictionary = {}, allow_skip: bool = false) -> void:
	_clear()
	_timeline = ReplayTimeline.new(combat_log)
	_elements = elements
	_finished_emitted = false
	_result_label.text = ""
	_skip_button.visible = allow_skip
	speed = SPEEDS[0]
	_update_speed_text()
	_show_events(_timeline.advance(0.0), false)
	for uid: String in UnitLooks.shared().glowing(_timeline.units):
		if _views.has(uid):
			_views[uid].get_effects().glow = true
	playing = true
	_check_finished()


## Moves the replay `delta` real seconds forward, at the current speed.
func step(delta: float) -> void:
	if _timeline == null or _timeline.is_finished():
		return
	_show_events(_timeline.advance(delta * speed), true)
	_check_finished()


func cycle_speed() -> void:
	speed = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]
	_update_speed_text()


func skip_to_result() -> void:
	if _timeline == null:
		return
	_show_events(_timeline.skip_to_end(), false)
	for view: CombatUnitView in _views.values():
		view.settle()
	_popups.clear()
	_check_finished()


func get_unit_view(uid: String) -> CombatUnitView:
	return _views.get(uid)


## The grid cell of `side` at `row` / `col` (C1 §1).
func get_cell(side: String, row: int, col: int) -> Control:
	var grid := _player_grid if side == "player" else _enemy_grid
	return grid.get_child(_cell_index(side, row, col))


func get_popups() -> CombatPopups:
	return _popups


func get_skip_button() -> Button:
	return _skip_button


## Enemy grid: back row at the top, front row facing the player. Player grid: front row first.
static func _cell_index(side: String, row: int, col: int) -> int:
	var display_row := 1 - row if side == "enemy" else row
	return display_row * 3 + col


func _show_events(events: Array[Dictionary], animate: bool) -> void:
	var touched := {}
	var casting := {}  # uid -> true once its ultimate is in this batch: its effects wait
	for event in events:
		if event["type"] == "spawn":
			_spawn_view(event["actor"]["uid"])
			continue
		for ref: Dictionary in event.get("targets", []):
			touched[ref["uid"]] = true
		if event["type"] == "death":
			touched[event["actor"]["uid"]] = true
		if animate:
			if event["type"] == "ultimate":
				casting[event["actor"]["uid"]] = true
			_play_live(event, casting)
	for uid: String in touched:
		if _views.has(uid) and _timeline.units.has(uid):
			_views[uid].refresh(_timeline.units[uid], animate, speed)


## Sound, vibration and the visual that stands for each of them, for an event shown live.
func _play_live(event: Dictionary, casting: Dictionary = {}) -> void:
	if event["type"] == "end":
		return  # played by _check_finished, also when skipped
	if audio:
		audio.play_event(event)
	var actor: CombatUnitView = null
	if event.get("actor") != null:
		actor = _views.get(event["actor"]["uid"])
	var targets: Array = event.get("targets", [])
	var target: CombatUnitView = null if targets.is_empty() else _views.get(targets[0]["uid"])
	var delay := 0.0
	if event.get("cause", "") == "ultimate" and event.get("actor") != null \
			and casting.has(event["actor"]["uid"]):
		delay = UnitMotion.WIND_UP_SECONDS
	match event["type"]:
		"damage":
			if int(event.get("amount", 0)) > 0 and target:
				target.flash(speed, delay)
				var hard: bool = event.get("cause", "") == "ultimate" \
						or event.get("effectiveness", "") == "advantage"
				_pop_over(target, "-%d" % event["amount"],
						CombatPopups.Style.HARD_HIT if hard else CombatPopups.Style.DAMAGE, delay)
		"heal", "shield":
			if int(event.get("amount", 0)) > 0 and target:
				target.react(event["type"], speed, delay)
				if event["type"] == "heal":
					_pop_over(target, "+%d" % event["amount"], CombatPopups.Style.HEAL, delay)
				else:
					_pop_over(target, "[%d]" % event["amount"], CombatPopups.Style.SHIELD, delay)
		"action", "ultimate":
			if actor:
				_pop_name(actor, event)
				actor.act(event["type"] == "ultimate", speed)
				if event["type"] == "action" and target:
					actor.lunge(target.get_picture().global_position
							- actor.get_picture().global_position, speed)


## An amount over the middle of the monster.
func _pop_over(view: CombatUnitView, text: String, style: CombatPopups.Style, delay: float) -> void:
	var picture := view.get_picture().get_global_rect()
	_popups.pop(view.uid, text, picture.get_center(), style, speed, delay)


## The name of what `actor` does, above its head: the ultimate's own name, or a plain attack.
func _pop_name(actor: CombatUnitView, event: Dictionary) -> void:
	var picture := actor.get_picture().get_global_rect()
	var ultimate: bool = event["type"] == "ultimate"
	var text := tr("skill.%s.name" % event.get("skill_id", "")) if ultimate \
			else tr("ui.combat.attack")
	# Counted apart from the amounts, which sit lower.
	_popups.pop(actor.uid + "/name", text, Vector2(picture.get_center().x, picture.position.y),
			CombatPopups.Style.ULTIMATE if ultimate else CombatPopups.Style.ATTACK, speed)


func _spawn_view(uid: String) -> void:
	var unit: Dictionary = _timeline.units[uid]
	var view := CombatUnitView.new()
	get_cell(unit["side"], unit["row"], unit["col"]).add_child(view)
	view.show_unit(uid, unit, _elements.get(unit["monster_id"], ""))
	_views[uid] = view


func _check_finished() -> void:
	if _finished_emitted or not _timeline.is_finished():
		return
	_finished_emitted = true
	playing = false
	_skip_button.visible = false
	var end := _timeline.end_event()
	_result_label.text = tr(RESULT_KEYS.get(end.get("winner", ""), ""))
	if audio:
		audio.play_event(end)
	finished.emit(end)


func _clear() -> void:
	_popups.clear()
	for view: CombatUnitView in _views.values():
		view.get_parent().remove_child(view)
		view.queue_free()
	_views.clear()


func _update_speed_text() -> void:
	if _speed_button:
		_speed_button.text = "x%d" % speed

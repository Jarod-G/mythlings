class_name CombatReplay
extends Control
## Replays a contract C1 combat log (E2-1): enemy grid on top, player grid at the bottom, speeds
## x1 / x2 / x3 and "skip to result" for a fight already won (GDD §5), over the scenery of the place
## (E10-20), with the fight clock and the boss bar of the Echo and the Titan, and the effects of
## each hit (E10-20b). Display only: every value comes from the log through ReplayTimeline.

## Emitted once, when the replay reaches the `end` event (played or skipped).
signal finished(end_event: Dictionary)
## The player tapped the pause button.
signal pause_requested

## Playback speeds, GDD §5.
const SPEEDS: Array[int] = [1, 2, 3]
## The places whose single enemy gets the boss bar.
const BOSS_PLACES: Array[String] = ["echo", "titan"]
## An enemy cell, and what the empty ones give up beside a boss.
const CELL_SIZE := Vector2(104, 118)
const BOSS_CELL_TRIM := 16.0
const BOSS_SHAKE_PIXELS := 7.0
## The pitch of the shield sound for a blocked hit and for a broken shield.
## The absorbed amount sits this far right of the middle of the monster.
const BLOCKED_OFFSET := 20.0
## The stagger of the boss is this much slower than a hit.
const STAGGER_SPEED := 0.3
## A hit taking this share of the target's health shakes the screen.
const BIG_HIT_SHARE := 0.2
const RESULT_KEYS := {
	"player": "ui.combat.result.victory",
	"enemy": "ui.combat.result.defeat",
	"none": "ui.combat.result.time_up",
}

var speed := 1
## Where the chosen speed is kept between fights; null keeps nothing (the fight screen sets it).
var speed_store: FightSpeed
var playing := false

var _timeline: ReplayTimeline
var _elements := {}
var _views := {}  # uid -> CombatUnitView
var _finished_emitted := false
var _popups := CombatPopups.new()
var _effects := FightEffects.new()
var _moment := UltimateMoment.new()
var _duo_moment := DuoMoment.new()
## The duos the player sees for the first time ever (#800): their moment says so, once.
var new_duos: Array = []
## monster_id -> `AwakenedForm.Stage` of the rival's monsters, from their stars (#889).
var rival_forms := {}
## leader uid -> seconds at x1 before the hit of its duo shows.
var _duo_delays := {}
## uid -> the still of the monster, taken at its spawn so that the fight loads nothing.
var _stills := {}
var _shields := FightShields.new()
var _flashes := FlashBudget.new()
var _backdrop := FightBackdrop.new()
var _boss_bar := BossBar.new()
## The auto mode of this fight (#1013), hidden unless the owner opens it.
var _auto_badge := AutoBadge.new()
var _clock := Label.new()
## The total life of each team (#858), on either side of the clock.
var _life := {"player": TeamLife.new("player"), "enemy": TeamLife.new("enemy")}
var _pause_button := Button.new()
var _paused := false
var _boss_uid := ""
var _boss_show := BossShow.new()
## Trial of the hand-fired ultimates; null in every other fight.
var _hand: HandUltimates
## Asked with the taps so far (uid -> times): gives the log of the fight they make.
var resimulate := Callable()
var _taps := {}
var _cast_pending := {}  # uid -> tapped, not cast yet
## The boss entrance plays once per fight.
var _entered := false
## The auto mode: ultimates keep their aura, effect and name, without slowdown or close-up (#750).
var quiet_moments := false
## Plays sounds, music and vibration. Set it before the node enters the tree to inject one
## (tests); otherwise the shared AudioDirector is used.
var audio: AudioDirector

@onready var _enemy_grid: GridContainer = %EnemyGrid
@onready var _player_grid: GridContainer = %PlayerGrid
@onready var _speed_button: Button = %SpeedButton
@onready var _skip_button: Button = %SkipButton
@onready var _result_label: Label = %ResultLabel


func _ready() -> void:
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_backdrop)
	# Over the plain background, under everything else.
	move_child(_backdrop, 1)
	_backdrop.set_reduce_motion(Motion.is_reduced())
	_popups.set_reduce_motion(Motion.is_reduced())
	_enemy_grid.add_sibling(_boss_bar)
	_boss_bar.get_parent().move_child(_boss_bar, _enemy_grid.get_index())
	add_child(_boss_show)
	# Over the scenery, under the units.
	move_child(_boss_show, 2)
	_boss_show.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_pause()
	_build_top_line()
	_auto_badge.hide()
	_speed_button.get_parent().add_sibling(_auto_badge)
	_auto_badge.visibility_changed.connect(_fit_badge)
	add_child(_shields)
	_shields.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_effects)
	_effects.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_effects.shaken = [_enemy_grid, _player_grid]
	# The darkened ground and the auras, under the units.
	add_child(_moment.ground)
	move_child(_moment.ground, _boss_show.get_index() + 1)
	_moment.ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_moment)
	_moment.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_duo_moment.ground)
	move_child(_duo_moment.ground, _moment.ground.get_index() + 1)
	_duo_moment.ground.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_duo_moment)
	_duo_moment.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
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
	_entered = false
	_result_label.text = ""
	_skip_button.visible = allow_skip
	speed = speed_store.load_speed(SPEEDS) if speed_store else SPEEDS[0]
	_update_speed_text()
	_show_events(_timeline.advance(0.0), false)
	_show_boss()
	_raise_start_shields()
	_update_clock()
	set_paused(false)
	_start_hand()
	_pause_button.show()
	playing = true
	_check_finished()


## Moves the replay `delta` real seconds forward, at the current speed.
func step(delta: float) -> void:
	if _timeline == null or _timeline.is_finished() or _paused:
		return
	var before := _timeline.time
	_show_events(_timeline.advance(delta * speed
			* minf(_moment.time_scale(), _duo_moment.time_scale())
			* (_hand.time_scale() if _hand else 1.0)), true)
	if _hand:
		_hand.pass_time(_timeline.time - before)
		_hand.show_ready(_waiting(), _timeline.units)
	_update_clock()
	_check_finished()


func get_unit_views() -> Array:
	return _views.values()


func get_hand() -> HandUltimates:
	return _hand


## `chain_seconds` > 0: the player fires the ultimates (needs `resimulate`).
var chain_seconds := 0.0


func _start_hand() -> void:
	_taps = {}
	_cast_pending = {}
	if _hand:
		_hand.queue_free()
		_hand = null
	if chain_seconds <= 0.0:
		return
	speed = SPEEDS[0]
	_speed_button.hide()
	_skip_button.hide()
	_hand = HandUltimates.new(chain_seconds)
	add_child(_hand)
	for uid: String in _views:
		if _timeline.units[uid]["side"] == "player":
			var id: String = _timeline.units[uid]["monster_id"]
			_hand.add_unit(uid, _views[uid], id, _element_of(_views[uid]))
	_hand.cast_requested.connect(_cast_by_hand)


## The living monsters of the player with a full gauge.
func _waiting() -> Dictionary:
	var waiting := {}
	for uid: String in _timeline.units:
		var unit: Dictionary = _timeline.units[uid]
		if unit["side"] == "player" and unit["alive"] and not _cast_pending.has(uid) \
				and unit["max_energy"] > 0 \
				and unit["energy"] >= unit["max_energy"]:
			waiting[uid] = true
	return waiting


func _cast_by_hand(uid: String) -> void:
	_cast_pending[uid] = true
	_taps[uid] = _taps.get(uid, []) + [_timeline.time]
	_timeline.continue_with(resimulate.call(_taps))


func cycle_speed() -> void:
	speed = SPEEDS[(SPEEDS.find(speed) + 1) % SPEEDS.size()]
	if speed_store:
		speed_store.save_speed(speed)
	_update_speed_text()


func skip_to_result() -> void:
	if _timeline == null:
		return
	_show_events(_timeline.skip_to_end(), false)
	for view: CombatUnitView in _views.values():
		view.settle()
	_shields.clear()
	for uid: String in _views:
		if _is_shielded(uid):
			_shields.hold(_views[uid], _facing(uid))
	_effects.clear()
	_popups.clear()
	_moment.clear()
	_duo_moment.clear()
	_boss_show.settle()
	_update_clock()
	_check_finished()


## Freezes everything on the screen (E10-28): the replay clock, popups, effects, unit moves, the
## scenery and the synergy pulse. Resuming goes on from the same instant.
func set_paused(paused: bool) -> void:
	_paused = paused
	process_mode = PROCESS_MODE_DISABLED if paused else PROCESS_MODE_INHERIT
	if _timeline == null:
		return
	# The pulse runs on the shader clock, which nothing stops.
	for uid: String in UnitLooks.shared().glowing(_timeline.units):
		if _views.has(uid):
			_views[uid].get_effects().glow = not paused


func is_paused() -> bool:
	return _paused


## Whether the replay is still running, so that pausing means something.
func can_pause() -> bool:
	return _timeline != null and not _timeline.is_finished()


func get_pause_button() -> Button:
	return _pause_button


## Where the fight happens (a `FightBackdrop` place), with the element tinting the Echo. Call it
## before or after `setup`.
func set_place(place: String, element := "") -> void:
	_backdrop.set_place(place, element)
	_show_boss()


func set_reduce_motion(reduce: bool) -> void:
	_backdrop.set_reduce_motion(reduce)
	_popups.set_reduce_motion(reduce)


func get_backdrop() -> FightBackdrop:
	return _backdrop


## The badge's row takes room: the screen tightens so both grids stay whole at 640 px.
func _fit_badge() -> void:
	var tight := _auto_badge.visible
	var layout := _enemy_grid.get_parent()
	layout.add_theme_constant_override("separation", 4 if tight else 8)
	for side: String in ["margin_top", "margin_bottom"]:
		layout.get_parent().add_theme_constant_override(side, 2 if tight else 8)


func get_auto_badge() -> AutoBadge:
	return _auto_badge


func get_boss_bar() -> BossBar:
	return _boss_bar


func get_boss_show() -> BossShow:
	return _boss_show


func get_clock_text() -> String:
	return _clock.text


func get_unit_view(uid: String) -> CombatUnitView:
	return _views.get(uid)


## The grid cell of `side` at `row` / `col` (C1 §1).
func get_cell(side: String, row: int, col: int) -> Control:
	var grid := _player_grid if side == "player" else _enemy_grid
	return grid.get_child(_cell_index(side, row, col))


func get_popups() -> CombatPopups:
	return _popups


func get_effects() -> FightEffects:
	return _effects


func get_ultimate_moment() -> UltimateMoment:
	return _moment


func get_duo_moment() -> DuoMoment:
	return _duo_moment


func get_shields() -> FightShields:
	return _shields


func get_flash_budget() -> FlashBudget:
	return _flashes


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
		if event["type"] == "phase":
			_boss_bar.set_phase(int(event["phase"]))
			if animate and _boss_uid != "":
				_boss_phase()
		for ref: Dictionary in event.get("targets", []):
			touched[ref["uid"]] = true
		if event["type"] == "death":
			touched[event["actor"]["uid"]] = true
		if animate:
			if event["type"] == "ultimate":
				casting[event["actor"]["uid"]] = true
				if _hand and event.has("chain"):
					_cast_pending.erase(event["actor"]["uid"])
					_hand.show_cast(event["actor"]["uid"], int(event["chain"]), event.has("blast"))
			elif _hand and event["type"] == "damage" and event.get("cause", "") == "ultimate" \
					and event["actor"]["side"] == "player":
				_hand.add_damage(int(event["amount"]))
			elif event["type"] == "duo":
				_show_duo(event, not casting.is_empty())
			_play_live(event, casting)
	if animate:
		_show_ultimates(events)
	for uid: String in touched:
		if _views.has(uid) and _timeline.units.has(uid):
			_views[uid].refresh(_timeline.units[uid], animate, speed)
			# A shield gone without a hit to break it, or with its monster.
			if animate and not _is_shielded(uid):
				_shields.end(uid, speed)
	_update_boss_hp()
	_update_life(animate)


## Sound, vibration and the visual that stands for each of them, for an event shown live.
func _play_live(event: Dictionary, casting: Dictionary = {}) -> void:
	if event["type"] == "end":
		return  # played by _check_finished, also when skipped
	var absorbed := int(event.get("absorbed", 0)) if event["type"] == "damage" else 0
	var blocked_all := absorbed > 0 and absorbed >= int(event.get("amount", 0))
	var actor: CombatUnitView = null
	if event.get("actor") != null:
		actor = _views.get(event["actor"]["uid"])
	var targets: Array = event.get("targets", [])
	var target: CombatUnitView = null if targets.is_empty() else _views.get(targets[0]["uid"])
	var delay := 0.0
	if event.get("cause", "") == "ultimate" and event.get("actor") != null \
			and casting.has(event["actor"]["uid"]):
		delay = UltimateMoment.LANDS
	elif event.get("cause", "") == "duo" and event.get("actor") != null:
		delay = _duo_delays.get(event["actor"]["uid"], 0.0)
	if audio:
		var impact := delay / speed
		if absorbed > 0:
			audio.play_sfx_on(&"shield_break" if int(event["shield"]) == 0 else &"shield_block", impact)
		if not blocked_all:
			if event["type"] == "duo":
				audio.play_sfx_on(&"ultimate", _duo_delays.get(actor.uid if actor else "", 0.0) / speed)
			elif event["type"] == "ultimate" and actor:
				audio.play_event(event, _element_of(actor), UltimateMoment.LANDS / speed)
			else:
				audio.play_event(event)
	match event["type"]:
		"death":
			if actor:
				_effects.knockout(_center(actor), _element_of(actor), speed, delay)
				_effects.shake(speed, delay)
		"damage":
			if int(event.get("amount", 0)) > 0 and target:
				if target.uid == _boss_uid and event.get("cause", "") == "ultimate":
					_effects.shake(speed, delay, BOSS_SHAKE_PIXELS)
				if absorbed > 0:
					if int(event["shield"]) == 0:
						_shields.shatter(target, _facing(target.uid), speed, delay)
					else:
						_shields.block(target, _facing(target.uid), speed, delay)
					_pop_blocked(target, absorbed, delay)
				# A hit the shield takes whole leaves the monster unmoved.
				if not blocked_all:
					target.flash(speed, delay, _flashes.allow(delay / speed))
					_show_hit(event, actor, target, delay)
					var hard: bool = event.get("cause", "") == "ultimate" \
							or event.get("cause", "") == "duo" \
							or event.get("effectiveness", "") == "advantage"
					_pop_over(target, int(event["amount"]) - absorbed,
							CombatPopups.Style.HARD_HIT if hard else CombatPopups.Style.DAMAGE, delay)
		"heal", "shield":
			if int(event.get("amount", 0)) > 0 and target:
				target.react(event["type"], speed, delay, _flashes.allow(delay / speed))
				if event["type"] == "heal":
					_effects.heal(_center(target), speed, delay)
					_pop_over(target, int(event["amount"]), CombatPopups.Style.HEAL, delay)
				else:
					_shields.gain(target, _facing(target.uid), speed, delay)
					_pop_over(target, int(event["amount"]), CombatPopups.Style.SHIELD, delay)
		"action", "ultimate":
			if actor:
				actor.act(event["type"] == "ultimate", speed, _flashes.allow())
				if event["type"] == "ultimate":
					_effects.charge(_center(actor), _element_of(actor), speed)
					if actor.uid == _boss_uid:
						_effects.shake(speed, UnitMotion.WIND_UP_SECONDS, BOSS_SHAKE_PIXELS)
				elif target:
					actor.lunge(target.get_picture().global_position
							- actor.get_picture().global_position, speed)
					_effects.trail(_center(actor), _center(target), _element_of(actor), speed)


## The shields already there when the fight starts spring up one after the other, with one sound.
func _raise_start_shields() -> void:
	var raised := 0
	for uid: String in _views:
		if _is_shielded(uid):
			_shields.gain(_views[uid], _facing(uid), speed, raised * FightShields.STAGGER)
			raised += 1
	if raised > 0 and audio:
		audio.play_sfx(&"shield")


func _is_shielded(uid: String) -> bool:
	var unit: Dictionary = _timeline.units.get(uid, {})
	return unit.get("alive", false) and int(unit.get("shield", 0)) > 0


## Toward the other side of the field.
func _facing(uid: String) -> int:
	return -1 if _timeline.units[uid]["side"] == "player" else 1


## The amount a shield took, with its icon, beside the HP lost.
func _pop_blocked(view: CombatUnitView, amount: int, delay: float) -> void:
	var picture := view.get_picture().get_global_rect()
	# Beside the monster, inside its own cell: the next one keeps its name and bars.
	var at := picture.get_center() + Vector2(BLOCKED_OFFSET, 0)
	_popups.pop_amount(view.uid, amount, at, CombatPopups.Style.BLOCKED, speed, delay,
			view.is_boss())


## The impact in the attacker's element (the target's own when nobody attacks), and the shake of a
## big hit.
func _show_hit(event: Dictionary, actor: CombatUnitView, target: CombatUnitView,
		delay: float) -> void:
	_effects.impact(_center(target), _element_of(actor if actor else target), speed, delay,
			event.get("cause", "") == "basic")
	var max_hp: int = _timeline.units.get(target.uid, {}).get("max_hp", 0)
	if max_hp > 0 and int(event["amount"]) >= max_hp * BIG_HIT_SHARE:
		_effects.shake(speed, delay)


func _element_of(view: CombatUnitView) -> String:
	return view.placeholder.element_id


func _center(view: CombatUnitView) -> Vector2:
	return view.get_picture().get_global_rect().get_center()


## An amount over the head of the monster, so that it hides no face; a boss keeps its sides.
func _pop_over(view: CombatUnitView, amount: int, style: CombatPopups.Style, delay: float) -> void:
	var picture := view.get_picture().get_global_rect()
	var at := picture.get_center()
	if not view.is_boss():
		at.y = picture.position.y
	_popups.pop_amount(view.uid, amount, at, style, speed, delay, view.is_boss())


## The moment of a duo (#800), after the ultimate that called it when both come in one batch.
## Nothing for a hidden fight (the auto mode's dimmed screen).
func _show_duo(event: Dictionary, after_ultimate: bool) -> void:
	var leader: CombatUnitView = _views.get(event["actor"]["uid"])
	var partner: CombatUnitView = _views.get(event["partner"]["uid"])
	if leader == null or partner == null or not is_visible_in_tree():
		return
	var side: String = _timeline.units[leader.uid]["side"]
	# Once the name of the ultimate has left.
	var wait := UltimateMoment.LABEL_SECONDS if after_ultimate else 0.0
	_duo_delays[leader.uid] = wait + DuoMoment.LANDS
	var still := Motion.is_reduced()
	var first: bool = side == "player" and event["link_id"] in new_duos
	if first:
		new_duos.erase(event["link_id"])
	_duo_moment.play({"a": leader, "b": partner, "side": side, "new": first, "speed": speed,
			"still": still, "full": not still and not quiet_moments and speed < SPEEDS[-1],
			"wait": wait, "name": tr("link.%s.name" % event["link_id"])})


## The moments of the ultimates of a batch, once their targets are known. The player's monsters and
## the bosses come first for the one full moment the cooldown allows. Nothing for a hidden fight (the
## auto mode's dimmed screen).
func _show_ultimates(events: Array[Dictionary]) -> void:
	if not is_visible_in_tree():
		return
	var casts := events.filter(func(event: Dictionary) -> bool:
		return event["type"] == "ultimate" and _views.has(event["actor"]["uid"]))
	casts.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		return _rank(a["actor"]["uid"]) < _rank(b["actor"]["uid"]))
	for event: Dictionary in casts:
		var uid: String = event["actor"]["uid"]
		var actor: CombatUnitView = _views[uid]
		var still := Motion.is_reduced()
		var full := not still and not quiet_moments and speed < SPEEDS[-1] \
				and _moment.claim_full(_timeline.time)
		if full and actor.uid == _boss_uid:
			_effects.shake(speed, UltimateMoment.LANDS, BOSS_SHAKE_PIXELS)
		elif full:
			_effects.shake(speed, UltimateMoment.LANDS)
		_moment.play({"caster": _center(actor),
				"rect": actor.get_picture().get_global_rect(), "targets": _ultimate_targets(event, events),
				"element": _element_of(actor), "side": _timeline.units[uid]["side"], "speed": speed,
				"full": full, "still": still, "boss": actor.is_boss(), "texture": _stills.get(uid),
				"name": tr("skill.%s.name" % event.get("skill_id", ""))})


func _rank(uid: String) -> int:
	return 0 if uid == _boss_uid or _timeline.units[uid]["side"] == "player" else 1


## Where the ultimate of `event` lands: the units its events reach, else the ones it names.
func _ultimate_targets(event: Dictionary, events: Array[Dictionary]) -> Array[Dictionary]:
	var uids := {}
	for other in events:
		if other.get("cause", "") == "ultimate" and other.get("actor") != null \
				and other["actor"]["uid"] == event["actor"]["uid"]:
			for ref: Dictionary in other.get("targets", []):
				uids[ref["uid"]] = true
	if uids.is_empty():
		for ref: Dictionary in event.get("targets", []):
			uids[ref["uid"]] = true
	var targets: Array[Dictionary] = []
	for uid: String in uids:
		if _views.has(uid):
			var view: CombatUnitView = _views[uid]
			var picture := view.get_picture().get_global_rect()
			targets.append({"center": picture.get_center(),
					"feet": Vector2(picture.get_center().x, picture.end.y), "boss": view.is_boss(),
					"friend": _timeline.units[uid]["side"] == _timeline.units[event["actor"]["uid"]]["side"]})
	return targets


func _spawn_view(uid: String) -> void:
	var unit: Dictionary = _timeline.units[uid]
	var view := CombatUnitView.new()
	get_cell(unit["side"], unit["row"], unit["col"]).add_child(view)
	if unit["side"] != "player":
		view.placeholder.rival_form = rival_forms.get(unit["monster_id"], 0)
	view.show_unit(uid, unit, _elements.get(unit["monster_id"], ""))
	_views[uid] = view
	var rare: bool = unit["side"] == "player" and MonsterSprites.shows_rare(unit["monster_id"])
	_stills[uid] = MonsterSprites.portrait_texture(unit["monster_id"], MonsterSprites.SPRITES_DIR,
			false, rare, MonsterSprites.form_of(unit["monster_id"]) if unit["side"] == "player"
			else rival_forms.get(unit["monster_id"], 0))


## The boss bar, when the place has one and the other side is a single unit.
func _show_boss() -> void:
	_boss_uid = ""
	_boss_bar.hide()
	_life["enemy"].modulate.a = 1.0
	_boss_show.clear()
	_size_enemy_cells(-1)
	if _timeline == null or not _backdrop.get_place() in BOSS_PLACES:
		return
	var enemies := _timeline.units.keys().filter(func(uid: String) -> bool:
		return _timeline.units[uid]["side"] == "enemy")
	if enemies.size() != 1:
		return
	_boss_uid = enemies[0]
	# The boss has its own bar: no two for the same thing.
	_life["enemy"].modulate.a = 0.0
	var thresholds := []
	# Only the Titans have phases (contract C1 version 4).
	if _backdrop.get_place() == "titan":
		for row: Dictionary in DataLoader.new().load_table("boss_phases").values():
			thresholds.append(row["threshold"])
	_boss_bar.show_boss(tr("monster.%s.name" % _timeline.units[_boss_uid]["monster_id"]),
			thresholds)
	# Set up again after some events: the phase already reached shows too.
	for event in _timeline.applied_events():
		if event["type"] == "phase":
			_boss_bar.set_phase(int(event["phase"]))
	_update_boss_hp()
	_stage_boss()


## The boss drawn big in its cell, its aura under it, and its entrance at the start of the fight.
func _stage_boss() -> void:
	var unit: Dictionary = _timeline.units[_boss_uid]
	var view: CombatUnitView = _views[_boss_uid]
	view.make_boss()
	_size_enemy_cells(_cell_index("enemy", unit["row"], unit["col"]))
	_boss_show.show_boss(view, view.placeholder.element_id)
	if not _entered and _timeline.time == 0.0:
		_entered = true
		var speed_now := speed
		_boss_show.enter(speed_now, func() -> void:
			_effects.shake(speed_now, 0.0, BOSS_SHAKE_PIXELS)
			_effects.knockout(view.get_picture().get_global_rect().get_center()
					+ Vector2(0, view.get_picture().size.y / 2.0), "rock", speed_now))


## Room for the boss in its cell: the other enemy cells, all empty, give way, and an empty row
## takes no height. -1 restores the grid.
func _size_enemy_cells(boss_cell: int) -> void:
	for i in _enemy_grid.get_child_count():
		var cell: Control = _enemy_grid.get_child(i)
		cell.custom_minimum_size = CELL_SIZE if boss_cell < 0 or i == boss_cell \
				else Vector2(CELL_SIZE.x - BOSS_CELL_TRIM, 0)


func _boss_phase() -> void:
	_boss_show.burst(speed)
	_effects.shake(speed, 0.0, BOSS_SHAKE_PIXELS)
	var view: CombatUnitView = _views[_boss_uid]
	_popups.pop(_boss_uid + "/phase", _boss_bar.get_phase_text(),
			view.get_picture().get_global_rect().get_center(), CombatPopups.Style.ULTIMATE, speed,
			0.0, true)


func _update_boss_hp() -> void:
	if _boss_uid == "" or not _timeline.units.has(_boss_uid):
		return
	var unit: Dictionary = _timeline.units[_boss_uid]
	_boss_bar.set_hp(MonsterPlaceholder.ratio_percent(unit["hp"], unit["max_hp"]))


## One line at the top (#858): speed, our life, the time, theirs, "Passer" when allowed, pause.
func _build_top_line() -> void:
	var bar := _speed_button.get_parent() as HBoxContainer
	bar.add_theme_constant_override("separation", 6)
	var spacer := bar.get_node("Spacer")
	bar.remove_child(spacer)
	spacer.queue_free()
	_clock.theme_type_variation = &"SectionLabel"
	_clock.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_clock.custom_minimum_size.x = 44.0
	_life["player"].set_title(tr("ui.combat.you"))
	_life["enemy"].set_title(tr("ui.combat.enemies"))
	for part: Control in [_life["player"], _clock, _life["enemy"]]:
		bar.add_child(part)
		bar.move_child(part, _skip_button.get_index())
	_speed_button.custom_minimum_size = Vector2(48, 46)
	_skip_button.custom_minimum_size = Vector2(48, 46)
	_skip_button.add_theme_font_size_override(&"font_size", UiThemeBuilder.FONT_SIZE_SMALL)


func _build_pause() -> void:
	_pause_button.custom_minimum_size = Vector2(48, 46)
	_pause_button.icon = UiIcons.texture("menu_pause", 24)
	_pause_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_pause_button.tooltip_text = tr("ui.pause.title")
	_pause_button.pressed.connect(func() -> void: pause_requested.emit())
	_skip_button.add_sibling(_pause_button)


## The current HP of each side over its maximum, as the log gives them; shields are not counted.
func _update_life(animate: bool) -> void:
	for side: String in _life:
		var hp := 0
		var full := 0
		for unit: Dictionary in _timeline.units.values():
			if unit["side"] == side:
				hp += maxi(unit["hp"], 0)
				full += unit["max_hp"]
		_life[side].set_ratio(float(hp) / full if full > 0 else 0.0, animate)


func get_team_life(side: String) -> TeamLife:
	return _life[side]


## The fight time shown, in minutes and seconds.
func _update_clock() -> void:
	var seconds := floori(minf(_timeline.time, _timeline.duration()))
	_clock.text = "%d:%02d" % [floori(seconds / 60.0), seconds % 60]


func _check_finished() -> void:
	if _finished_emitted or not _timeline.is_finished():
		return
	_finished_emitted = true
	playing = false
	_skip_button.visible = false
	_pause_button.hide()
	var end := _timeline.end_event()
	# The boss still standing when the time runs out staggers.
	if _boss_uid != "" and _views.has(_boss_uid) and end.get("winner", "") == "none":
		_views[_boss_uid].get_motion().recoil(speed * STAGGER_SPEED)
	_result_label.text = tr(RESULT_KEYS.get(end.get("winner", ""), ""))
	if audio:
		audio.play_event(end)
	finished.emit(end)


func _clear() -> void:
	_shields.clear()
	_effects.clear()
	_popups.clear()
	_moment.clear()
	_duo_moment.clear()
	_duo_delays.clear()
	_stills.clear()
	_boss_uid = ""
	_boss_bar.hide()
	_boss_show.clear()
	for view: CombatUnitView in _views.values():
		view.get_parent().remove_child(view)
		view.queue_free()
	_views.clear()


func _update_speed_text() -> void:
	if _speed_button:
		_speed_button.text = "x%d" % speed

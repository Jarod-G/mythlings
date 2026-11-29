class_name BossScreen
extends Control
## The Echo and Titan tabs (E6-10, E10-8): one screen showing the card of one boss at a time, the
## Daily Echo or the Titan of the week, with its attempts, best score and lock. A card's button asks for an attempt: the owner shows
## placement, then `fight` lets the core `Echo` or `Titan` fight it.

## The player wants to place a team against `boss` (ECHO or TITAN).
signal fight_requested(boss: String)
## The player wants to see the leaderboards.
signal leaderboard_requested

const ECHO := "echo"
const TITAN := "titan"

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _echo: Echo
var _titan: Titan
var _unlocks: UnlockRules
var _state: PlayerState
var _cards := {}  # boss -> {"info": Label, "button": Button}
## A rank reward is being claimed: no Titan fight before it is.
var _claiming := false
## The boss shown.
var _shown := ECHO
var _rewards := PackedStringArray()

@onready var _title: Label = %Title
@onready var _hint: Label = %Hint


func _ready() -> void:
	%LeaderboardButton.text = tr("ui.leaderboard.open")
	%LeaderboardButton.pressed.connect(func() -> void: leaderboard_requested.emit())
	_cards = {ECHO: {"info": %EchoInfo, "button": %EchoButton},
			TITAN: {"info": %TitanInfo, "button": %TitanButton}}
	for boss: String in _cards:
		var button: Button = _cards[boss]["button"]
		button.pressed.connect(func() -> void: fight_requested.emit(boss))
	show_boss(_shown)


## Shows the card of `boss` (ECHO or TITAN) only.
func show_boss(boss: String) -> void:
	_shown = boss
	_title.text = tr("ui.mode.%s" % boss)
	for other: String in _cards:
		_cards[other]["info"].visible = other == boss
		_cards[other]["button"].visible = other == boss
	_show_rewards_label()


func get_boss_shown() -> String:
	return _shown


## The rank rewards belong to the Titan.
func _show_rewards_label() -> void:
	%Rewards.visible = _shown == TITAN and not _rewards.is_empty()


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_echo = Echo.load_from(loader)
	_titan = Titan.load_from(loader)
	_unlocks = UnlockRules.load_from(loader)


## Redraws both cards for `state` at the current time.
func show_state(state: PlayerState) -> void:
	_state = state
	var day := GameDay.of(clock.call())
	var complete := state.get_team().size() == CombatLogValidator.PLAYER_TEAM_SIZE
	_show_card(ECHO, _echo_text(day), _echo.is_open(state) and _echo.attempts_left(state, day) > 0
			and complete)
	_show_card(TITAN, _titan_text(day), not _claiming and _titan.is_open(state)
			and _titan.attempts_left(state, day) > 0 and complete)
	%Rewards.text = "\n".join(_rewards)
	_show_rewards_label()
	_hint.text = "" if complete else (tr("ui.well.need_team")
			% CombatLogValidator.PLAYER_TEAM_SIZE)
	_hint.visible = not complete


## Holds the Titan button while the finished weeks are claimed.
func set_claiming(claiming: bool) -> void:
	_claiming = claiming
	if _state:
		show_state(_state)


## Tells the rank rewards just paid (entries of `TitanRanks.claim`).
func show_rewards(paid: Array[Dictionary]) -> void:
	for entry in paid:
		_rewards.append(tr("ui.boss.rank_reward") % [entry["rank"], entry["total"],
				entry["scales"], entry["mist_shards"]])
	if _state:
		show_state(_state)


## The monsters that cannot fight the Titan today.
func exhausted() -> PackedStringArray:
	return _titan.exhausted(_state, GameDay.of(clock.call()))


## The rules of the Titan, to claim its ranks with.
func get_titan_rules() -> Titan:
	return _titan


func get_rewards_text() -> String:
	return %Rewards.text


## One attempt against `boss` with `team` (C1 units). Returns the result of `Echo.fight` or
## `Titan.fight`.
func fight(boss: String, team: Array[Dictionary]) -> Dictionary:
	if boss == ECHO:
		return _echo.fight(_state, team, clock.call())
	return _titan.fight(_state, team, clock.call())


## The saved team as a placement roster: C1 units, already on their cells.
func team_roster() -> Array[Dictionary]:
	var roster: Array[Dictionary] = []
	roster.assign(_state.get_team())
	return roster


func get_info_text(boss: String) -> String:
	return _cards[boss]["info"].text


func get_fight_button(boss: String) -> Button:
	return _cards[boss]["button"]


func get_leaderboard_button() -> Button:
	return %LeaderboardButton


func get_hint_text() -> String:
	return _hint.text


func _show_card(boss: String, text: String, can_fight: bool) -> void:
	_cards[boss]["info"].text = text
	var button: Button = _cards[boss]["button"]
	button.text = tr("ui.boss.fight_%s" % boss)
	button.disabled = not can_fight


func _echo_text(day: String) -> String:
	var lines := PackedStringArray()
	if not _echo.is_open(_state):
		lines.append(tr("ui.nav.locked_rank") % _unlocks.required_rank(ECHO))
		return "\n".join(lines)
	var today := _echo.of_day(day)
	lines.append(tr("ui.boss.element") % tr("element.%s.name" % today["element"]))
	lines.append(tr("ui.boss.attempts") % [_echo.attempts_left(_state, day),
			_echo.daily_attempts()])
	lines.append(tr("ui.boss.best") % NumberFormat.compact(_state.get_echo(day)["best"]))
	return "\n".join(lines)


func _titan_text(day: String) -> String:
	var lines := PackedStringArray()
	if not _titan.is_open(_state):
		lines.append(tr("ui.boss.locked_chapter") % _unlocks.required_chapter(TITAN))
		return "\n".join(lines)
	var week := _titan.of_day(day)
	lines.append(tr("monster.%s.name" % week["boss_id"]))
	lines.append("%s : %s" % [tr("affix.%s.name" % week["affix"]),
			tr("affix.%s.description" % week["affix"])])
	lines.append(tr("ui.boss.attempts") % [_titan.attempts_left(_state, day),
			_titan.attempt_limit()])
	var progress := _state.get_titan()
	var best: int = progress["best"] if progress["week"] == Titan.week_of(day) else 0
	lines.append(tr("ui.boss.best") % NumberFormat.compact(best))
	var tired := Array(_titan.exhausted(_state, day))
	if not tired.is_empty():
		lines.append(tr("ui.boss.exhausted") % ", ".join(tired.map(
				func(id: String) -> String: return tr("monster.%s.name" % id))))
	return "\n".join(lines)

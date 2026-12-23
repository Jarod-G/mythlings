class_name BossScreen
extends Control
## The Echo and Titan tabs (E6-10, E10-8): one screen showing the card of one boss at a time, the
## Daily Echo or the Titan of the week, with its attempts, best score and lock. A card's button asks for an attempt: the owner shows
## placement, then `fight` lets the core `Echo` or `Titan` fight it.

## The player wants to place a team against `boss` (ECHO or TITAN).
signal fight_requested(boss: String)
## The player wants to see the leaderboards.
signal leaderboard_requested
## The player goes back to the Boss hub.
signal back_requested

const ECHO := "echo"
const TITAN := "titan"

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _echo: Echo
var _titan: Titan
var _unlocks: UnlockRules
var _state: PlayerState
var _cards := {}  # boss -> BossCard
var _buttons := {}  # boss -> Button
## A rank reward is being claimed: no Titan fight before it is.
var _claiming := false
## The boss shown.
var _shown := ECHO
var _rewards := PackedStringArray()
@onready var _rewards_label: CostLabel = CostLabel.replace(%Rewards)
var _back := Button.new()

@onready var _title: Label = %Title
@onready var _hint: Label = %Hint


func _ready() -> void:
	var ranking: Button = %LeaderboardButton
	ranking.icon = UiIcons.texture("menu_ranking", 24)
	ranking.tooltip_text = tr("ui.leaderboard.open")
	ranking.custom_minimum_size = Vector2(56, 48)
	ranking.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ranking.size_flags_horizontal = SIZE_SHRINK_CENTER
	ranking.pressed.connect(func() -> void: leaderboard_requested.emit())
	_buttons = {ECHO: %EchoButton, TITAN: %TitanButton}
	for boss: String in _buttons:
		var card := BossCard.new()
		_cards[boss] = card
		# The Titan is a place of the Mist: its name on stone.
		if boss == TITAN:
			card.banner.theme_type_variation = &"Stone"
		_rewards_label.add_sibling(card)
		# The fight button stays in sight under the scrolling card, last of the screen.
		var below: Node = ranking.get_parent()
		_buttons[boss].reparent(below)
		below.move_child(_buttons[boss], ranking.get_index())
		var button: Button = _buttons[boss]
		button.pressed.connect(func() -> void: fight_requested.emit(boss))
		# The "!" of the Événements entry ends on the button that fights.
		button.set_meta(&"alert", Badge.attach_alert(button))
	_back.pressed.connect(func() -> void: back_requested.emit())
	ScreenTemplate.apply(_title.get_parent(), _title, _back)
	ScreenTemplate.pin_primary(_title.get_parent().get_parent(), _buttons.values())
	%EchoInfo.queue_free()
	%TitanInfo.queue_free()
	show_boss(_shown)


## Shows the card of `boss` (ECHO or TITAN) only.
func show_boss(boss: String) -> void:
	_shown = boss
	_title.text = tr("ui.mode.%s" % boss)
	for other: String in _cards:
		_cards[other].visible = other == boss
		_buttons[other].visible = other == boss
	_show_rewards_label()


func get_boss_shown() -> String:
	return _shown


## The rank rewards belong to the Titan.
func _show_rewards_label() -> void:
	_rewards_label.visible = _shown == TITAN and not _rewards.is_empty()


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
	_show_echo(day)
	_show_titan(day)
	_buttons[ECHO].disabled = not (_echo.is_open(state)
			and _echo.attempts_left(state, day) > 0 and complete)
	_buttons[TITAN].disabled = not (not _claiming and _titan.is_open(state)
			and _titan.attempts_left(state, day) > 0 and complete)
	for boss: String in _buttons:
		_buttons[boss].text = tr("ui.boss.fight_%s" % boss)
		_buttons[boss].get_meta(&"alert").visible = not _buttons[boss].disabled
	_rewards_label.show_cost("\n".join(_rewards))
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
	return _rewards_label.get_plain()


## One attempt against `boss` with `team` (C1 units). Returns the result of `Echo.fight` or
## `Titan.fight`.
func fight(boss: String, team: Array[Dictionary]) -> Dictionary:
	if boss == ECHO:
		return _echo.fight(_state, team, clock.call())
	return _titan.fight(_state, team, clock.call())


## Attempts left today against `boss`.
func attempts_left(boss: String) -> int:
	var day := GameDay.of(clock.call())
	return _echo.attempts_left(_state, day) if boss == ECHO \
			else _titan.attempts_left(_state, day)


## The team saved for `boss` as a placement roster: C1 units, already on their cells.
func team_roster(boss: String) -> Array[Dictionary]:
	return ModeTeam.roster(_state, boss)


func get_info_text(boss: String) -> String:
	return _cards[boss].get_text()


func get_card(boss: String) -> BossCard:
	return _cards[boss]


func get_affix_button() -> Button:
	return _cards[TITAN].affix_button


## What the affix does, "" while it is folded.
func get_affix_text() -> String:
	return _cards[TITAN].get_affix_text()


## True when the fight button of `boss` shows its "!": an attempt is left and it can start.
func has_fight_badge(boss: String) -> bool:
	return _buttons[boss].get_meta(&"alert").visible


func get_fight_button(boss: String) -> Button:
	return _buttons[boss]


func get_back_button() -> Button:
	return _back


func get_leaderboard_button() -> Button:
	return %LeaderboardButton


func get_hint_text() -> String:
	return _hint.text


func _show_echo(day: String) -> void:
	var card: BossCard = _cards[ECHO]
	var today := _echo.of_day(day)
	var open := _echo.is_open(_state)
	card.banner.set_title(tr("monster.%s.name" % today["boss_id"]))
	card.stage.show_boss(today["boss_id"], today["element"], UiPalette.element(today["element"]),
			not open)
	if not open:
		card.show_locked()
		card.show_note(tr("ui.nav.locked_rank") % _unlocks.required_rank(ECHO))
		return
	card.show_open(today["element"], Grimoire.weak_against(today["element"]),
			tr("ui.boss.attempts") % [_echo.attempts_left(_state, day), _echo.daily_attempts()],
			tr("ui.boss.best") % NumberFormat.compact(_state.get_echo(day)["best"]))
	card.show_note("")


func _show_titan(day: String) -> void:
	var card: BossCard = _cards[TITAN]
	var week := _titan.of_day(day)
	var open := _titan.is_open(_state)
	var element := _titan.boss_element(week["boss_id"])
	card.banner.set_title(tr("monster.%s.name" % week["boss_id"]))
	card.stage.show_boss(week["boss_id"], element, BossStage.affix_color(week["affix"]), not open)
	if not open:
		card.show_locked()
		card.show_note(tr("ui.boss.locked_chapter") % _unlocks.required_chapter(TITAN))
		return
	var progress := _state.get_titan()
	var best: int = progress["best"] if progress["week"] == Titan.week_of(day) else 0
	card.show_open(element, Grimoire.weak_against(element),
			tr("ui.boss.attempts") % [_titan.attempts_left(_state, day), _titan.attempt_limit()],
			tr("ui.boss.best") % NumberFormat.compact(best))
	card.show_affix(tr("affix.%s.name" % week["affix"]),
			tr("affix.%s.description" % week["affix"]))
	var tired := Array(_titan.exhausted(_state, day))
	card.show_note("" if tired.is_empty() else tr("ui.boss.exhausted") % ", ".join(tired.map(
			func(id: String) -> String: return tr("monster.%s.name" % id))))

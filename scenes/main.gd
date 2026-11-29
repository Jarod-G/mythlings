extends Control
## Root of the game (E7-1, E7-2): home and the other tabs of the navigation bar, then placement →
## fight → result, replay or back home. It only switches screens; the fight itself belongs to the
## core. Android back (or Esc) goes one screen up: result and fight → placement → home → quit
## (an open settings panel and the other tabs go back to home first). The placement screen is
## kept, so the team is still there to be changed after a fight.
##
## It also opens the saved game (E4-1) and, on opening and on resume, offers to collect what the
## expeditions brought back (E4-6).

const PLACEMENT_SCENE := preload("res://scenes/placement/placement_screen.tscn")
const FIGHT_SCENE := preload("res://scenes/fight/fight_screen.tscn")
const GRIMOIRE_SCENE := preload("res://scenes/grimoire/grimoire_screen.tscn")
const TEAM_SCENE := preload("res://scenes/team/team_screen.tscn")

## Leaves the game, swappable in tests.
var quit_app: Callable = func() -> void: get_tree().quit()
## The player's progress. Set it before the node enters the tree to play without a save (tests);
## otherwise it comes from `save`.
var player: PlayerState
## The local save. Set it before the node enters the tree to use another file (tests).
var save: GameSave
## Current Unix time in seconds, swappable in tests. The phone clock until server time (E6-4).
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## No campaign progress exists yet (E5-1).
var chapters_done := 0

var _placement: PlacementScreen
var _fight: FightScreen
var _expeditions: Expeditions
var _catalog: MonsterCatalog
var _unlocks: UnlockRules
## The time the shown expedition gains were computed at: collecting gives exactly those.
var _gains_time := 0
var _grimoire: GrimoireScreen
var _team: TeamScreen

@onready var _home: HomeScreen = %Home
@onready var _soon: Control = %Soon
@onready var _soon_label: Label = %SoonLabel
@onready var _nav: NavBar = %NavBar
@onready var _expedition_popup: ExpeditionPopup = %ExpeditionPopup
@onready var _save_warning: Label = %SaveWarning
@onready var _update_needed: Control = %UpdateNeeded
@onready var _audio := AudioDirector.of(self)


func _ready() -> void:
	# Android back is handled here instead of closing the app.
	get_tree().quit_on_go_back = false
	_save_warning.text = tr("ui.save.failed")
	%UpdateLabel.text = tr("ui.save.newer_version")
	if player == null:
		_open_save()
	if player == null:
		_hide_tabs()
		_update_needed.show()
		return
	var loader := DataLoader.new()
	_expeditions = Expeditions.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)
	_unlocks = UnlockRules.load_from(loader)
	_home.setup(_unlocks)
	_home.play_requested.connect(show_placement)
	_nav.tab_selected.connect(show_tab)
	_expedition_popup.collect_requested.connect(collect_expeditions)
	_audio.attach_buttons(self)
	show_home()
	offer_expeditions()


func _exit_tree() -> void:
	get_tree().quit_on_go_back = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		go_back()
	elif what == NOTIFICATION_APPLICATION_RESUMED and is_node_ready() and player and _home.visible:
		offer_expeditions()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func show_home() -> void:
	show_tab("home")


## Shows a tab of the navigation bar. Home, Team and the Grimoire have their screen so far.
func show_tab(tab: String) -> void:
	_close_fight()
	if _placement:
		_placement.hide()
	_refresh_progress()
	_home.close_settings()
	_home.visible = tab == "home"
	_soon.visible = not tab in ["home", "team", "grimoire"]
	if tab == "team":
		_open_team()
	elif _team:
		_team.hide()
	if tab == "grimoire":
		_open_grimoire()
	elif _grimoire:
		_grimoire.hide()
	_soon_label.text = "%s\n%s" % [tr("ui.nav.%s" % tab), tr("ui.home.soon")]
	_nav.set_current(tab)
	_nav.show()
	_audio.play_music(&"menu")


func show_placement() -> void:
	_close_fight()
	if _placement == null:
		_placement = PLACEMENT_SCENE.instantiate()
		add_child(_placement)
		_placement.setup(PrototypeEncounter.roster(), FightScreen.load_elements())
		_placement.team_confirmed.connect(start_fight)
		_audio.attach_buttons(_placement)
	_hide_tabs()
	_placement.show()
	_audio.play_music(&"menu")


## Fights `team` (C1 `teams.player` units) against the prototype enemy team.
func start_fight(team: Array[Dictionary]) -> void:
	_close_fight()
	_fight = FIGHT_SCENE.instantiate()
	add_child(_fight)
	_fight.home_requested.connect(show_home)
	_fight.edit_team_requested.connect(show_placement)
	_audio.attach_buttons(_fight)
	_hide_tabs()
	if _placement:
		_placement.hide()
	if not _fight.start(PrototypeEncounter.combat_input(team), FightScreen.load_engine(),
			FightScreen.load_elements()):
		show_placement()


## Shows what the expeditions brought back since the last collection, if anything.
func offer_expeditions() -> void:
	var now: int = clock.call()
	var gains := _expeditions.pending(player, _catalog, now)
	if Expeditions.is_nothing(gains):
		# Nothing to show: restarts the clock, which loses nothing (fixed time marks).
		_save_together(func() -> void: _expeditions.collect(player, _catalog, now))
		return
	_gains_time = now
	_expedition_popup.show_gains(gains)


func collect_expeditions() -> void:
	if not _expedition_popup.visible:
		return
	_expedition_popup.hide()
	_save_together(func() -> void: _expeditions.collect(player, _catalog, _gains_time))
	_refresh_progress()


## One screen up: what Android back does. On the expedition panel it collects, like its button.
func go_back() -> void:
	if player == null:
		quit_app.call()
	elif _expedition_popup.visible:
		collect_expeditions()
	elif _fight:
		show_placement()
	elif _placement and _placement.visible:
		if _placement.get_selected() >= 0:
			_placement.deselect()
		else:
			show_home()
	elif _grimoire and _grimoire.visible and _grimoire.is_sheet_open():
		_grimoire.go_back()
	elif _soon.visible or (_team and _team.visible) \
			or (_grimoire and _grimoire.visible):
		show_home()
	elif _home.is_settings_open():
		_home.close_settings()
	else:
		quit_app.call()


func get_play_button() -> Button:
	return _home.get_play_button()


func get_home() -> HomeScreen:
	return _home


func get_nav_bar() -> NavBar:
	return _nav


## The team screen, or null before the first visit.
func get_team_screen() -> TeamScreen:
	return _team


## The Grimoire, or null before the first visit.
func get_grimoire() -> GrimoireScreen:
	return _grimoire


## The placement screen, or null before the first visit.
func get_placement() -> PlacementScreen:
	return _placement


## The fight in progress or showing its result, or null.
func get_fight() -> FightScreen:
	return _fight


func is_home_shown() -> bool:
	return _home.visible


func get_expedition_popup() -> ExpeditionPopup:
	return _expedition_popup


func is_save_warning_shown() -> bool:
	return _save_warning.visible


func is_update_needed_shown() -> bool:
	return _update_needed.visible


## Leaves `player` null when the save comes from a newer version of the game.
func _open_save() -> void:
	if save == null:
		save = GameSave.new()
	save.save_failed.connect(_on_save_failed)
	player = save.open(clock.call())
	if player:
		StarterTeam.load_from(DataLoader.new()).grant(player, clock.call())


func _on_save_failed() -> void:
	push_warning("save: %s" % "; ".join(save.errors))
	_save_warning.show()


## Runs `action` on the state and saves its changes in one write.
func _save_together(action: Callable) -> void:
	if save:
		save.batch(action)
	else:
		action.call()


func _refresh_progress() -> void:
	var rank := player.get_storyteller_rank()
	_home.show_progress(rank, chapters_done)
	# The Boss tab holds both bosses: it opens with the first of them.
	var boss_open := _unlocks.is_unlocked("echo", rank, chapters_done) \
			or _unlocks.is_unlocked("titan", rank, chapters_done)
	_nav.set_lock("well", "" if _unlocks.is_unlocked("well", rank, chapters_done)
			else tr("ui.nav.locked_rank") % _unlocks.required_rank("well"))
	_nav.set_lock("boss", "" if boss_open
			else tr("ui.nav.locked_rank") % _unlocks.required_rank("echo"))


func _open_grimoire() -> void:
	if _grimoire == null:
		_grimoire = GRIMOIRE_SCENE.instantiate()
		add_child(_grimoire)
		# Under the navigation bar and above nothing else of this scene.
		move_child(_grimoire, _soon.get_index())
		_grimoire.offset_bottom = _soon.offset_bottom
		_grimoire.clock = clock
		_grimoire.setup(DataLoader.new())
		_audio.attach_buttons(_grimoire)
	_grimoire.show_state(player)
	_grimoire.show()


func _open_team() -> void:
	if _team == null:
		_team = TEAM_SCENE.instantiate()
		add_child(_team)
		# In the same layer as the placeholder, under the navigation bar and the panels.
		move_child(_team, _soon.get_index())
		_team.offset_bottom = _soon.offset_bottom
		_team.clock = clock
		_team.setup(DataLoader.new())
	_team.show_state(player)
	_audio.attach_buttons(_team)
	_team.show()


func _hide_tabs() -> void:
	if _team:
		_team.hide()
	if _grimoire:
		_grimoire.hide()
	_home.hide()
	_soon.hide()
	_nav.hide()


func _close_fight() -> void:
	if _fight == null:
		return
	remove_child(_fight)
	_fight.queue_free()
	_fight = null

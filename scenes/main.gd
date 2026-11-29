extends Control
## Root of the game (E7-1, E7-2): home and the other tabs of the navigation bar, then placement →
## fight → result, replay or back home. It only switches screens; the fight itself belongs to the
## core. Android back (or Esc) goes one screen up: result and fight → placement → home → quit
## (an open settings panel and the other tabs go back to home first). The placement screen is
## kept, so the team is still there to be changed after a fight.

const PLACEMENT_SCENE := preload("res://scenes/placement/placement_screen.tscn")
const FIGHT_SCENE := preload("res://scenes/fight/fight_screen.tscn")

## Leaves the game, swappable in tests.
var quit_app: Callable = func() -> void: get_tree().quit()
## The player's progress, for what is unlocked. Set it before the node enters the tree (tests);
## otherwise a new game, kept in memory until the home screen loads the save.
var player: PlayerState
## No campaign progress exists yet (E5-1).
var chapters_done := 0

var _placement: PlacementScreen
var _fight: FightScreen

@onready var _home: HomeScreen = %Home
@onready var _soon: Control = %Soon
@onready var _soon_label: Label = %SoonLabel
@onready var _nav: NavBar = %NavBar
@onready var _audio := AudioDirector.of(self)


func _ready() -> void:
	# Android back is handled here instead of closing the app.
	get_tree().quit_on_go_back = false
	if player == null:
		player = PlayerState.new_game(int(Time.get_unix_time_from_system()))
	_home.play_requested.connect(show_placement)
	_nav.tab_selected.connect(show_tab)
	_audio.attach_buttons(self)
	show_home()


func _exit_tree() -> void:
	get_tree().quit_on_go_back = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		go_back()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		go_back()


func show_home() -> void:
	show_tab("home")


## Shows a tab of the navigation bar. Only home has its screen so far.
func show_tab(tab: String) -> void:
	_close_fight()
	if _placement:
		_placement.hide()
	_refresh_progress()
	_home.close_settings()
	_home.visible = tab == "home"
	_soon.visible = tab != "home"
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


## One screen up: what Android back does.
func go_back() -> void:
	if _fight:
		show_placement()
	elif _placement and _placement.visible:
		if _placement.get_selected() >= 0:
			_placement.deselect()
		else:
			show_home()
	elif _soon.visible:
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


## The placement screen, or null before the first visit.
func get_placement() -> PlacementScreen:
	return _placement


## The fight in progress or showing its result, or null.
func get_fight() -> FightScreen:
	return _fight


func is_home_shown() -> bool:
	return _home.visible


func _refresh_progress() -> void:
	var rank := player.get_storyteller_rank()
	_home.show_progress(rank, chapters_done)
	# The Boss tab holds both bosses: it opens with the first of them.
	var boss_open := ModeUnlocks.is_unlocked("echo", rank, chapters_done) \
			or ModeUnlocks.is_unlocked("titan", rank, chapters_done)
	_nav.set_lock("well", "" if ModeUnlocks.is_unlocked("well", rank, chapters_done)
			else tr("ui.nav.locked_rank") % ModeUnlocks.required_rank("well"))
	_nav.set_lock("boss", "" if boss_open
			else tr("ui.nav.locked_rank") % ModeUnlocks.required_rank("echo"))


func _hide_tabs() -> void:
	_home.hide()
	_soon.hide()
	_nav.hide()


func _close_fight() -> void:
	if _fight == null:
		return
	remove_child(_fight)
	_fight.queue_free()
	_fight = null

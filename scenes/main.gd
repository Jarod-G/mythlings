extends Control
## Root of the game (E7-1): home → placement → fight → result, then replay or back home. It only
## switches screens; the fight itself belongs to the core. Android back (or Esc) goes one screen
## up: result and fight → placement → home → quit. The placement screen is kept, so the team is
## still there to be changed after a fight.

const PLACEMENT_SCENE := preload("res://scenes/placement/placement_screen.tscn")
const FIGHT_SCENE := preload("res://scenes/fight/fight_screen.tscn")

## Leaves the game, swappable in tests.
var quit_app: Callable = func() -> void: get_tree().quit()

var _placement: PlacementScreen
var _fight: FightScreen

@onready var _home: Control = %Home
@onready var _play_button: Button = %PlayButton
@onready var _audio := AudioDirector.of(self)


func _ready() -> void:
	# Android back is handled here instead of closing the app.
	get_tree().quit_on_go_back = false
	_play_button.text = tr("ui.home.play")
	_play_button.pressed.connect(show_placement)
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
	_close_fight()
	if _placement:
		_placement.hide()
	_home.show()
	_audio.play_music(&"menu")


func show_placement() -> void:
	_close_fight()
	if _placement == null:
		_placement = PLACEMENT_SCENE.instantiate()
		add_child(_placement)
		_placement.setup(PrototypeEncounter.roster(), FightScreen.load_elements())
		_placement.team_confirmed.connect(start_fight)
		_audio.attach_buttons(_placement)
	_home.hide()
	_placement.show()
	_audio.play_music(&"menu")


## Fights `team` (C1 `teams.player` units) against the prototype enemy team.
func start_fight(team: Array[Dictionary]) -> void:
	_close_fight()
	_fight = FIGHT_SCENE.instantiate()
	add_child(_fight)
	_fight.home_requested.connect(show_home)
	_audio.attach_buttons(_fight)
	_home.hide()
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
	else:
		quit_app.call()


func get_play_button() -> Button:
	return _play_button


## The placement screen, or null before the first visit.
func get_placement() -> PlacementScreen:
	return _placement


## The fight in progress or showing its result, or null.
func get_fight() -> FightScreen:
	return _fight


func is_home_shown() -> bool:
	return _home.visible


func _close_fight() -> void:
	if _fight == null:
		return
	remove_child(_fight)
	_fight.queue_free()
	_fight = null

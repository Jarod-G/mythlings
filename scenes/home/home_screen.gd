class_name HomeScreen
extends Control
## Home (E7-2): one card per game mode, the main "Play" button bottom center, and the sound,
## music and vibration switches behind a settings button. Display only: what is unlocked comes
## from the core's `UnlockRules`.

signal play_requested
## The player tapped the open card of the daily quests.
signal quests_requested
## The player wants to change their name.
signal name_requested

## The modes shown, in card order.
const MODES: Array[String] = ["campaign", "expeditions", "quests", "echo", "titan", "well"]

@onready var _cards_box: GridContainer = %Cards
@onready var _play_button: Button = %PlayButton
@onready var _settings_button: Button = %SettingsButton
@onready var _settings: Control = %Settings
@onready var _close_button: Button = %CloseButton

var _cards := {}  # mode -> ModeCard
var _rules: UnlockRules
var _name_row := LabelValueRow.new()


func _ready() -> void:
	_play_button.text = tr("ui.home.play")
	_settings_button.text = tr("ui.home.settings")
	_close_button.text = tr("ui.home.close")
	_play_button.pressed.connect(func() -> void: play_requested.emit())
	_settings_button.pressed.connect(_settings.show)
	_close_button.pressed.connect(close_settings)
	for mode in MODES:
		var card := ModeCard.new()
		_cards_box.add_child(card)
		_cards[mode] = card
	_cards["quests"].tapped.connect(func() -> void: quests_requested.emit())
	%NameButton.pressed.connect(func() -> void: name_requested.emit())
	_build_settings()
	close_settings()


## Call once, before `show_progress`.
func setup(rules: UnlockRules) -> void:
	_rules = rules


## Updates the cards for a player of this Storyteller Rank who finished `chapters_done` chapters.
func show_progress(rank: int, chapters_done: int) -> void:
	for mode in MODES:
		var locked := not _rules.is_unlocked(mode, rank, chapters_done)
		var status := ""
		if locked:
			status = "%s\n%s" % [tr("ui.home.locked"), _condition(mode)]
		elif mode == "quests":
			status = tr("ui.home.see_quests")
		elif mode in ["campaign", "expeditions"]:
			status = tr("ui.home.open")
		else:
			status = tr("ui.home.soon")
		_cards[mode].show_mode(tr("ui.mode.%s" % mode), status, locked)


## The player's name in the settings; the button stays hidden until one is given.
func show_player_name(pseudo: String) -> void:
	%NameButton.text = pseudo
	%NameButton.show()
	_name_row.show()


func get_name_button() -> Button:
	return %NameButton


func is_settings_open() -> bool:
	return _settings.visible


func close_settings() -> void:
	_settings.hide()


func get_card(mode: String) -> ModeCard:
	return _cards.get(mode)


func get_play_button() -> Button:
	return _play_button


func get_settings_button() -> Button:
	return _settings_button


func get_close_button() -> Button:
	return _close_button


func _condition(mode: String) -> String:
	if _rules.required_chapter(mode) > 0:
		return tr("ui.home.locked_chapter") % _rules.required_chapter(mode)
	return tr("ui.home.locked_rank") % _rules.required_rank(mode)


## The settings window: a banner, then the player name as a label and value row (E10-11).
func _build_settings() -> void:
	var button: Button = %NameButton
	var box: Container = button.get_parent()
	var banner := HeaderBanner.new()
	banner.set_title(tr("ui.home.settings"))
	box.add_child(banner)
	box.move_child(banner, 0)
	var index := button.get_index()
	box.add_child(_name_row)
	box.move_child(_name_row, index)
	_name_row.setup(tr("ui.name.label"), button)
	button.owner = self
	button.unique_name_in_owner = true
	_name_row.hide()
	_close_button.theme_type_variation = &"PrimaryButton"

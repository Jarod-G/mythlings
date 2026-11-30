class_name DailiesScreen
extends Control
## Today's quests (E5-6), opened from the Home side menu. `open_day` draws them through the core;
## the rest only shows them and claims.

signal back_requested

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seed of a day's quest draw, swappable in tests.
var seed_source: Callable = func() -> int: return hash([clock.call(), Time.get_ticks_usec()])

var _dailies: Dailies
var _state: PlayerState
var _rows := {}  # quest id -> {label: Label, button: Button}

@onready var _title: Label = %Title
@onready var _quests: VBoxContainer = %Quests


func _ready() -> void:
	_title.text = tr("ui.mode.quests")
	%BackButton.text = tr("ui.campaign.back")
	%BackButton.pressed.connect(func() -> void: back_requested.emit())


## Call once, in the tree.
func setup(loader: DataLoader) -> void:
	_dailies = Dailies.load_from(loader)


## Draws today's quests, once a day; nothing before the rank.
func open_day(state: PlayerState) -> void:
	var now: int = clock.call()
	_dailies.refresh(state, GameDay.of(now), Rng.new(seed_source.call()), now)


func show_state(state: PlayerState) -> void:
	_state = state
	_show_quests()


func get_quest_ids() -> Array:
	return _rows.keys()


func get_quest_text(id: String) -> String:
	return _rows[id]["label"].text


func get_claim_button(id: String) -> Button:
	return _rows[id]["button"]


func _claim(id: String) -> void:
	var errors := _dailies.claim(_state, id, clock.call())
	if not errors.is_empty():
		push_warning("dailies: %s" % "; ".join(errors))
	show_state(_state)


func _show_quests() -> void:
	for child in _quests.get_children():
		_quests.remove_child(child)
		child.queue_free()
	_rows.clear()
	for entry: Dictionary in _state.get_dailies()["quests"]:
		var id: String = entry["id"]
		var data := _dailies.quest(id)
		if data.is_empty():
			continue
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		_quests.add_child(row)
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.size_flags_horizontal = SIZE_EXPAND_FILL
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.add_theme_constant_override("line_spacing", 0)
		label.text = "%s\n%s\n%s" % [tr("quest.%s.name" % id),
				tr("ui.dailies.progress") % [entry["progress"], data["goal"]],
				tr("ui.dailies.reward") % [data["scales"], data["awakening_shards"], data["xp"]]]
		row.add_child(label)
		var button := Button.new()
		button.custom_minimum_size = Vector2(88, 48)
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		# Lets a finger drag scroll the screen.
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.text = tr("ui.dailies.claimed" if entry["claimed"] else "ui.dailies.claim")
		button.disabled = entry["claimed"] or entry["progress"] < data["goal"]
		if not button.disabled:
			button.theme_type_variation = &"PrimaryButton"
		button.pressed.connect(_claim.bind(id))
		row.add_child(button)
		_rows[id] = {"label": label, "button": button}

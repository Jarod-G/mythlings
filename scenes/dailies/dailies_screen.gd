class_name DailiesScreen
extends Control
## Today's quests (E5-6), opened from the Home side menu. `open_day` draws them through the core;
## the rest only shows them and claims, one by one or all at once (E5-13).

signal back_requested

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seed of a day's quest draw, swappable in tests.
var seed_source: Callable = func() -> int: return hash([clock.call(), Time.get_ticks_usec()])

var _dailies: Dailies
var _state: PlayerState
var _rows := {}  # quest id -> {label: Label, rewards: HBoxContainer, button: Button}
var _summary := CostLabel.new()
var _claim_all_button := Button.new()

@onready var _title: Label = %Title
@onready var _quests: VBoxContainer = %Quests


func _ready() -> void:
	_title.text = tr("ui.mode.quests")
	%BackButton.pressed.connect(func() -> void: back_requested.emit())
	_summary.add_theme_font_size_override(&"normal_font_size", get_theme_font_size(&"font_size", &"SectionLabel"))
	_summary.hide()
	_claim_all_button.text = tr("ui.dailies.claim_all")
	_claim_all_button.custom_minimum_size = Vector2(0, 56)
	_claim_all_button.theme_type_variation = &"PrimaryButton"
	_claim_all_button.pressed.connect(_claim_all)
	Badge.attach_alert(_claim_all_button).show()
	for control: Control in [_summary, _claim_all_button]:
		_title.get_parent().add_child(control)
	ScreenTemplate.apply(_title.get_parent(), _title, %BackButton)
	ScreenTemplate.pin_primary(%Quests.get_parent().get_parent().get_parent(), [_claim_all_button])
	# The summary of the last "claim all" only lasts for the visit.
	visibility_changed.connect(func() -> void:
		if not visible:
			_summary.hide())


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
	_claim_all_button.visible = _dailies.claimable_ids(state).size() >= 2


func get_quest_ids() -> Array:
	return _rows.keys()


## The quest, its progress and its rewards, as shown.
func get_quest_text(id: String) -> String:
	var texts := PackedStringArray([_rows[id]["label"].text])
	for reward: Node in _rows[id]["rewards"].get_children():
		texts.append(reward.get_amount_text() if reward is CurrencyChip else reward.get_plain())
	return " ".join(texts)


## The XP label of a quest, which names its icon on a tap.
func get_xp_label(id: String) -> CostLabel:
	return _rows[id]["rewards"].get_child(-1)


func get_claim_button(id: String) -> Button:
	return _rows[id]["button"]


## True when the claim button of quest `id` shows its "!".
func has_claim_badge(id: String) -> bool:
	return _rows[id]["button"].get_meta(&"alert").visible


func get_claim_all_button() -> Button:
	return _claim_all_button


## What the last "claim all" paid, "" when it is not shown.
func get_summary_text() -> String:
	return _summary.get_plain() if _summary.visible else ""


func _claim_all() -> void:
	var paid := _dailies.claim_all(_state, clock.call())
	if not paid.is_empty():
		_summary.show_cost(tr("ui.dailies.claimed_all") \
				% [paid["scales"], paid["awakening_shards"], paid["cloth"], paid["xp"]])
		_summary.show()
	show_state(_state)


func _claim(id: String) -> void:
	var errors := _dailies.claim(_state, id, clock.call())
	if errors.is_empty():
		Toast.show_on(Toast.host_of(self), tr("ui.toast.reward"), "reward")
	else:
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
		var column := VBoxContainer.new()
		column.size_flags_horizontal = SIZE_EXPAND_FILL
		row.add_child(column)
		var label := Label.new()
		label.theme_type_variation = &"SmallLabel"
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.text = "%s\n%s" % [tr("quest.%s.name" % id),
				tr("ui.dailies.progress") % [entry["progress"], data["goal"]]]
		column.add_child(label)
		var rewards := _reward_line(data)
		column.add_child(rewards)
		var button := Button.new()
		button.custom_minimum_size = Vector2(88, 48)
		button.size_flags_vertical = SIZE_SHRINK_CENTER
		# Lets a finger drag scroll the screen.
		button.mouse_filter = Control.MOUSE_FILTER_PASS
		button.text = tr("ui.dailies.claimed" if entry["claimed"] else "ui.dailies.claim")
		button.disabled = entry["claimed"] or entry["progress"] < data["goal"]
		if not button.disabled:
			button.theme_type_variation = &"PrimaryButton"
		# The "!" of the Quêtes entry ends here: on the button that claims.
		var alert := Badge.attach_alert(button)
		alert.visible = not button.disabled
		button.set_meta(&"alert", alert)
		button.pressed.connect(_claim.bind(id))
		row.add_child(button)
		_rows[id] = {"label": label, "rewards": rewards, "button": button}


## What the quest pays: a chip per currency, then the Cloth and the Storyteller XP.
func _reward_line(data: Dictionary) -> HBoxContainer:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	for currency: String in ["scales", "awakening_shards"]:
		var chip := CurrencyChip.new()
		chip.mouse_filter = Control.MOUSE_FILTER_PASS
		chip.show_amount(currency, data[currency])
		line.add_child(chip)
	var xp := CostLabel.new()
	xp.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	xp.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	xp.custom_minimum_size.x = 96
	xp.add_theme_font_size_override(&"normal_font_size", get_theme_font_size(&"font_size", &"SmallLabel"))
	xp.centered = false
	# Cloth sits with the XP: a third chip would push the claim button off the screen.
	xp.show_cost("%s  %s" % ["{cloth} %d" % _dailies.cloth_per_quest(),
			tr("ui.dailies.xp") % data["xp"]])
	line.add_child(xp)
	return line

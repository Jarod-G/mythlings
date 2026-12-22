class_name DailiesScreen
extends Control
## Today's quests (E5-6, #773), opened from the Home side menu: the quest board, the reward of a
## quest and the time before the next ones, then one card per quest (goal icon, bar, claim), the
## ready ones first and the claimed ones last. `open_day` draws them through the core; the rest only
## shows them and claims, one by one or all at once (E5-13).

signal back_requested

const BANNER := "res://assets/sprites/ambiance/board.png"
## Room left under the header for the board.
const BOARD_GAP := 20
const CARD_HEIGHT := 56
const ICON_BOX := 40
const SLIDE_SECONDS := 0.3
const CURRENCIES: Array[String] = ["scales", "awakening_shards"]
const HOUR := 3600

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())
## Seed of a day's quest draw, swappable in tests.
var seed_source: Callable = func() -> int: return hash([clock.call(), Time.get_ticks_usec()])

var _dailies: Dailies
var _state: PlayerState
var _rows := {}  # quest id -> {card, label, count, button, rewards}
var _shared := PanelContainer.new()
var _shared_rewards := CostLabel.new()
var _next := Label.new()
var _done := Label.new()
var _summary := CostLabel.new()
var _claim_all_button := Button.new()
var _help := Button.new()

@onready var _title: Label = %Title
@onready var _quests: VBoxContainer = %Quests


func _ready() -> void:
	var banner := ScreenBanner.new(BANNER)
	add_child(banner)
	move_child(banner, 0)
	_title.text = tr("ui.mode.quests")
	_title.add_theme_font_size_override(&"font_size", 26)
	%BackButton.pressed.connect(func() -> void: back_requested.emit())
	var layout: VBoxContainer = _title.get_parent()
	var gap := Control.new()
	gap.custom_minimum_size.y = BOARD_GAP
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	_title.add_sibling(gap)
	_build_reward_line()
	gap.add_sibling(_shared)
	_done.theme_type_variation = &"SectionLabel"
	_done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_done.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_done.text = tr("ui.dailies.all_done")
	_done.add_theme_constant_override(&"outline_size", 6)
	_done.add_theme_color_override(&"font_outline_color", ScreenBanner.BACKGROUND)
	_done.hide()
	_shared.add_sibling(_done)
	_summary.add_theme_font_size_override(&"normal_font_size", get_theme_font_size(&"font_size", &"SmallLabel"))
	_summary.hide()
	_claim_all_button.custom_minimum_size = Vector2(0, 52)
	_claim_all_button.theme_type_variation = &"PrimaryButton"
	_claim_all_button.pressed.connect(_claim_all)
	Badge.attach_alert(_claim_all_button).show()
	for control: Control in [_summary, _claim_all_button]:
		layout.add_child(control)
	ScreenTemplate.apply(layout, _title, %BackButton)
	# The "?" takes the room kept for it in the header.
	var header := ScreenTemplate.get_header(layout)
	var spacer := header.get_child(header.get_child_count() - 1)
	header.remove_child(spacer)
	spacer.queue_free()
	_help.text = "?"
	_help.custom_minimum_size = Vector2(48, 48)
	_help.pressed.connect(func() -> void:
		InfoTooltip.show_text(_help, tr("ui.mode.quests"), tr("ui.dailies.help")))
	header.add_child(_help)
	_quests.add_theme_constant_override(&"separation", 6)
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
	var seconds := GameDay.next_reset(clock.call()) - int(clock.call())
	_next.text = tr("ui.dailies.next_hours") % ceili(seconds / float(HOUR)) if seconds > HOUR \
			else tr("ui.dailies.next_minutes") % ceili(seconds / 60.0)
	_show_quests()
	var ready := _dailies.claimable_ids(state).size()
	_claim_all_button.text = tr("ui.dailies.claim_all") % ready
	_claim_all_button.visible = ready >= 2


func get_quest_ids() -> Array:
	return _rows.keys()


## The quest, its progress and its rewards, as shown.
func get_quest_text(id: String) -> String:
	var row: Dictionary = _rows[id]
	var rewards: CostLabel = row["rewards"] if row["rewards"] else _shared_rewards
	return " ".join(PackedStringArray([row["label"].text, row["count"].text, rewards.get_plain()]))


func get_claim_button(id: String) -> Button:
	return _rows[id]["button"]


## True when the claim button of quest `id` shows its "!".
func has_claim_badge(id: String) -> bool:
	return _rows[id]["button"].get_meta(&"alert").visible


func get_claim_all_button() -> Button:
	return _claim_all_button


func get_help_button() -> Button:
	return _help


## The line shown once every quest is claimed, "" before.
func get_done_text() -> String:
	return _done.text if _done.visible else ""


func get_next_text() -> String:
	return _next.text


## What the last "claim all" paid, "" when it is not shown.
func get_summary_text() -> String:
	return _summary.get_plain() if _summary.visible else ""


func _claim_all() -> void:
	var ids := _dailies.claimable_ids(_state)
	var paid := _dailies.claim_all(_state, clock.call())
	if paid.is_empty():
		return
	_summary.show_cost(tr("ui.dailies.claimed_all") \
			% [paid["scales"], paid["awakening_shards"], paid["cloth"], paid["xp"]])
	_summary.show()
	_reward_moment(ids)


func _claim(id: String) -> void:
	var errors := _dailies.claim(_state, id, clock.call())
	if errors.is_empty():
		Toast.show_on(Toast.host_of(self), tr("ui.toast.reward"), "reward")
		_reward_moment([id])
	else:
		push_warning("dailies: %s" % "; ".join(errors))
		show_state(_state)


## The rewards fly up to their line with the coin sound, and the claimed cards slide to their place.
func _reward_moment(ids: Array) -> void:
	var from := {}
	for id: String in ids:
		if _rows.has(id):
			from[id] = (_rows[id]["card"] as Control).global_position
	show_state(_state)
	AudioDirector.of(self).play_sfx(&"coins")
	for id: String in from:
		for icon: String in ["currency_scales", "currency_awakening_shards", "xp_storyteller"]:
			Motion.fly(UiIcons.texture(icon, 24), from[id] + Vector2(150, 20), _shared)
	if Motion.is_reduced() or not is_inside_tree():
		return
	await get_tree().process_frame
	for id: String in from:
		if not _rows.has(id):
			continue
		var card: Control = _rows[id]["card"]
		card.offset_transform_enabled = true
		card.offset_transform_position = from[id] - card.global_position
		card.create_tween().tween_property(card, "offset_transform_position", Vector2.ZERO,
				SLIDE_SECONDS).set_trans(Tween.TRANS_QUAD)


## The dark line under the board: what one quest pays, and when the next ones come.
func _build_reward_line() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(ScreenBanner.BACKGROUND, 0.92)
	box.set_corner_radius_all(10)
	box.set_content_margin_all(8)
	_shared.add_theme_stylebox_override(&"panel", box)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	_shared.add_child(line)
	_style_rewards(_shared_rewards)
	_shared_rewards.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(_shared_rewards)
	_next.theme_type_variation = &"SmallLabel"
	line.add_child(_next)


func _style_rewards(label: CostLabel) -> void:
	label.centered = false
	label.size_flags_vertical = SIZE_SHRINK_CENTER
	label.add_theme_font_size_override(&"normal_font_size", get_theme_font_size(&"font_size", &"SmallLabel"))


func _reward_text(data: Dictionary) -> String:
	return "{scales} %d  {awakening_shards} %d  {cloth} %d  %s" % [data["scales"],
			data["awakening_shards"], _dailies.cloth_per_quest(), tr("ui.dailies.xp") % data["xp"]]


static func _goal_icon(data: Dictionary) -> Texture2D:
	match data["kind"]:
		"win_element":
			return ElementBadge.icon(data["target"])
		"win_role":
			return UiIcons.texture("role_%s" % data["target"], 24)
		"ultimates":
			return UiIcons.texture("skill_ultimate", 24)
	return UiIcons.texture("nav_adventure", 24)


func _show_quests() -> void:
	for child in _quests.get_children():
		_quests.remove_child(child)
		child.queue_free()
	_rows.clear()
	var entries := []  # [rank, draw order, entry, data]
	for entry: Dictionary in _state.get_dailies()["quests"]:
		var data := _dailies.quest(entry["id"])
		if data.is_empty():
			continue
		var rank := 2 if entry["claimed"] else (0 if entry["progress"] >= data["goal"] else 1)
		entries.append([rank, entries.size(), entry, data])
	entries.sort_custom(func(a: Array, b: Array) -> bool:
		return a[0] < b[0] or (a[0] == b[0] and a[1] < b[1]))
	var texts := {}
	for item: Array in entries:
		texts[_reward_text(item[3])] = true
	var shared := texts.size() == 1
	_shared_rewards.show_cost(tr("ui.dailies.per_quest") % texts.keys()[0] if shared else "")
	_shared.visible = not entries.is_empty()
	_done.visible = not entries.is_empty() and entries.all(
			func(item: Array) -> bool: return item[0] == 2)
	for item: Array in entries:
		_add_card(item[2], item[3], item[0], shared)


func _add_card(entry: Dictionary, data: Dictionary, rank: int, shared: bool) -> void:
	var id: String = entry["id"]
	var card := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = UiPalette.PANEL
	frame.border_color = UiPalette.PRIMARY if rank == 0 else UiPalette.PANEL_LIGHT
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(12)
	frame.set_content_margin_all(4)
	frame.content_margin_left = 8
	frame.content_margin_right = 8
	card.add_theme_stylebox_override(&"panel", frame)
	card.custom_minimum_size.y = CARD_HEIGHT
	card.mouse_filter = MOUSE_FILTER_PASS
	_quests.add_child(card)
	var row := HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 8)
	card.add_child(row)
	var icon := TextureRect.new()
	icon.texture = _goal_icon(data)
	icon.custom_minimum_size = Vector2(ICON_BOX, ICON_BOX)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	row.add_child(icon)
	var column := VBoxContainer.new()
	column.size_flags_horizontal = SIZE_EXPAND_FILL
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 2)
	row.add_child(column)
	var label := Label.new()
	label.theme_type_variation = &"SmallLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.text = tr("quest.%s.name" % id)
	column.add_child(label)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 8
	bar.max_value = data["goal"]
	bar.value = mini(entry["progress"], data["goal"])
	bar.theme_type_variation = &"HpBar" if rank != 1 else &"EnergyBar"
	column.add_child(bar)
	var rewards: CostLabel = null
	if not shared:
		rewards = CostLabel.new()
		_style_rewards(rewards)
		rewards.show_cost(_reward_text(data))
		column.add_child(rewards)
	var count := Label.new()
	count.theme_type_variation = &"SectionLabel"
	count.text = tr("ui.dailies.progress") % [mini(entry["progress"], data["goal"]), data["goal"]]
	count.visible = rank == 1
	row.add_child(count)
	var button := Button.new()
	button.custom_minimum_size = Vector2(132, 44)
	button.size_flags_vertical = SIZE_SHRINK_CENTER
	# Lets a finger drag scroll the screen.
	button.mouse_filter = Control.MOUSE_FILTER_PASS
	button.text = tr("ui.dailies.claimed" if entry["claimed"] else "ui.dailies.claim")
	button.disabled = rank != 0
	button.visible = rank == 0
	button.theme_type_variation = &"PrimaryButton"
	# The "!" of the Quêtes entry ends here: on the button that claims.
	var alert := Badge.attach_alert(button)
	alert.visible = rank == 0
	button.set_meta(&"alert", alert)
	button.pressed.connect(_claim.bind(id))
	row.add_child(button)
	if rank == 2:
		var check := Control.new()
		check.custom_minimum_size = Vector2(24, 24)
		check.size_flags_vertical = SIZE_SHRINK_CENTER
		check.tooltip_text = tr("ui.dailies.claimed")
		check.draw.connect(func() -> void:
			check.draw_polyline(PackedVector2Array([Vector2(4, 12), Vector2(10, 18), Vector2(20, 6)]),
					UiPalette.TEXT, 3.0))
		row.add_child(check)
		card.modulate.a = 0.6
	_rows[id] = {"card": card, "label": label, "count": count, "button": button,
			"rewards": rewards}

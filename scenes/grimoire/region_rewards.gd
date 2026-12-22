class_name RegionRewards
extends PanelContainer
## E10 #739: the regions of the Grimoire, one card each: name, percent, and a bar with a chest on
## each step: dark (to come), lit and beating (ready: a tap claims it), checked (received). A tap
## on another chest says what it holds. Display only: the rules belong to `GrimoireRewards`.

signal claim_requested(region: String, percent: int)
signal close_requested

enum Chest { LOCKED, READY, CLAIMED }

const CHEST_SIDE := 44.0
const CHEST_ICON := 24
const BAR_HEIGHT := 8.0
const BAND_WIDTH := 4
const LOCKED_TINT := Color(0.42, 0.38, 0.38)
const FLYING: Array[String] = ["currency_scales", "currency_awakening_shards"]

var _close := Button.new()
var _list := VBoxContainer.new()
var _buttons := {}  # "region_percent" -> Button
var _shares := {}  # region -> the percent label


func _init() -> void:
	var back := StyleBoxFlat.new()
	back.bg_color = UiPalette.BACKGROUND
	back.set_content_margin_all(8)
	add_theme_stylebox_override("panel", back)
	mouse_filter = MOUSE_FILTER_STOP
	var page := VBoxContainer.new()
	add_child(page)
	var head := HBoxContainer.new()
	page.add_child(head)
	_close.text = "×"
	_close.theme_type_variation = &"RoundButton"
	_close.custom_minimum_size = Vector2(48, 48)
	_close.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(_close)
	var title := Label.new()
	title.name = "Title"
	title.theme_type_variation = &"TitleLabel"
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(title)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 48
	head.add_child(spacer)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 6)
	scroll.add_child(_list)


func _ready() -> void:
	(find_child("Title", true, false) as Label).text = tr("ui.grimoire.regions")


## `footer` goes under the regions; it is kept from one refresh to the next.
## A region out of `open` is in the Mist: no name, no chest, no title (#808).
func show_regions(rewards: GrimoireRewards, state: PlayerState, footer: Control,
		open: PackedStringArray) -> void:
	if footer.get_parent() != _list:
		_list.add_child(footer)
	for child in _list.get_children():
		if child != footer:
			_list.remove_child(child)
			child.queue_free()
	_buttons.clear()
	_shares.clear()
	for region in rewards.regions():
		var card := _card(rewards, state, region, region in open)
		_list.add_child(card)
		_list.move_child(card, footer.get_index())


## The chest of a step, null when there is none.
func get_step_button(region: String, percent: int) -> Button:
	return _buttons.get("%s_%d" % [region, percent])


func get_close_button() -> Button:
	return _close


## The rewards of a step just paid fly from its chest to the percent of its region, with the coins.
func celebrate(region: String, percent: int) -> void:
	var audio := AudioDirector.of(self)
	if audio:
		audio.play_sfx(&"coins")
	var button := get_step_button(region, percent)
	await get_tree().process_frame
	if is_instance_valid(button) and _shares.has(region):
		for icon in FLYING:
			Motion.fly(UiIcons.texture(icon, 24), button.get_global_rect().get_center(), _shares[region])


static func state_of(rewards: GrimoireRewards, state: PlayerState, region: String,
		percent: int) -> Chest:
	if GrimoireRewards.is_claimed(state, region, percent):
		return Chest.CLAIMED
	return Chest.READY if rewards.is_ready(state, region, percent) else Chest.LOCKED


## What a step holds, in words.
func holds(rewards: GrimoireRewards, region: String, percent: int, chest: Chest) -> String:
	var reward := rewards.reward(region, percent)
	var lines := PackedStringArray()
	for currency: String in ["scales", "awakening_shards"]:
		if reward[currency] > 0:
			lines.append("%s : %d" % [tr("glossary.%s.title" % currency), reward[currency]])
	if percent == GrimoireRewards.STEPS[-1]:
		lines.append(tr("ui.title.chip") % TitleTag.name_of(Titles.REGION_PREFIX + region))
	if chest == Chest.CLAIMED:
		lines.append(tr("ui.grimoire.reward_claimed"))
	return "\n".join(lines)


func _card(rewards: GrimoireRewards, state: PlayerState, region: String, open: bool) -> Control:
	var card := PanelContainer.new()
	var box_style := StyleBoxFlat.new()
	box_style.bg_color = UiPalette.PANEL
	box_style.set_corner_radius_all(10)
	box_style.set_content_margin_all(6)
	box_style.content_margin_left = 10
	# The ground of the region, as a band on its card.
	box_style.border_color = FightBackdrop.COLORS[region]["light"] if open else UiPalette.MUTED
	box_style.border_width_left = BAND_WIDTH
	card.add_theme_stylebox_override("panel", box_style)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	card.add_child(box)
	var head := HBoxContainer.new()
	box.add_child(head)
	if not open:
		var mist := Label.new()
		mist.text = tr("ui.region.hidden_place")
		mist.theme_type_variation = &"SmallLabel"
		mist.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		box.add_child(mist)
	var name_label := Label.new()
	name_label.text = tr(Campaign.region_key(region, open))
	name_label.theme_type_variation = &"SectionLabel"
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(name_label)
	if not open:
		return card
	var completion := rewards.completion(state, region)
	var share := Label.new()
	share.text = "%d %%" % completion
	head.add_child(share)
	_shares[region] = share
	box.add_child(_track(rewards, state, region, completion))
	var title := Label.new()
	title.text = tr("ui.title.chip") % TitleTag.name_of(Titles.REGION_PREFIX + region)
	title.theme_type_variation = &"SmallLabel"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	box.add_child(title)
	return card


## The bar and the chests standing on it, the last one at its right end.
func _track(rewards: GrimoireRewards, state: PlayerState, region: String, completion: int) -> Control:
	var track := Control.new()
	track.custom_minimum_size.y = CHEST_SIDE
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.value = completion
	var fill := StyleBoxFlat.new()
	fill.bg_color = UiPalette.PRIMARY
	fill.set_corner_radius_all(4)
	bar.add_theme_stylebox_override("fill", fill)
	bar.anchor_right = 1.0
	bar.offset_right = -CHEST_SIDE / 2.0
	bar.offset_top = (CHEST_SIDE - BAR_HEIGHT) / 2.0
	bar.offset_bottom = bar.offset_top + BAR_HEIGHT
	track.add_child(bar)
	for percent in GrimoireRewards.STEPS:
		if rewards.reward(region, percent).is_empty():
			continue
		var button := _chest(rewards, state, region, percent)
		var at := percent / 100.0
		# The centre of the chest is at `at` of the bar, which stops half a chest early.
		button.anchor_left = at
		button.anchor_right = at
		button.offset_left = -CHEST_SIDE / 2.0 * (1.0 + at)
		button.offset_right = button.offset_left + CHEST_SIDE
		button.offset_bottom = CHEST_SIDE
		track.add_child(button)
		_buttons["%s_%d" % [region, percent]] = button
	return track


func _chest(rewards: GrimoireRewards, state: PlayerState, region: String, percent: int) -> Button:
	var chest := state_of(rewards, state, region, percent)
	var button := Button.new()
	button.icon = UiIcons.texture("mine_chest", CHEST_ICON)
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	button.tooltip_text = "%d %%" % percent
	button.set_meta(&"chest", chest)
	var frame := StyleBoxFlat.new()
	frame.bg_color = UiPalette.PRIMARY if chest == Chest.READY else UiPalette.BACKGROUND
	frame.border_color = UiPalette.GOLD if chest != Chest.LOCKED else UiPalette.PANEL_LIGHT
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(int(CHEST_SIDE / 2.0))
	for style: StringName in [&"normal", &"hover", &"pressed", &"focus"]:
		button.add_theme_stylebox_override(style, frame)
	if chest == Chest.LOCKED:
		for colour: StringName in [&"icon_normal_color", &"icon_hover_color", &"icon_pressed_color",
				&"icon_focus_color"]:
			button.add_theme_color_override(colour, LOCKED_TINT)
	elif chest == Chest.CLAIMED:
		var check := Line2D.new()
		check.points = PackedVector2Array([Vector2(22, 30), Vector2(29, 37), Vector2(41, 22)])
		check.width = 4.0
		check.default_color = UiPalette.GOLD
		button.add_child(check)
	else:
		button.ready.connect(Motion.pulse.bind(button))
	button.pressed.connect(func() -> void:
		if chest == Chest.READY:
			claim_requested.emit(region, percent)
		else:
			InfoTooltip.show_text(self, tr(Campaign.region_key(region, true)),
					"%d %%\n%s" % [percent, holds(rewards, region, percent, chest)]))
	return button

class_name DuosPage
extends Control
## The "Duos" page of the Grimoire (#800, mockup `duos.png`): how many duos have fought, then one
## card per hidden link. A duo seen (C3 §13) shows both monsters, the thread, its name and what it
## does; another one only the monsters owned (silhouettes otherwise), "? ? ?" and a line of its
## lore. Display only.

signal close_requested

const BANNER := "res://assets/sprites/ambiance/library.png"
const BANNER_HEIGHT := 144.0
const BANNER_CUT := 20.0
## The progress card starts under the title, over the foot of the library.
const HEADER_GAP := 76
const PORTRAIT := Vector2(64, 64)
const THREAD := Vector2(26, 32)
const CARD_HEIGHT := 88.0
const NAME_FONT := 18
## The title font sits tall: its lines are pulled together.
const NAME_LINE_SPACING := -5
const SIDE := 12

var _close := Button.new()
var _title := Label.new()
var _found := Label.new()
var _count := Label.new()
var _bar := ProgressBar.new()
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _cards := {}  # link id -> PanelContainer


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	var backdrop := PanelContainer.new()
	backdrop.theme_type_variation = &"PageBackdrop"
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var banner := ScreenBanner.new(BANNER)
	banner.crop(BANNER_HEIGHT, BANNER_CUT)
	add_child(banner)
	var margin := MarginContainer.new()
	for side: String in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, SIDE)
	add_child(margin)
	margin.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	margin.add_child(page)
	var head := HBoxContainer.new()
	head.custom_minimum_size.y = HEADER_GAP
	page.add_child(head)
	_close.text = "‹"
	_close.add_theme_font_size_override(&"font_size", 24)
	_close.theme_type_variation = &"RoundButton"
	_close.custom_minimum_size = Vector2(48, 48)
	_close.size_flags_vertical = SIZE_SHRINK_BEGIN
	_close.pressed.connect(func() -> void: close_requested.emit())
	head.add_child(_close)
	_title.theme_type_variation = &"TitleLabel"
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	_title.size_flags_vertical = SIZE_SHRINK_BEGIN
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	head.add_child(_title)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 48
	head.add_child(spacer)
	var progress := PanelContainer.new()
	progress.theme_type_variation = &"Card"
	page.add_child(progress)
	var box := VBoxContainer.new()
	progress.add_child(box)
	var line := HBoxContainer.new()
	box.add_child(line)
	_found.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(_found)
	line.add_child(_count)
	_bar.custom_minimum_size.y = 8
	_bar.show_percentage = false
	_bar.theme_type_variation = &"AmberBar"
	box.add_child(_bar)
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 8)
	_scroll.add_child(_list)


func _ready() -> void:
	_title.text = tr("ui.duos.title")
	_found.text = tr("ui.duos.found")


func show_duos(links: HiddenLinks, catalog: MonsterCatalog, state: PlayerState) -> void:
	for card in _list.get_children():
		_list.remove_child(card)
		card.queue_free()
	_cards.clear()
	var seen := state.get_duos_seen()
	# The duos found come first, each group in the order of the data.
	var ids := Array(links.ids())
	var ordered := ids.filter(func(id: String) -> bool: return id in seen) \
			+ ids.filter(func(id: String) -> bool: return not id in seen)
	for id: String in ordered:
		var card := _card(id, links.pair(id), catalog, state, id in seen)
		_list.add_child(card)
		_cards[id] = card
	var found := ids.filter(func(id: String) -> bool: return id in seen).size()
	_count.text = tr("ui.duos.count") % [found, ids.size()]
	_bar.max_value = ids.size()
	_bar.value = found
	_scroll.scroll_vertical = 0


func get_card(id: String) -> PanelContainer:
	return _cards.get(id)


func get_card_ids() -> Array:
	return _cards.keys()


## The name (or "? ? ?") and the line under it of the card of `id`.
func get_card_texts(id: String) -> Array:
	return _cards[id].find_children("*", "Label", true, false).map(
			func(label: Label) -> String: return label.text)


func get_count_text() -> String:
	return _count.text


func get_close_button() -> Button:
	return _close


## The first sentence of the lore of `id`, cut short.
func hint_of(id: String) -> String:
	return tr("ui.duos.hint") % tr("link.%s.lore" % id).get_slice(". ", 0).trim_suffix(".")


func _card(id: String, pair: PackedStringArray, catalog: MonsterCatalog, state: PlayerState,
		seen: bool) -> PanelContainer:
	var card := PanelContainer.new()
	card.theme_type_variation = &"HighlightCard" if seen else &"Card"
	card.custom_minimum_size.y = CARD_HEIGHT
	# A drag on a card scrolls the list.
	card.mouse_filter = MOUSE_FILTER_PASS
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	card.add_child(row)
	for i in 2:
		if i == 1:
			var gap: Control = DuoThread.new() if seen else Control.new()
			gap.custom_minimum_size = THREAD
			gap.mouse_filter = MOUSE_FILTER_IGNORE
			gap.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(gap)
		var portrait := MonsterPortrait.new()
		portrait.custom_minimum_size = PORTRAIT
		portrait.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(portrait)
		portrait.show_monster(pair[i], catalog.get_def(pair[i]).element,
				seen or state.owns(pair[i]))
	var texts := VBoxContainer.new()
	texts.size_flags_horizontal = SIZE_EXPAND_FILL
	texts.size_flags_vertical = SIZE_SHRINK_CENTER
	var space := Control.new()
	space.custom_minimum_size.x = 6
	row.add_child(space)
	row.add_child(texts)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", NAME_FONT)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.add_theme_constant_override(&"line_spacing", NAME_LINE_SPACING)
	title.text = tr("link.%s.name" % id) if seen else tr("ui.duos.unknown")
	if not seen:
		title.add_theme_color_override(&"font_color", UiPalette.TEXT_DIM)
	texts.add_child(title)
	var line := Label.new()
	line.theme_type_variation = &"SmallLabel"
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.text = tr("link.%s.duo" % id) if seen else hint_of(id)
	texts.add_child(line)
	return card

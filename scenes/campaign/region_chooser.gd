class_name RegionChooser
extends PanelContainer
## The choice of a region (#807): a card with the picture, levels and stars for each open one; the
## others stay in the Mist, "? ? ?" and a padlock. Under them, the shadows of the regions to come
## (#905). Display only.

signal chosen(region: String)
signal closed

const CARD := Vector2(336, 112)
## With the Titan's plate as a fourth line.
const CARD_WITH_PLATE := 152.0
const FOG := preload("res://assets/sprites/ambiance/fog.png")
## The band of a map picture shown on its card, in picture pixels.
const BAND := Rect2(0, 24, 180, 60)

var _cards := {}  # region -> {button, art, name, detail, bar, stars, lock, chest}
var _column := VBoxContainer.new()
var _back := Button.new()
var _list := VBoxContainer.new()
var _scroll := ScrollContainer.new()
var _peaks: ShadowRow
var _tundra: ShadowRow
var _current: Button


func _init() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	theme_type_variation = &"PageBackdrop"
	set_anchors_preset(PRESET_FULL_RECT)
	_column.add_theme_constant_override(&"separation", 10)
	add_child(_column)


## One card per region, in play order.
func setup(regions: PackedStringArray) -> void:
	var title := Label.new()
	title.text = tr("ui.region.choose_title")
	title.theme_type_variation = &"TitleLabel"
	_back.pressed.connect(func() -> void: closed.emit())
	ScreenTemplate.add_header(_column, title, _back)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL
	ScrollFade.attach(_scroll)
	_column.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"separation", 10)
	_scroll.add_child(_list)
	for region in regions:
		_list.add_child(_card(region))
	_peaks = ShadowRow.new("peaks")
	_tundra = ShadowRow.new("tundra")
	_list.add_child(_peaks)
	_list.add_child(_tundra)
	_tundra.show_line(tr("ui.region.shadow.tundra"))
	visibility_changed.connect(_show_current)
	var footer := Label.new()
	footer.text = tr("ui.region.footer")
	footer.theme_type_variation = &"SmallLabel"
	footer.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_column.add_child(footer)


## An open region: its name, levels won and stars.
func show_open(region: String, region_name: String, won: int, levels: int, stars: int,
		most: int, current: bool) -> void:
	var card: Dictionary = _cards[region]
	var picture := AtlasTexture.new()
	picture.atlas = load(LevelPath.MAPS[region])
	picture.region = BAND
	card["art"].texture = picture
	card["name"].text = region_name
	card["detail"].text = tr("ui.region.levels") % [won, levels]
	card["bar"].max_value = most
	card["bar"].value = stars
	card["stars"].text = tr("ui.campaign.stars") % [stars, most]
	card["line"].show()
	card["lock"].hide()
	if current:
		_current = card["button"]
	_frame(card["button"], UiPalette.PRIMARY if current else UiPalette.PANEL_LIGHT)


## What the first shadow says: what lifts it, then that it holds, the last Titan beaten.
func show_shadows(last_beaten: bool) -> void:
	_peaks.show_line(tr("ui.region.shadow.holds" if last_beaten else "ui.region.shadow.peaks"))


func get_shadows() -> Array[ShadowRow]:
	return [_peaks, _tundra]


## The list opens with the current region at the top, or on its end when that is higher.
func _show_current() -> void:
	if not is_visible_in_tree() or _current == null:
		return
	await get_tree().process_frame
	_scroll.scroll_vertical = int(_current.position.y)


## A region in the Mist: only what `condition` says.
func show_hidden(region: String, condition: String) -> void:
	var card: Dictionary = _cards[region]
	card["art"].texture = FOG
	card["name"].text = tr(Campaign.HIDDEN_REGION_KEY)
	card["detail"].text = condition
	card["line"].hide()
	card["lock"].show()
	card["chest"].hide()
	set_titan_plate(region, 0)
	_frame(card["button"], UiPalette.PANEL_LIGHT, true)


## The « Niveau max +n » plate on a region whose Titan would help; 0 takes it away.
func set_titan_plate(region: String, step: int) -> void:
	_cards[region]["plate"].show_step(step)
	_cards[region]["button"].custom_minimum_size.y = CARD_WITH_PLATE if step > 0 else CARD.y


func get_titan_plate(region: String) -> TitanPlate:
	return _cards[region]["plate"]


## A dot on the card of a region whose star chest waits.
func set_chest_ready(region: String, ready: bool) -> void:
	_cards[region]["chest"].visible = ready


func has_chest_dot(region: String) -> bool:
	return _cards[region]["chest"].visible


func get_button(region: String) -> Button:
	return _cards[region]["button"]


func get_card_text(region: String) -> String:
	var card: Dictionary = _cards[region]
	return "%s\n%s" % [card["name"].text, card["detail"].text]


func _card(region: String) -> Button:
	var button := Button.new()
	button.custom_minimum_size = CARD
	button.clip_contents = true
	button.mouse_filter = MOUSE_FILTER_PASS
	button.pressed.connect(func() -> void: chosen.emit(region))
	var art := TextureRect.new()
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_fill(button, art, 3)
	_fill(button, shade(), 3)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 4)
	_fill(button, column, 14)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.add_theme_font_size_override(&"font_size", 20)
	title.clip_text = true
	column.add_child(title)
	var detail := Label.new()
	detail.theme_type_variation = &"SmallLabel"
	detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail.custom_minimum_size.x = 240
	detail.size_flags_horizontal = SIZE_SHRINK_BEGIN
	column.add_child(detail)
	var line := HBoxContainer.new()
	line.add_theme_constant_override(&"separation", 8)
	column.add_child(line)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.theme_type_variation = &"EnergyBar"
	bar.custom_minimum_size = Vector2(120, 8)
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	line.add_child(bar)
	var stars := Label.new()
	stars.theme_type_variation = &"SmallLabel"
	line.add_child(stars)
	var lock := TextureRect.new()
	lock.texture = UiIcons.texture("lock", 24)
	lock.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	lock.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	lock.offset_left = -48
	lock.offset_right = -16
	lock.offset_top = -16
	lock.offset_bottom = 16
	lock.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(lock)
	var plate := TitanPlate.new()
	plate.size_flags_horizontal = SIZE_SHRINK_BEGIN
	plate.hide()
	column.add_child(plate)
	for node: Control in [art, column, title, detail, line, bar, stars]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
	_cards[region] = {"button": button, "art": art, "name": title, "detail": detail,
			"line": line, "bar": bar, "stars": stars, "lock": lock, "plate": plate,
			"chest": Badge.attach_alert(button)}
	return button


## The dark left side of a card, under its text. An `end` under 1 is the share of the width where it
## is gone.
static func shade(end := 1.0) -> TextureRect:
	var gradient := Gradient.new()
	# Dark up to the end of the stars text: the pictures hold bright sand (contrast 4.5:1).
	gradient.offsets = PackedFloat32Array([0.0, 0.75 * end, end])
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0.75), Color(0, 0, 0, 0.62),
			Color(0, 0, 0, 0.15 if end >= 1.0 else 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	var shadow := TextureRect.new()
	shadow.texture = texture
	shadow.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shadow.mouse_filter = MOUSE_FILTER_IGNORE
	return shadow


static func _fill(parent: Control, child: Control, margin: int) -> void:
	child.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, margin)
	parent.add_child(child)


## Wood for an open region, with a line of `border` under its face; stone for one in the Mist.
static func _frame(button: Button, border: Color, hidden := false) -> void:
	button.theme_type_variation = &"StoneButton" if hidden else &"CardButton"
	var band := button.get_node_or_null(^"Band") as ColorRect
	if band == null:
		band = ColorRect.new()
		band.name = "Band"
		band.mouse_filter = Control.MOUSE_FILTER_IGNORE
		band.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
		band.offset_left = 8
		band.offset_right = -8
		band.offset_top = -12
		band.offset_bottom = -8
		button.add_child(band)
	band.color = border
	band.visible = not hidden


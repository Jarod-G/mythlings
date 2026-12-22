class_name LostEchoesScreen
extends Control
## "Les Échos perdus" (E17-12, #732): one tower scrolling over a night sky, the summit and its chest
## on top, under a parchment line saying the rule of the week and what the chest holds. A tap on the current floor, or the main button, asks
## for the placement. All rules are the core `LostEchoes`'. Display only.

## "Back": to the Événements tab.
signal back_requested
## The placement for the current floor.
signal place_requested

const SKY := preload("res://assets/sprites/ambiance/tower_sky.png")
## The summit picture at 2x.
const SUMMIT := preload("res://assets/sprites/ambiance/tower_top.png")
const SUMMIT_SIZE := Vector2(360, 144)

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _rules: LostEchoes
var _catalog: MonsterCatalog
var _back := Button.new()
var _modifier := Label.new()
var _chest := HFlowContainer.new()
var _scroll := ScrollContainer.new()
var _floors := VBoxContainer.new()
var _fight := Button.new()
var _rows: Array[EchoFloor] = []  # index = floor - 1


func _init() -> void:
	set_anchors_preset(PRESET_FULL_RECT)
	clip_contents = true
	add_child(AmbiancePicture.new(SKY))
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = "ui.lost_echoes.title"
	title.add_theme_font_size_override("font_size", 24)
	ScreenTemplate.apply(layout, title, _back)
	_back.pressed.connect(func() -> void: back_requested.emit())
	var parchment := PanelContainer.new()
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PARCHMENT
	box.border_color = UiPalette.FRAME
	box.set_border_width_all(3)
	box.set_corner_radius_all(12)
	box.set_content_margin_all(6)
	parchment.add_theme_stylebox_override(&"panel", box)
	layout.add_child(parchment)
	var words := VBoxContainer.new()
	words.add_theme_constant_override(&"separation", 2)
	parchment.add_child(words)
	var rule := HBoxContainer.new()
	rule.alignment = BoxContainer.ALIGNMENT_CENTER
	rule.add_theme_constant_override(&"separation", 4)
	words.add_child(rule)
	var icon := TextureRect.new()
	icon.texture = UiIcons.texture("mode_echo", 24)
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rule.add_child(icon)
	_ink(_modifier)
	rule.add_child(_modifier)
	# Wraps rather than widening the screen when the chest pays much.
	_chest.alignment = FlowContainer.ALIGNMENT_CENTER
	_chest.add_theme_constant_override(&"h_separation", 8)
	words.add_child(_chest)
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# The tower is as wide as the screen: it takes back the layout's side margins.
	var edges := MarginContainer.new()
	edges.size_flags_vertical = SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		edges.add_theme_constant_override("margin_%s" % side, -int(ScreenTemplate.MARGIN))
	layout.add_child(edges)
	edges.add_child(_scroll)
	_floors.size_flags_horizontal = SIZE_EXPAND | SIZE_SHRINK_CENTER
	_floors.add_theme_constant_override(&"separation", 0)
	_scroll.add_child(_floors)
	_fight.custom_minimum_size = Vector2(0, 56)
	_fight.pressed.connect(func() -> void: place_requested.emit())
	layout.add_child(_fight)
	ScreenTemplate.pin_primary(layout, [_fight])


## Call once.
func setup(loader: DataLoader) -> void:
	_rules = LostEchoes.load_from(loader)
	_catalog = MonsterCatalog.load_from(loader)


func show_state(state: PlayerState) -> void:
	var view := _rules.view(state, GameDay.of(clock.call()))
	var current: int = view["floor"] + 1
	var done := current > _rules.floor_count()
	_modifier.text = tr("ui.lost_echoes.banner") % tr(_rules.modifier_of(view["week"])["name_key"])
	_show_chest(done)
	_clear(_floors)
	_rows.clear()
	_rows.resize(_rules.floor_count())
	_floors.add_child(_summit())
	for number in range(_rules.floor_count(), 0, -1):
		var row := _floor_row(_rules.floor_at(number), current)
		_rows[number - 1] = row
		_floors.add_child(row)
	_fight.disabled = done
	_fight.text = tr("ui.lost_echoes.done") if done else tr("ui.lost_echoes.fight") % current
	if not done:
		_scroll_to.call_deferred(_rows[current - 1])


func get_modifier_text() -> String:
	return _modifier.text


func get_fight_button() -> Button:
	return _fight


func get_back_button() -> Button:
	return _back


func get_floor_button(number: int) -> EchoFloor:
	return _rows[number - 1]


func get_floor_count() -> int:
	return _rows.size()


func _scroll_to(row: Control) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(row):
		# In the middle: the cleared floors show under it.
		_scroll.scroll_vertical = int(row.position.y - (_scroll.size.y - row.size.y) / 2.0)


func _show_chest(taken: bool) -> void:
	_clear(_chest)
	var label := Label.new()
	_ink(label)
	label.text = tr("ui.lost_echoes.chest_taken" if taken else "ui.lost_echoes.chest")
	_chest.add_child(label)
	var rewards: Dictionary = _rules.floor_at(_rules.floor_count())["rewards"]
	for currency: String in rewards:
		var pay := HBoxContainer.new()
		pay.add_theme_constant_override(&"separation", 2)
		_chest.add_child(pay)
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture("currency_" + currency, 16)
		icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		pay.add_child(icon)
		var amount := Label.new()
		_ink(amount)
		amount.text = "+%s" % NumberFormat.compact(rewards[currency])
		pay.add_child(amount)


func _floor_row(data: Dictionary, current: int) -> EchoFloor:
	var number: int = data["floor"]
	var kind := EchoFloor.Kind.CURRENT
	if number != current:
		kind = EchoFloor.Kind.CLEARED if number < current else EchoFloor.Kind.AHEAD
	var row := EchoFloor.new(kind)
	var title: String = tr("ui.lost_echoes.floor") % [number, data["enemy_level"]]
	if kind == EchoFloor.Kind.CLEARED:
		title += " · " + tr("ui.lost_echoes.cleared")
	row.build(title, data["enemies"].map(func(enemy: Dictionary) -> Dictionary:
		return {"monster_id": enemy["monster_id"],
				"element": _catalog.get_def(enemy["monster_id"]).element}))
	row.pressed.connect(func() -> void: place_requested.emit())
	return row


func _summit() -> TextureRect:
	var summit := TextureRect.new()
	summit.texture = SUMMIT
	summit.custom_minimum_size = SUMMIT_SIZE
	summit.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	summit.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	summit.mouse_filter = MOUSE_FILTER_IGNORE
	return summit


## Dark ink on parchment: the theme's outline and shadow would smear it.
static func _ink(label: Label) -> void:
	label.theme_type_variation = &"SmallLabel"
	label.add_theme_color_override(&"font_color", UiPalette.EDGE)
	label.add_theme_constant_override(&"outline_size", 0)
	label.add_theme_color_override(&"font_shadow_color", Color.TRANSPARENT)


static func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()

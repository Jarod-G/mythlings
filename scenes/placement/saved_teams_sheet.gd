class_name SavedTeamsSheet
extends ColorRect
## "Mes équipes" (#748): the war tent over the placement screen, one tall card per saved team with
## its standard, its power and its monsters. A tap on a card loads it; "..." opens replace, rename
## and free in a bottom sheet. Replacing and freeing ask first. Display only: the screen loads a
## team and `main.gd` stores the changes.

## The player wants `units` (C1 units with their cell and orders) stored under `team_name` in `slot`;
## no unit frees it.
signal slot_changed(slot: int, team_name: String, units: Array)
signal load_requested(units: Array)

const BANNER := "res://assets/sprites/ambiance/war.png"
const PENNANTS := "res://assets/sprites/ambiance/pennants.png"
const PENNANT_SIZE := Vector2(24, 32)
## One per slot, the colours of the standards.
const TINTS: Array[Color] = [Color("7a2b22"), Color("24476e"), Color("2f5a2c")]
const CARD_HEIGHT := 122
const HEADER_HEIGHT := 176
const PORTRAIT := Vector2(48, 48)
## As on the approved mockup; a name too wide takes the small one.
const NAME_FONT_SIZES: Array[int] = [24, 16]
## Room for a name on a card, between the standard and "...".
const NAME_WIDTH := 216.0
## Red text of "Libérer l'étendard" on its dark row (contrast above 4.5:1).
const DANGER_TEXT := Color("f6757a")

var _slots: Array = []
var _current: Array = []
var _elements := {}
var _powers := {}
var _cards := VBoxContainer.new()
var _options: ColorRect
var _ask: GamePopup
var _entry: LineEdit


func _init() -> void:
	color = UiPalette.BACKGROUND
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	hide()


func _ready() -> void:
	add_child(ScreenBanner.new(BANNER, -24.0))
	var layout := VBoxContainer.new()
	add_child(layout)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = tr("ui.teams.title")
	var back := Button.new()
	back.name = "back"
	back.pressed.connect(close)
	ScreenTemplate.apply(layout, title, back)
	var gap := Control.new()
	gap.custom_minimum_size.y = HEADER_HEIGHT - 72
	gap.mouse_filter = MOUSE_FILTER_IGNORE
	layout.add_child(gap)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	layout.add_child(scroll)
	_cards.size_flags_horizontal = SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 10)
	scroll.add_child(_cards)
	var hint := GamePopup.make_line(&"SmallLabel")
	hint.text = tr("ui.teams.hint")
	layout.add_child(hint)


## `slots` as `PlayerState.get_saved_teams`, `current` the units on the grid now.
func show_slots(slots: Array, current: Array, elements: Dictionary, powers: Dictionary) -> void:
	_slots = slots
	_current = current
	_elements = elements
	_powers = powers
	_close_ask()
	close_options()
	for child in _cards.get_children():
		_cards.remove_child(child)
		child.queue_free()
	for slot in _slots.size():
		_cards.add_child(_card(slot) if _slots[slot] != null else _free_card(slot))
	show()


## Closes the question, then the options, then the sheet itself: what "back" does.
func close() -> void:
	if _ask:
		_close_ask()
	elif _options:
		close_options()
	else:
		hide()


## The name shown for `slot`: a slot restored from the cloud only kept its number.
static func name_in(slots: Array, slot: int) -> String:
	var stored: String = slots[slot]["name"] if slots[slot] != null else ""
	if stored in ["", str(slot + 1)]:
		return TranslationServer.translate("ui.teams.default") % (slot + 1)
	return stored


func name_of(slot: int) -> String:
	return name_in(_slots, slot)


## The slot holding the team of `current` (same monsters on the same cells), or -1.
static func slot_in_place(slots: Array, current: Array) -> int:
	var cells := _cells_of(current)
	for slot in slots.size():
		if slots[slot] != null and not cells.is_empty() and _cells_of(slots[slot]["units"]) == cells:
			return slot
	return -1


## The standard of `slot`.
static func pennant(slot: int, scale_by := 2) -> TextureRect:
	var atlas := AtlasTexture.new()
	atlas.atlas = load(PENNANTS)
	atlas.region = Rect2(Vector2(PENNANT_SIZE.x * (slot % TINTS.size()), 0), PENNANT_SIZE)
	var picture := TextureRect.new()
	picture.texture = atlas
	picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.custom_minimum_size = PENNANT_SIZE * scale_by
	picture.size = picture.custom_minimum_size
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	return picture


## The card of `slot`: a tap loads it, or saves the grid into a free one.
func get_card(slot: int) -> Button:
	return _cards.get_child(slot)


func get_more_button(slot: int) -> Button:
	return get_card(slot).find_child("more", true, false)


func is_in_place(slot: int) -> bool:
	return slot == slot_in_place(_slots, _current)


## The buttons of the open options sheet: "save", "rename", "empty".
func get_option(action: String) -> Button:
	return _options.find_child(action, true, false) if _options else null


func get_popup() -> GamePopup:
	return _ask


func get_name_entry() -> LineEdit:
	return _entry


func open_options(slot: int) -> void:
	close_options()
	_options = ColorRect.new()
	_options.color = GamePopup.DIM
	_options.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_options.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			close_options())
	add_child(_options)
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	card.grow_vertical = GROW_DIRECTION_BEGIN
	_options.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	card.add_child(column)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	column.add_child(head)
	head.add_child(pennant(slot))
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = name_of(slot)
	title.clip_text = true
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(title)
	_add_option(column, "save", tr("ui.teams.replace"), tr("ui.teams.replace_hint"),
			_save.bind(slot), &"PrimaryButton").disabled = _current.is_empty()
	_add_option(column, "rename", tr("ui.teams.rename"),
			tr("ui.teams.rename_hint") % PlayerState.SAVED_TEAM_NAME_MAX, _rename.bind(slot))
	_add_option(column, "empty", tr("ui.teams.empty"), tr("ui.teams.empty_hint"),
			_empty.bind(slot), &"", DANGER_TEXT)


func close_options() -> void:
	if _options:
		remove_child(_options)
		_options.queue_free()
		_options = null


static func _cells_of(units: Array) -> Array:
	var cells: Array = units.map(func(unit: Dictionary) -> String:
		return "%s:%d:%d" % [unit["monster_id"], int(unit["row"]), int(unit["col"])])
	cells.sort()
	return cells


## A card button: a tinted panel whose whole surface is the touch target.
func _card_button(slot: int, edge: Color, width: int) -> Button:
	var button := Button.new()
	button.custom_minimum_size = Vector2(0, CARD_HEIGHT)
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PANEL
	box.border_color = edge
	box.set_border_width_all(width)
	box.set_corner_radius_all(10)
	for state: String in ["normal", "hover", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(state, box)
	var wash := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(TINTS[slot % TINTS.size()], 0.55),
			Color(TINTS[slot % TINTS.size()], 0.0)])
	var texture := GradientTexture2D.new()
	texture.gradient = gradient
	wash.texture = texture
	wash.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	wash.mouse_filter = MOUSE_FILTER_IGNORE
	wash.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_KEEP_SIZE, width)
	button.add_child(wash)
	return button


func _card(slot: int) -> Button:
	var here := is_in_place(slot)
	var button := _card_button(slot, UiPalette.PRIMARY if here else UiPalette.MUTED, 2)
	button.pressed.connect(func() -> void:
		hide()
		load_requested.emit(_slots[slot]["units"].duplicate(true)))
	var standard := pennant(slot)
	standard.position = Vector2(10, 0)
	button.add_child(standard)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = name_of(slot)
	title.clip_text = true
	_place(button, title, 68, 4, -60, 40)
	_fit_name(title)
	var power := 0
	var line := HBoxContainer.new()
	line.mouse_filter = MOUSE_FILTER_IGNORE
	line.alignment = BoxContainer.ALIGNMENT_CENTER
	line.add_theme_constant_override("separation", 6)
	for unit: Dictionary in _slots[slot]["units"]:
		var id: String = unit["monster_id"]
		power += int(_powers.get(id, 0))
		var portrait := MonsterPortrait.new()
		portrait.custom_minimum_size = PORTRAIT
		var shadow := Panel.new()
		shadow.add_theme_stylebox_override("panel", _shadow_box())
		shadow.mouse_filter = MOUSE_FILTER_IGNORE
		shadow.show_behind_parent = true
		shadow.position = Vector2(6, PORTRAIT.y - 8)
		shadow.size = Vector2(PORTRAIT.x - 12, 8)
		portrait.add_child(shadow)
		line.add_child(portrait)
		portrait.show_monster(id, _elements.get(id, ""), true)
	_place(button, line, 8, 70, -8, 48)
	var state := Label.new()
	state.theme_type_variation = &"SmallLabel"
	var amount := NumberFormat.compact(power)
	state.text = tr("ui.teams.in_place") % amount if here else tr("ui.team.power") % amount
	if here:
		var chip := StyleBoxFlat.new()
		chip.bg_color = UiPalette.PRIMARY
		chip.set_corner_radius_all(10)
		chip.content_margin_left = 8
		chip.content_margin_right = 8
		state.add_theme_stylebox_override("normal", chip)
		state.add_theme_color_override("font_color", UiPalette.PRIMARY_TEXT)
		state.add_theme_constant_override("outline_size", 0)
	state.position = Vector2(70, 44)
	state.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(state)
	var more := Button.new()
	more.name = "more"
	more.text = "..."
	more.tooltip_text = tr("ui.teams.more")
	more.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	more.offset_left = -56
	more.offset_right = -8
	more.offset_top = 8
	more.offset_bottom = 56
	more.pressed.connect(open_options.bind(slot))
	button.add_child(more)
	return button


## A free slot: dashed, "+" keeps the team on the grid there at once.
func _free_card(slot: int) -> Button:
	var button := _card_button(slot, Color.TRANSPARENT, 0)
	button.disabled = _current.is_empty()
	button.pressed.connect(_save.bind(slot))
	button.draw.connect(func() -> void:
		var area := Rect2(Vector2.ONE, button.size - Vector2.ONE * 2)
		var corners := [area.position, Vector2(area.end.x, area.position.y), area.end,
				Vector2(area.position.x, area.end.y)]
		for i in 4:
			button.draw_dashed_line(corners[i], corners[(i + 1) % 4], UiPalette.MUTED, 2.0, 6.0))
	var standard := pennant(slot)
	standard.position = Vector2(10, 0)
	standard.modulate.a = 0.45
	button.add_child(standard)
	var title := Label.new()
	title.theme_type_variation = &"TitleLabel"
	title.text = tr("ui.teams.free")
	title.clip_text = true
	_place(button, title, 68, 24, -60, 40)
	_fit_name(title)
	var hint := Label.new()
	hint.theme_type_variation = &"SmallLabel"
	hint.text = tr("ui.teams.free_hint")
	_place(button, hint, 68, 68, -8, 20)
	var plus := Label.new()
	plus.theme_type_variation = &"TitleLabel"
	plus.text = "+"
	plus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plus.set_anchors_and_offsets_preset(PRESET_CENTER_RIGHT)
	plus.offset_left = -56
	plus.offset_right = -8
	plus.offset_top = -40
	plus.offset_bottom = 0
	plus.mouse_filter = MOUSE_FILTER_IGNORE
	button.add_child(plus)
	return button


## The largest crisp size at which `label`, already on its card, shows whole.
func _fit_name(label: Label) -> void:
	var font := label.get_theme_font("font")
	for font_size in NAME_FONT_SIZES:
		label.add_theme_font_size_override("font_size", font_size)
		if font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x <= NAME_WIDTH:
			return


## `child` across `parent` from `left` to `right` (counted from the right edge), at `top`.
func _place(parent: Control, child: Control, left: int, top: int, right: int, height: int) -> void:
	child.set_anchors_preset(PRESET_TOP_WIDE)
	child.offset_left = left
	child.offset_right = right
	child.offset_top = top
	child.offset_bottom = top + height
	child.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(child)


func _shadow_box() -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.4)
	box.set_corner_radius_all(4)
	return box


func _add_option(parent: Control, action: String, text: String, hint: String, call: Callable,
		variation := &"", ink := Color.TRANSPARENT) -> Button:
	var button := Button.new()
	button.name = action
	button.theme_type_variation = variation
	button.custom_minimum_size = Vector2(0, 64)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 0)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_KEEP_SIZE, 16)
	column.offset_top = 0
	column.offset_bottom = 0
	for pair: Array in [[text, &""], [hint, &"SmallLabel"]]:
		var label := Label.new()
		label.text = pair[0]
		label.theme_type_variation = pair[1]
		if variation == &"PrimaryButton":
			label.add_theme_color_override("font_color", UiPalette.PRIMARY_TEXT)
			label.add_theme_constant_override("outline_size", 0)
		elif ink.a > 0.0:
			label.add_theme_color_override("font_color", ink)
		column.add_child(label)
	button.add_child(column)
	button.pressed.connect(call)
	parent.add_child(button)
	return button


func _save(slot: int) -> void:
	var team_name := name_of(slot)
	var store := func() -> void: slot_changed.emit(slot, team_name, _current.duplicate(true))
	if _slots[slot] == null:
		store.call()
		return
	_confirm(slot, "ui.teams.replace_ask", "ui.teams.replace", store)


func _empty(slot: int) -> void:
	_confirm(slot, "ui.teams.empty_ask", "ui.teams.empty_yes",
			func() -> void: slot_changed.emit(slot, "", []))


func _rename(slot: int) -> void:
	_open_ask(GamePopup.Place.TOP, tr("ui.teams.rename_title"))
	_entry = LineEdit.new()
	_entry.max_length = PlayerState.SAVED_TEAM_NAME_MAX
	_entry.text = name_of(slot)
	_entry.custom_minimum_size.y = 48
	_ask.add_content(_entry)
	var ok := _ask.add_button(tr("ui.teams.ok"), true)
	var units: Array = _slots[slot]["units"].duplicate(true)
	ok.pressed.connect(func() -> void:
		var team_name := _entry.text.strip_edges()
		_close_ask()
		slot_changed.emit(slot, team_name, units))
	_entry.text_changed.connect(func(text: String) -> void: ok.disabled = text.strip_edges() == "")
	_ask.add_button(tr("ui.teams.cancel")).pressed.connect(_close_ask)


## Asks before `action` on the team of `slot`, headed by its name.
func _confirm(slot: int, question_key: String, yes_key: String, action: Callable) -> void:
	_open_ask(GamePopup.Place.CENTER, name_of(slot))
	var line := GamePopup.make_line()
	line.text = tr(question_key)
	_ask.add_content(line)
	var yes := _ask.add_button(tr(yes_key), true)
	# Emptying destroys a saved team: red, as in the sheet.
	if yes_key == "ui.teams.empty_yes":
		yes.theme_type_variation = &"DangerButton"
	yes.pressed.connect(func() -> void:
		_close_ask()
		action.call())
	_ask.add_button(tr("ui.teams.cancel")).pressed.connect(_close_ask)


func _open_ask(place: GamePopup.Place, title: String) -> void:
	_close_ask()
	_ask = GamePopup.new(place)
	_ask.set_title(title)
	add_child(_ask)


func _close_ask() -> void:
	if _ask:
		remove_child(_ask)
		_ask.queue_free()
		_ask = null
		_entry = null

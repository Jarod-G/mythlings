class_name AtelierScreen
extends Control
## The Atelier on a workbench (#1000): the forge scene with the picked item on the bench, four
## tools, five slots, the cards of the slot, the parchment and one honey button. The collection
## book opens from the header. Display only: every rule and number comes from StorytellerGear.

signal closed
## The player wants to farm `currency`.
signal source_requested(currency: String)
## The gear changed.
signal gear_changed

const TOOLS: Array[String] = ["craft", "fuse", "forge", "recycle"]
const COLLECTION := "collection"
const ALL := "all"
const SCENE := "res://assets/sprites/ambiance/bench.png"
## Where the item rests, in rows of the scene at 2x, and the height the scene then needs under it.
const BENCH_Y := 214.0
const SCENE_SIZE := Vector2(360, 264)
## In the picture's own pixels: a patch of plain wall, and the top row of the chimney.
const WALL := Rect2(0, 0, 45, 15)
const FLUE := Rect2(58, 0, 64, 1)
## Under this height the parchment drops the name and "Idéal pour".
const SHORT_HEIGHT := 620.0
const TITLE_SIZE := 28
const TOOL_HEIGHT := 48
const SLOT_HEIGHT := 48
const BUTTON_HEIGHT := 48
const PARCHMENT_SHORT := 162.0
const PARCHMENT_TALL := 184.0
## Of the next row of cards, when there is one.
const SLIVER := 14.0
const HALO_SIZE := 200.0
const HALO_WARM := Color("f7a440")
## Columns of the card grid.
const COLUMNS := 3

## Current Unix time in seconds, given by the owner.
var clock: Callable = func() -> int: return int(Time.get_unix_time_from_system())

var _state: PlayerState
var _rules: StorytellerGear
var _power: TeamPower
var _tool := "craft"
var _slot: String = PlayerState.GEAR_SLOTS[0]
var _picked := ""  # key of the picked card
var _result := ""  # key of the item just made, shown until "Continuer"
var _result_by := ""
var _actions := {}  # key -> {action, why, cost, source}
var _frames := {}  # key -> the card
var _popup: GamePopup
var _chips := {}  # currency -> CurrencyChip
var _tool_buttons := {}  # tool -> Button
var _slot_buttons := {}  # slot -> Button
var _picture := TextureRect.new()
var _wall := Control.new()  # the scene's wall, up to the top of the screen
var _halo := TextureRect.new()
var _floor := ColorRect.new()  # hides the scene under the tools
var _bench := PixelArt.new(3.0)
var _title := Label.new()
var _book := Button.new()
var _column := VBoxContainer.new()
var _pills := HBoxContainer.new()
var _stage := Control.new()
var _fuse_all_button := Button.new()
var _tools_row := HBoxContainer.new()
var _slots_row := HBoxContainer.new()
var _filter := FilterChips.new()
var _scroll := ScrollContainer.new()
var _list := GridContainer.new()
var _parchment: AtelierParchment
var _buttons := HBoxContainer.new()
var _action := Button.new()
var _verb := Label.new()
var _price := CostLabel.new()
var _continue := Button.new()
var _show := AtelierShow.new()


func setup(loader: DataLoader) -> void:
	_rules = StorytellerGear.load_from(loader)
	var tables := {}
	for table: String in ["monsters", "skills", "balance", "awakening", "relic_stats"]:
		tables[table] = loader.load_table(table)
	_power = TeamPower.new(loader, tables)
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	var background := ColorRect.new()
	background.color = UiPalette.BACKGROUND
	background.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	# Up under the status bar, where the Conteur page behind would show.
	background.offset_top = -SafeArea.BLEED
	add_child(background)
	_wall.mouse_filter = MOUSE_FILTER_IGNORE
	_wall.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_wall.draw.connect(_draw_wall)
	add_child(_wall)
	_picture.texture = load(SCENE)
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = MOUSE_FILTER_IGNORE
	_picture.size = SCENE_SIZE
	add_child(_picture)
	_add_bench()
	_floor.color = UiPalette.BACKGROUND
	_floor.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_floor)
	_column.set_anchors_and_offsets_preset(PRESET_FULL_RECT, PRESET_MODE_MINSIZE, int(ScreenTemplate.MARGIN))
	_column.add_theme_constant_override(&"separation", 4)
	add_child(_column)
	_pills.alignment = BoxContainer.ALIGNMENT_CENTER
	_pills.add_theme_constant_override(&"separation", 8)
	_column.add_child(_pills)
	for currency: String in ["gold", "cloth", "mist_thread"]:
		var chip := CurrencyChip.new()
		_pills.add_child(chip)
		_chips[currency] = chip
	_stage.size_flags_vertical = SIZE_EXPAND_FILL
	_stage.mouse_filter = MOUSE_FILTER_IGNORE
	_stage.resized.connect(_place_scene)
	_column.add_child(_stage)
	_add_tools()
	_add_slots()
	_column.add_child(_filter)
	_filter.add_chip(ALL, tr("ui.atelier.all"))
	for slot: String in PlayerState.GEAR_SLOTS:
		_filter.add_chip(slot, tr("ui.atelier.slot.%s" % slot))
	_filter.chosen.connect(func(_id: String) -> void: _refresh())
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_column.add_child(_scroll)
	_list.size_flags_horizontal = SIZE_EXPAND_FILL
	_list.add_theme_constant_override(&"h_separation", 6)
	_list.add_theme_constant_override(&"v_separation", 6)
	_scroll.add_child(_list)
	_parchment = AtelierParchment.new(_rules)
	_column.add_child(_parchment)
	_add_buttons()
	_buttons.custom_minimum_size.y = BUTTON_HEIGHT
	var back := Button.new()
	back.pressed.connect(go_back)
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override(&"font_size", TITLE_SIZE)
	_book.name = "Book"
	_book.custom_minimum_size = Vector2(48, 48)
	_book.icon = UiIcons.texture("nav_grimoire", 24)
	_book.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_book.tooltip_text = tr("ui.atelier.tab.collection")
	_book.accessibility_name = tr("ui.atelier.tab.collection")
	_book.pressed.connect(open_tab.bind(COLLECTION))
	ScreenTemplate.add_header(_column, _title, back, _book)
	add_child(_show)
	_show.finished.connect(_end_show)
	resized.connect(func() -> void:
		if _state and visible:
			_refresh())


func _add_bench() -> void:
	var gradient := Gradient.new()
	gradient.set_color(0, Color(1, 1, 1, 0.55))
	gradient.set_color(1, Color(1, 1, 1, 0))
	var glow := GradientTexture2D.new()
	glow.gradient = gradient
	glow.fill = GradientTexture2D.FILL_RADIAL
	glow.fill_from = Vector2(0.5, 0.5)
	glow.fill_to = Vector2(1.0, 0.5)
	_halo.texture = glow
	_halo.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_halo.size = Vector2(HALO_SIZE, HALO_SIZE * 0.8)
	_halo.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_halo)
	_bench.name = "Bench"
	_bench.size = Vector2(96, 96)
	add_child(_bench)


## The item rests on the bench of the scene, just above the tools. On a short screen the front of
## the bench runs under them, to leave the item room.
func _place_scene() -> void:
	# Under the title on a short screen.
	_bench.zoom = 2.0 if _is_short() else 3.0
	_bench.queue_redraw()
	var bottom := _column.position.y + _stage.position.y + _stage.size.y
	var front := 8.0 if _is_short() else SCENE_SIZE.y - BENCH_Y - 8.0
	# Never behind the counters: the bench runs under the tools, then the item gets smaller.
	if _bench.texture and not _is_short():
		var top := _pills.get_global_rect().end.y - global_position.y + 4.0
		var tall := _bench.texture.get_height()
		if bottom - front - tall * _bench.zoom < top:
			front = 8.0
		if bottom - front - tall * _bench.zoom < top:
			_bench.zoom = 2.0
	_picture.position = Vector2(roundf((size.x - SCENE_SIZE.x) / 2.0),
			roundf(bottom - front - BENCH_Y))
	_wall.position = Vector2(0, -SafeArea.BLEED)
	_wall.size = Vector2(size.x, maxf(_picture.position.y + SafeArea.BLEED, 0.0))
	_wall.queue_redraw()
	var floor_top := roundf(bottom + 2.0)
	_floor.position = Vector2(0, floor_top)
	_floor.size = Vector2(size.x, maxf(size.y - floor_top, 0.0))
	var rest := Vector2(roundf(size.x / 2.0), _picture.position.y + BENCH_Y)
	var drawn := Vector2.ZERO if _bench.texture == null else _bench.texture.get_size() * _bench.zoom
	_bench.position = (rest - Vector2(_bench.size.x / 2.0, (_bench.size.y + drawn.y) / 2.0)).round()
	_halo.position = rest - Vector2(_halo.size.x / 2.0, drawn.y / 2.0 + _halo.size.y / 2.0)


## The picture goes on upwards: its bricks, and the flue of the chimney.
func _draw_wall() -> void:
	var zoom := SCENE_SIZE.x / _picture.texture.get_width()
	var left := _picture.position.x
	var y := _wall.size.y
	while y > 0.0:
		y -= WALL.size.y * zoom
		for x in ceili(size.x / (WALL.size.x * zoom)):
			_wall.draw_texture_rect_region(_picture.texture,
					Rect2(Vector2(x * WALL.size.x * zoom, y), WALL.size * zoom), WALL)
	_wall.draw_texture_rect_region(_picture.texture, Rect2(left + FLUE.position.x * zoom, 0.0,
			FLUE.size.x * zoom, _wall.size.y), FLUE)


func _add_tools() -> void:
	_tools_row.add_theme_constant_override(&"separation", 6)
	_column.add_child(_tools_row)
	for tool in TOOLS:
		var button := Button.new()
		button.custom_minimum_size = Vector2(48, TOOL_HEIGHT)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.accessibility_name = tr("ui.atelier.tab.%s" % tool)
		button.pressed.connect(open_tab.bind(tool))
		_stack(button, UiIcons.texture("atelier_%s" % tool, 24), tr("ui.atelier.tab.%s" % tool), 12)
		_tools_row.add_child(button)
		_tool_buttons[tool] = button


func _add_slots() -> void:
	_slots_row.add_theme_constant_override(&"separation", 4)
	_column.add_child(_slots_row)
	for slot: String in PlayerState.GEAR_SLOTS:
		var button := Button.new()
		button.custom_minimum_size = Vector2(48, SLOT_HEIGHT)
		button.size_flags_horizontal = SIZE_EXPAND_FILL
		button.accessibility_name = tr("ui.atelier.slot_one.%s" % slot)
		for state: StringName in [&"normal", &"hover", &"pressed", &"hover_pressed", &"focus"]:
			button.add_theme_stylebox_override(state, StyleBoxEmpty.new())
		var picture := PixelArt.new(1.0, 28.0)
		for model: String in _rules.models():
			if _rules.slot_of(model) == slot:
				picture.show_item(slot, PlayerState.gear_key(model, "common", 0))
				break
		_stack(button, null, tr("ui.atelier.slot_one.%s" % slot), 11, picture)
		button.draw.connect(func() -> void:
			button.draw_rect(Rect2(0, button.size.y - 3, button.size.x, 3),
					UiPalette.PRIMARY if slot == _slot else UiPalette.PANEL_LIGHT))
		button.pressed.connect(select_slot.bind(slot))
		_slots_row.add_child(button)
		_slot_buttons[slot] = button


## A picture over a name, filling a button.
func _stack(button: Button, icon: Texture2D, text: String, font_size: int,
		picture: Control = null) -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 1)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	box.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if picture == null:
		var rect := TextureRect.new()
		rect.texture = icon
		rect.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
		rect.mouse_filter = MOUSE_FILTER_IGNORE
		picture = rect
	box.add_child(picture)
	var label := _note(text)
	label.name = "Name"
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override(&"font_size", font_size)
	box.add_child(label)
	button.add_child(box)


func _add_buttons() -> void:
	_buttons.add_theme_constant_override(&"separation", 8)
	_column.add_child(_buttons)
	_action.name = "Honey"
	_action.theme_type_variation = &"PrimaryButton"
	_action.custom_minimum_size = Vector2(48, BUTTON_HEIGHT)
	_action.size_flags_horizontal = SIZE_EXPAND_FILL
	_action.pressed.connect(_act)
	_buttons.add_child(_action)
	_fuse_all_button.name = "FuseAll"
	_fuse_all_button.text = tr("ui.atelier.fuse_all")
	_fuse_all_button.custom_minimum_size = Vector2(48, BUTTON_HEIGHT)
	_fuse_all_button.pressed.connect(_ask_fuse_all)
	_buttons.add_child(_fuse_all_button)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 12)
	row.mouse_filter = MOUSE_FILTER_IGNORE
	row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_action.add_child(row)
	_verb.name = "Verb"
	_verb.mouse_filter = MOUSE_FILTER_IGNORE
	_verb.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_verb.add_theme_constant_override(&"outline_size", 0)
	row.add_child(_verb)
	_price.name = "Price"
	_price.centered = false
	_price.autowrap_mode = TextServer.AUTOWRAP_OFF
	_price.size_flags_horizontal = SIZE_SHRINK_CENTER
	_price.size_flags_vertical = SIZE_SHRINK_CENTER
	_price.mouse_filter = MOUSE_FILTER_IGNORE
	_price.add_theme_font_size_override(&"normal_font_size", 14)
	_price.add_theme_constant_override(&"outline_size", 0)
	row.add_child(_price)
	_continue.name = "Continue"
	_continue.text = tr("ui.show.continue")
	_continue.custom_minimum_size = Vector2(48, BUTTON_HEIGHT)
	_continue.size_flags_horizontal = SIZE_EXPAND_FILL
	_continue.pressed.connect(_leave_result)
	_buttons.add_child(_continue)


func open(state: PlayerState, tab := "craft") -> void:
	_state = state
	_close_popup()
	show()
	open_tab(tab)


## One step back, for the header arrow and Android back: the popup or the item just made, then the
## collection, then the Atelier itself.
func go_back() -> void:
	if _show.is_playing():
		_show.skip()
	elif _popup:
		_close_popup()
	elif _result != "":
		_leave_result()
	elif _tool == COLLECTION:
		open_tab("craft")
	else:
		hide()
		closed.emit()


func open_tab(tab: String) -> void:
	_tool = tab
	_result = ""
	_scroll.scroll_vertical = 0
	# "Fusionner" opens on a slot that has a fusion to do.
	if tab == "fuse" and _state and not _can_fuse(_slot):
		for slot: String in PlayerState.GEAR_SLOTS:
			if _can_fuse(slot):
				_slot = slot
				break
	_refresh()


func select_slot(slot: String) -> void:
	_slot = slot
	_result = ""
	_scroll.scroll_vertical = 0
	_refresh()


func get_slot() -> String:
	return _slot


## The card of `key` becomes the one on the bench.
func pick(key: String) -> void:
	if not _actions.has(key):
		return
	_picked = key
	_result = ""
	_paint_picked()


func get_picked() -> String:
	return _picked


func get_tool() -> String:
	return _tool


func get_tool_button(tool: String) -> Button:
	return _tool_buttons[tool]


func get_slot_button(slot: String) -> Button:
	return _slot_buttons[slot]


## The slot filter of the collection.
func get_slot_filter() -> FilterChips:
	return _filter


func get_action_button() -> Button:
	return _action


func get_continue_button() -> Button:
	return _continue


func get_fuse_all_button() -> Button:
	return _fuse_all_button


## The words of the honey button, its price left out.
func get_action_text() -> String:
	return _verb.text


## Why the button cannot act on the picked card, "" when it can.
func get_reason_text() -> String:
	var line: Label = _parchment.find_child("Reason", true, false)
	return "" if line == null else line.text


func get_parchment() -> AtelierParchment:
	return _parchment


func get_show() -> AtelierShow:
	return _show


## The cards of the open tool, in order.
func get_rows() -> Array[Control]:
	var rows: Array[Control] = []
	for child in _list.get_children():
		rows.append(child)
	return rows


## The card of the model or stack `key`, null when there is none.
func get_row(key: String) -> Control:
	for row in get_rows():
		if row.get_meta(&"key", "") == key:
			return row
	return null


func get_popup() -> GamePopup:
	return _popup


## "Fusions possibles" for the Atelier button.
static func has_fusion(state: PlayerState, rules: StorytellerGear) -> bool:
	for item: Dictionary in state.get_gear():
		var rarity: String = item["rarity"]
		if rules.next_rarity(rarity) != "" \
				and _available(state, item["model"], rarity) >= rules.fusion_count(rarity):
			return true
	return false


static func _available(state: PlayerState, model: String, rarity: String) -> int:
	var total := 0
	for plus in PlayerState.GEAR_PLUS_MAX + 1:
		total += state.get_gear_available(model, rarity, plus)
	return total


func _refresh() -> void:
	for currency: String in _chips:
		_chips[currency].show_amount(currency, _state.get_currency(currency))
	for child in _list.get_children():
		_list.remove_child(child)
		child.queue_free()
	_actions.clear()
	_frames.clear()
	var collection := _tool == COLLECTION
	_title.text = tr("ui.atelier.tab.collection" if collection else "ui.atelier.title")
	for node: Control in [_pills, _stage, _tools_row, _slots_row, _wall, _picture, _bench, _halo,
			_floor]:
		node.visible = not collection
	_filter.visible = collection
	_scroll.size_flags_vertical = SIZE_EXPAND_FILL if collection else SIZE_FILL
	_list.columns = 1 if collection else COLUMNS
	# Hidden but keeping its room, so the title stays centred.
	_book.modulate.a = 0.0 if collection else 1.0
	_book.disabled = collection
	for tool: String in _tool_buttons:
		_tool_buttons[tool].theme_type_variation = &"SelectedButton" if tool == _tool else &""
	for slot: String in _slot_buttons:
		var button: Button = _slot_buttons[slot]
		button.modulate = Color.WHITE if slot == _slot else Color(1, 1, 1, 0.6)
		button.queue_redraw()
	_fuse_all_button.visible = false
	match _tool:
		"craft":
			_show_craft()
		"fuse":
			_show_fuse()
		"forge", "recycle":
			_show_owned()
		COLLECTION:
			_show_collection()
	# One row of cards; more scroll, a sliver of the next one showing.
	# One height a screen size, whatever the tool offers: nothing moves under the finger.
	_scroll.custom_minimum_size.y = 0.0 if collection else _card_height() + (0.0 if _is_short() else SLIVER)
	_parchment.custom_minimum_size.y = 0.0 if collection else _parchment_height()
	if not _actions.has(_picked):
		_picked = "" if _actions.is_empty() else str(_actions.keys()[0])
	_paint_picked()
	AudioDirector.of(self).attach_buttons.call_deferred(self)


func _is_short() -> bool:
	return size.y < SHORT_HEIGHT


func _card_height() -> float:
	return 80.0 if _is_short() else 108.0


func _parchment_height() -> float:
	return PARCHMENT_SHORT if _is_short() else PARCHMENT_TALL


func _models_of_slot() -> Array:
	return Array(_rules.models()).filter(
			func(model: String) -> bool: return _rules.slot_of(model) == _slot)


func _owned_of_slot() -> Array:
	return _state.get_gear().filter(
			func(item: Dictionary) -> bool: return _rules.slot_of(item["model"]) == _slot)


func _show_craft() -> void:
	for model: String in _models_of_slot():
		var recipe := _rules.recipe(model)
		var key := PlayerState.gear_key(model, "common", 0)
		_add_card(model, key, _effect_text(key))
		_offer(model, {"action": "craft", "model": model}, recipe)


func _show_fuse() -> void:
	var stacks := {}  # "model:rarity" -> item
	for item: Dictionary in _owned_of_slot():
		if _rules.next_rarity(item["rarity"]) != "":
			stacks["%s:%s" % [item["model"], item["rarity"]]] = item
	for key: String in stacks:
		var model: String = stacks[key]["model"]
		var rarity: String = stacks[key]["rarity"]
		var owned := _available(_state, model, rarity)
		var needed := _rules.fusion_count(rarity)
		_add_card(key, PlayerState.gear_key(model, rarity, 0), "%d / %d" % [owned, needed])
		_offer(key, {"action": "fuse", "model": model, "rarity": rarity}, {},
				tr("ui.atelier.need_copies") % (needed - owned) if owned < needed else "")
	var any := false
	var possible := false
	for item: Dictionary in _state.get_gear():
		if _rules.next_rarity(item["rarity"]) != "":
			any = true
	for slot: String in PlayerState.GEAR_SLOTS:
		possible = possible or _can_fuse(slot)
	_fuse_all_button.visible = any
	_fuse_all_button.disabled = not possible
	if stacks.is_empty():
		_add_empty("ui.atelier.empty_fuse")


## Forge and recycle list the owned items of the slot.
func _show_owned() -> void:
	for item: Dictionary in _owned_of_slot():
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		var action := {"action": _tool, "model": item["model"], "rarity": item["rarity"],
				"plus": item["plus"]}
		var worn: bool = _state.get_equipped().get(_slot) == key
		var line := tr("ui.atelier.worn_tag") if worn else _effect_text(key)
		if item["count"] > 1:
			line = "×%d · %s" % [item["count"], line]
		_add_card(key, key, line)
		if _tool == "forge":
			var cost := _rules.forge_cost(item["plus"] + 1)
			_offer(key, action, cost, tr("ui.atelier.forge_max") if cost.is_empty() else "")
		else:
			var held := _state.get_gear_available(item["model"], item["rarity"], item["plus"]) == 0
			_offer(key, action, {}, tr("ui.atelier.worn") if held else "")
	if _list.get_child_count() == 0:
		_add_empty("ui.atelier.empty")


func _add_empty(key: String) -> void:
	_list.columns = 1
	var note := _note(tr(key))
	note.size_flags_horizontal = SIZE_EXPAND_FILL
	note.custom_minimum_size.x = 1.0
	_list.add_child(note)


func _can_fuse(slot: String) -> bool:
	return _state.get_gear().any(func(item: Dictionary) -> bool:
		var rarity: String = item["rarity"]
		return _rules.slot_of(item["model"]) == slot and _rules.next_rarity(rarity) != "" \
				and _available(_state, item["model"], rarity) >= _rules.fusion_count(rarity))


## "+4 % critique".
func _effect_text(key: String) -> String:
	var parts := _rules.item_parts(key)
	return "%s %s" % [GearLines.value_text(parts["effect"], parts["value"]),
			tr("gear.stat_short.%s" % parts["effect"]).to_lower()]


## What the button does once the card `key` is picked. `why` forbids it; a `cost` not held
## turns the press into the way to what is missing.
func _offer(key: String, action: Dictionary, cost: Dictionary, why := "") -> void:
	var missing := ""
	for currency: String in cost:
		if why == "" and _state.get_currency(currency) < cost[currency]:
			missing = currency
			why = "%s · %s" % [tr("ui.atelier.missing") % _currency_name(currency),
					tr("ui.atelier.source.%s" % currency)]
			break
	_actions[key] = {"action": action, "why": why, "source": missing, "cost": cost}


func _paint_picked() -> void:
	for key: String in _frames:
		_frames[key].add_theme_stylebox_override(&"panel", _card_box(key == _picked))
	_parchment.set_worn(_state.get_equipped())
	var offered: Dictionary = {} if _tool == COLLECTION else _actions.get(_picked, {})
	var result: bool = _result != "" and _tool != COLLECTION
	var equip: bool = result and _state.get_equipped().get(_slot_of_key(_result)) != _result
	_action.visible = equip if result else not offered.is_empty()
	_continue.visible = result
	if result:
		_fuse_all_button.visible = false
	_continue.theme_type_variation = &"" if equip else &"PrimaryButton"
	var shown := ""
	var data := {}
	var verb := ""
	var price := PackedStringArray()
	var disabled := false
	if result:
		shown = _result
		data = {"key": _result, "title": _item_name(_result), "compare": true, "keep": true,
				"note": "%s %s" % [tr("ui.atelier.done.%s" % _result_by), _rarity_name(_result)]}
		verb = tr("ui.conteur.equip")
	elif not offered.is_empty():
		var action: Dictionary = offered["action"]
		shown = _shown_key(action)
		data = _parchment_data(action, shown)
		data["reason"] = offered["why"]
		verb = tr("ui.atelier.tab.%s" % action["action"])
		for currency: String in offered["cost"]:
			var amount: int = offered["cost"][currency]
			if amount > 0:
				var part := "{%s} %s" % [currency, NumberFormat.compact(amount)]
				if _state.get_currency(currency) < amount:
					part = "[color=#%s]%s[/color]" % [AtelierParchment.LOSS.to_html(false), part]
				price.append(part)
		disabled = offered["source"] == "" and offered["why"] != ""
	_parchment.show_data(data, _is_short())
	_action.disabled = disabled
	var ink := UiPalette.TEXT_DIM if disabled else UiPalette.PRIMARY_TEXT
	_verb.text = verb
	_verb.add_theme_font_override(&"font", _action.get_theme_font(&"font", &"PrimaryButton"))
	_verb.add_theme_color_override(&"font_color", ink)
	_price.add_theme_color_override(&"default_color", ink)
	_price.visible = not price.is_empty()
	_price.show_cost("  ".join(price))
	_action.accessibility_name = verb
	# The bench: the item picked, or the one a tap would work on.
	var on_bench := _result if result else ""
	if on_bench == "" and not offered.is_empty():
		var action: Dictionary = offered["action"]
		on_bench = shown if action["action"] == "craft" else PlayerState.gear_key(action["model"],
				action["rarity"], action.get("plus", 0))
	_bench.show_item(_slot, on_bench)
	_halo.visible = on_bench != "" and _tool != COLLECTION
	var rarity := on_bench.get_slice(":", 1)
	_halo.self_modulate = HALO_WARM if rarity in ["", "common"] else GearTile.rarity_color(rarity)
	_place_scene.call_deferred()


## The item the parchment speaks of: what the action makes, else what it works on.
func _shown_key(action: Dictionary) -> String:
	var model: String = action["model"]
	match action["action"]:
		"craft":
			return PlayerState.gear_key(model, "common", 0)
		"fuse":
			return PlayerState.gear_key(model, _rules.next_rarity(action["rarity"]), 0)
		"forge":
			var next: int = action["plus"] + 1
			return PlayerState.gear_key(model, action["rarity"],
					action["plus"] if _rules.forge_cost(next).is_empty() else next)
	return PlayerState.gear_key(model, action["rarity"], action["plus"])


func _parchment_data(action: Dictionary, key: String) -> Dictionary:
	var model: String = action["model"]
	var data := {"key": key, "title": _item_name(key), "compare": true,
			"note": tr("ui.gear.best_for") % tr("gear.%s.best_for" % model)}
	match action["action"]:
		"fuse":
			var rarity: String = action["rarity"]
			data["note"] = tr("ui.atelier.fusion_line") % [_available(_state, model, rarity),
					_rules.fusion_count(rarity),
					tr("gear.rarity.%s" % _rules.next_rarity(rarity))]
		"forge":
			var ahead := _rules.milestone_levels().filter(
					func(level: int) -> bool: return level > action["plus"])
			if not ahead.is_empty():
				data["keep_note"] = true
				data["note"] = tr("ui.atelier.milestones") % ", ".join(
						ahead.map(func(level: int) -> String: return "+%d" % level))
		"recycle":
			data["compare"] = false
			var value := _rules.recycle_value(action["rarity"], action["plus"])
			var parts := PackedStringArray()
			for currency: String in value:
				if value[currency] > 0:
					parts.append("{%s} %s" % [currency, NumberFormat.compact(value[currency])])
			data["gives"] = tr("ui.atelier.gives") % "  ".join(parts)
	return data


func _act() -> void:
	if _result != "":
		_equip_made()
		return
	var offered: Dictionary = _actions[_picked]
	if offered["source"] != "":
		source_requested.emit(offered["source"])
		return
	var action: Dictionary = offered["action"]
	# Craft and forge act at once: the parchment already said everything. Spending an item above
	# Common asks first.
	if action["action"] in ["fuse", "recycle"] and action["rarity"] != PlayerState.GEAR_RARITIES[0]:
		_confirm(action)
	else:
		_apply(action)


func _equip_made() -> void:
	var parts := _result.split(":")
	_rules.equip(_state, parts[0], parts[1], int(parts[2]), clock.call())
	_leave_result()
	gear_changed.emit()


func _leave_result() -> void:
	_result = ""
	_refresh()


func _show_collection() -> void:
	var view := GearCollectionView.new(_rules, _state)
	_list.add_child(view.found_card())
	_list.add_child(view.reward_card())
	for model: String in _rules.models():
		if _filter.get_selected() in [ALL, _rules.slot_of(model)]:
			_list.add_child(view.model_card(model))
	for card: Control in _list.get_children():
		card.size_flags_horizontal = SIZE_EXPAND_FILL


## "Porté" against "Nouveau" for the slot and the team power gain, then the action on a second tap.
func _confirm(action: Dictionary) -> void:
	var preview := _rules.preview(_state, action, _power, clock.call())
	if not preview["errors"].is_empty():
		return
	var popup := _open_popup(tr("ui.atelier.confirm.%s" % action["action"]))
	if action["action"] != "recycle":
		var made: String = preview["made"]
		var model := made.get_slice(":", 0)
		popup.add_content(_note(tr("gear.%s.name" % model)))
		popup.add_content(GearLines.sentence(model, _rules.item_parts(made)))
		popup.add_content(GearLines.best_for(model))
		popup.add_content(_compare(made))
	var delta: int = preview["power_delta"]
	var power := _note(tr("ui.atelier.power") % ("%s%d" % ["+" if delta >= 0 else "", delta]))
	power.name = "Power"
	power.add_theme_color_override(&"font_color",
			UiPalette.SECONDARY if delta >= 0 else UiPalette.DANGER)
	popup.add_content(power)
	popup.add_button(tr("ui.atelier.confirm"), true).pressed.connect(_apply.bind(action))
	popup.add_button(tr("ui.atelier.cancel")).pressed.connect(_close_popup)


func _apply(action: Dictionary) -> void:
	_close_popup()
	var now: int = clock.call()
	var model: String = action["model"]
	var rarity: String = action.get("rarity", "")
	var plus: int = action.get("plus", 0)
	var before := _counts()
	var errors: PackedStringArray
	match action["action"]:
		"craft":
			errors = _rules.craft(_state, model, now)
		"fuse":
			errors = _rules.fuse(_state, model, rarity, now)
		"forge":
			errors = _rules.forge(_state, model, rarity, plus, now)
		"recycle":
			errors = _rules.recycle(_state, model, rarity, plus, now)
	var made := {} if not errors.is_empty() or action["action"] == "recycle" else _made(before)
	if not made.is_empty():
		_result_by = action["action"]
		_result = PlayerState.gear_key(made["model"], made["rarity"], made["plus"])
		# The next forge goes on with the same item.
		if _result_by == "forge":
			_picked = _result
	_refresh()
	if not errors.is_empty():
		return
	gear_changed.emit()
	if not made.is_empty():
		_play_show()


## The hammer blow; the buttons come once it is over.
func _play_show() -> void:
	_buttons.modulate.a = 0.0
	_place_scene()
	_show.play(_bench, _picture)


func _end_show() -> void:
	_buttons.modulate.a = 1.0


## Item key -> count.
func _counts() -> Dictionary:
	var counts := {}
	for item: Dictionary in _state.get_gear():
		counts[PlayerState.gear_key(item["model"], item["rarity"], item["plus"])] = item["count"]
	return counts


## The item an action just added, {} when none.
func _made(before: Dictionary) -> Dictionary:
	for item: Dictionary in _state.get_gear():
		var key := PlayerState.gear_key(item["model"], item["rarity"], item["plus"])
		if item["count"] > before.get(key, 0):
			return item
	return {}


## "Fusionner tout" asks first when it would spend an item above Common.
func _ask_fuse_all() -> void:
	if not _fuse_all_spends_rare():
		_fuse_all()
		return
	var popup := _open_popup(tr("ui.atelier.confirm.fuse"))
	popup.add_content(_note(tr("ui.atelier.fuse_all_rare")))
	popup.add_button(tr("ui.atelier.confirm"), true).pressed.connect(_fuse_all)
	popup.add_button(tr("ui.atelier.cancel")).pressed.connect(_close_popup)


## Tried on a copy: the Commons first, then whether a higher fusion is left to make.
func _fuse_all_spends_rare() -> bool:
	var copy := PlayerState.from_dict(_state.to_dict())
	for model: String in _rules.models():
		while _rules.fuse(copy, model, PlayerState.GEAR_RARITIES[0], clock.call()).is_empty():
			pass
	for item: Dictionary in copy.get_gear():
		var rarity: String = item["rarity"]
		if rarity != PlayerState.GEAR_RARITIES[0] and _rules.next_rarity(rarity) != "" \
				and _available(copy, item["model"], rarity) >= _rules.fusion_count(rarity):
			return true
	return false


func _fuse_all() -> void:
	_close_popup()
	_result = ""
	var made := _rules.fuse_all(_state, clock.call())
	_refresh()
	if made == 0:
		return
	gear_changed.emit()
	var popup := _open_popup(tr("ui.atelier.done.fuse"))
	popup.add_content(_note(tr("ui.atelier.fused_count") % made))
	popup.add_button(tr("ui.show.ok"), true).pressed.connect(_close_popup)


func _open_popup(title: String) -> GamePopup:
	_close_popup()
	_popup = GamePopup.new()
	_popup.set_title(title)
	add_child(_popup)
	AudioDirector.of(self).attach_buttons.call_deferred(_popup)
	return _popup


func _close_popup() -> void:
	if _popup:
		remove_child(_popup)
		_popup.queue_free()
		_popup = null


## A card of the grid, picked by a tap: picture, short name, short line.
func _add_card(id: String, key: String, line: String) -> void:
	var parts := key.split(":")
	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(0, _card_height())
	card.size_flags_horizontal = SIZE_EXPAND_FILL
	card.mouse_filter = MOUSE_FILTER_PASS
	card.set_meta(&"key", id)
	_frames[id] = card
	var tap := IconTap.guard(card)
	card.gui_input.connect(func(event: InputEvent) -> void:
		var click := event as InputEventMouseButton
		if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT and tap.call():
			pick(id))
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override(&"separation", 0)
	column.mouse_filter = MOUSE_FILTER_IGNORE
	card.add_child(column)
	var picture := PixelArt.new(2.0, 40.0 if _is_short() else 62.0)
	picture.name = "Picture"
	picture.show_item(_slot, key)
	# Never over the name under it.
	picture.fit(picture.custom_minimum_size.y)
	column.add_child(picture)
	var label := _note(tr("gear.%s.short" % parts[0]) + ("" if parts[2] == "0" else " +" + parts[2]))
	label.name = "Name"
	label.theme_type_variation = &""
	label.add_theme_font_size_override(&"font_size", 13)
	if parts[1] != "common":
		label.add_theme_color_override(&"font_color", GearLines.name_color(parts[1]))
	column.add_child(label)
	var effect := _note(line)
	effect.name = "Effect"
	effect.add_theme_font_size_override(&"font_size", 11)
	effect.add_theme_color_override(&"font_color", UiPalette.GOLD)
	column.add_child(effect)
	_list.add_child(card)


func _card_box(picked: bool) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = UiPalette.PANEL
	box.border_color = UiPalette.GOLD if picked else UiPalette.MUTED
	box.set_border_width_all(2)
	box.set_corner_radius_all(6)
	box.set_content_margin_all(2)
	if picked:
		box.shadow_color = Color(UiPalette.GOLD, 0.45)
		box.shadow_size = 4
	return box


## The worn item of the slot of `key` against it.
func _compare(key: String) -> VBoxContainer:
	var worn: Variant = _state.get_equipped().get(_slot_of_key(key))
	return GearLines.compare({} if worn == null else _rules.item_stats(worn),
			_rules.item_stats(key))


func _slot_of_key(key: String) -> String:
	return _rules.slot_of(key.get_slice(":", 0))


func _currency_name(currency: String) -> String:
	return tr("glossary.gold.title" if currency == "gold" else "gear.%s.name" % currency)


## "Chapeau de l'Érudit +2".
func _item_name(key: String) -> String:
	var parts := key.split(":")
	var name_text := tr("gear.%s.name" % parts[0])
	return name_text if parts[2] == "0" else "%s +%s" % [name_text, parts[2]]


func _rarity_name(key: String) -> String:
	return tr("gear.rarity.%s" % key.get_slice(":", 1))


func _note(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"SmallLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.mouse_filter = MOUSE_FILTER_IGNORE
	return label

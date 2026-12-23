class_name RewardList
extends VBoxContainer
## The gains of a fight (E5-11, E10-17, E12-2, #796): the campaign stars (or the score), tiles of
## gains, a silhouette with its Thread of Fate per monster that escaped, a card for each captured
## monster
## and the team with its XP bars. They appear one after another with their numbers counting up and
## bars filling; a tap shows everything at once. The entries come from `RewardSummary`.

## The stars (or the score) are in: the team can cheer.
signal hero_shown

const STEP_SECONDS := 0.12
const COUNT_SECONDS := 0.2
const STARS_SECONDS := 0.6
## Three tiles fill a row; a fourth makes them all narrower, the icon over the number.
const TILE_SIZE := Vector2(104, 60)
const NARROW_TILE := 74.0
## Two misses fill a row; with three or more they stand narrow, the silhouette over the words.
const MISS_WIDTH := 156.0
const NARROW_MISS := 100.0
const MISS_PORTRAIT := Vector2(48, 48)
const NARROW_MISS_PORTRAIT := Vector2(40, 40)
## Lightens the grey silhouette of a miss on its dark card.
const MISS_LIGHT := Color(1.6, 1.6, 1.6)
## Under this share the Fil du Destin bar stays empty: a sliver of fill draws as stray dots.
const MIN_BAR_SHARE := 0.05
## Gold, souls and XP come first; the misses last.
const FIRST_TILES: Array[String] = ["gold", "souls", "storyteller"]
const MEMBER_WIDTH := 60.0
## Between the gains: four tiles and their gaps fit the 360 px screen.
const GAP := 8
const ICON_SIZE := Vector2(28, 28)
const SMALL_PORTRAIT := Vector2(36, 36)
## A miss whose Fil du Destin has this share or less left before the sure capture is a near miss:
## its count turns gold (E13-5). Display only.
const NEAR_MISS_SHARE := 0.2
const PORTRAIT := Vector2(48, 48)
const CARD_SIZE := Vector2(72, 72)
## Two captures or more stand side by side, in narrow cards: the screen does not scroll (#794).
const NARROW_CARD_SIZE := Vector2(48, 48)
const NARROW_WIDTH := 96.0
const NARROW_PADDING := 6
## Where the stars and the score go, over the scene; the top of the list without one.
var hero_host: Control

## Entry kinds shown as tiles.
const TILES: Array[String] = ["floor", "score", "tier", "currency", "essence", "fragments",
		"storyteller", "thread"]

## Playback speed of the fight: the gains come this much faster.
var speed := 1.0

var _catalog := MonsterCatalog.load_from(DataLoader.new())
var _grid := HFlowContainer.new()
var _captures := BoxContainer.new()
var _team := HBoxContainer.new()
## The entries shown, for their sounds.
var _entries: Array = []
var _items: Array[Control] = []  # in the order of the entries
var _finishers: Array[Callable] = []  # sets each item's numbers and bars to their end
var _tween: Tween


func _init() -> void:
	add_theme_constant_override(&"separation", GAP)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_grid.alignment = FlowContainer.ALIGNMENT_CENTER
	_grid.add_theme_constant_override(&"h_separation", GAP)
	_grid.add_theme_constant_override(&"v_separation", GAP)
	_captures.alignment = BoxContainer.ALIGNMENT_CENTER
	_captures.add_theme_constant_override(&"separation", GAP)
	_team.alignment = BoxContainer.ALIGNMENT_CENTER
	_team.add_theme_constant_override(&"separation", GAP)
	for box: Control in [_grid, _captures, _team]:
		box.mouse_filter = Control.MOUSE_FILTER_PASS
		box.hide()
		add_child(box)


## Replaces the gains with one item per entry, hidden until `play`.
func show_entries(entries: Array) -> void:
	_entries = entries
	for item in _items:
		item.get_parent().remove_child(item)
		item.queue_free()
	_items.clear()
	_finishers.clear()
	for box: Control in [_grid, _captures, _team]:
		box.hide()
	var narrow := entries.filter(
			func(entry: Dictionary) -> bool: return entry["kind"] == "capture").size() > 1
	_captures.vertical = not narrow
	var tiles := entries.filter(func(entry: Dictionary) -> bool:
		return entry["kind"] in TILES and not entry["kind"] in ["thread", "score"]).size()
	var misses := entries.filter(
			func(entry: Dictionary) -> bool: return entry["kind"] == "thread").size()
	var ranked := []  # [rank, tile]
	for entry: Dictionary in entries:
		var kind: String = entry["kind"]
		var item: Control
		var finisher := Callable()
		if kind == "stars":
			var stars := StarRow.new()
			stars.earned = entry["value"]
			stars.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			stars.set_meta(&"text", "%d/%d" % [entry["value"], StarRow.STARS])
			_add_hero(stars)
			item = stars
			finisher = func(share: float) -> void: stars.progress = share
		elif kind == "xp":
			var member := _member(entry)
			item = member[0]
			finisher = member[1]
			_add_to(_team, item)
		elif kind == "capture":
			item = _capture_card(entry, narrow)
			_add_to(_captures, item)
		elif kind == "thread":
			item = _miss_card(entry, misses > 2)
			_add_to(_grid, item)
			ranked.append([FIRST_TILES.size() + 1, item])
		elif kind in TILES:
			var tile := _tile(entry, tiles > 3)
			item = tile[0]
			finisher = tile[1]
			if kind == "score":
				_add_hero(item)
			else:
				if tiles > 3:
					item.custom_minimum_size.x = NARROW_TILE
				_add_to(_grid, item)
				var rank := FIRST_TILES.find(entry.get("id", kind))
				ranked.append([rank if rank >= 0 else FIRST_TILES.size(), item])
		else:
			push_warning("result: unknown reward \"%s\"" % kind)
			continue
		item.mouse_filter = Control.MOUSE_FILTER_PASS
		item.modulate.a = 0.0
		_items.append(item)
		_finishers.append(finisher)
		if finisher.is_valid():
			finisher.call(0.0)
	var at := 0
	for rank in FIRST_TILES.size() + 2:
		for pair: Array in ranked:
			if pair[0] == rank:
				_grid.move_child(pair[1], at)
				at += 1


func _add_hero(item: Control) -> void:
	item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if hero_host:
		hero_host.add_child(item)
	else:
		add_child(item)
		move_child(item, 0)


## Reveals the gains one after another.
func play() -> void:
	if _items.is_empty() or not is_inside_tree():
		return
	_hear_gains()
	if _tween:
		_tween.kill()
	_tween = create_tween().set_speed_scale(speed)
	for i in _items.size():
		_items[i].modulate.a = 0.0
		var stars := _items[i] as StarRow
		_tween.tween_property(_items[i], "modulate:a", 1.0, STEP_SECONDS)
		_tween.parallel().tween_method(_progress.bind(i), 0.0, 1.0,
				STARS_SECONDS if stars else COUNT_SECONDS)
		if stars:
			var audio := AudioDirector.of(self)
			for star in stars.earned:
				_tween.parallel().tween_callback(audio.play_sfx.bind(&"ui_toggle")) \
						.set_delay(STARS_SECONDS * star / stars.earned)
			_tween.tween_callback(hero_shown.emit)
		if _items[i].get_parent() == _captures:
			_tween.parallel().tween_callback(Motion.sparkle.bind(_items[i]))


## One sound for the gold gained and one for a Storyteller rank, however many rows.
func _hear_gains() -> void:
	var audio := AudioDirector.of(self)
	for entry: Dictionary in _entries:
		if entry["kind"] == "currency" and entry["id"] == "gold" and entry["amount"] > 0:
			audio.play_sfx(&"coins")
		elif entry["kind"] == "storyteller" and entry["rank_up"] > 0:
			audio.play_sfx(&"level_up")


## Shows everything at its final value.
func finish() -> void:
	if _tween:
		_tween.kill()
	for i in _items.size():
		_items[i].modulate.a = 1.0
		_progress(1.0, i)


## The height the list takes.
func get_height() -> float:
	return get_combined_minimum_size().y


func is_finished() -> bool:
	return _items.all(func(item: Control) -> bool: return item.modulate.a >= 1.0)


## What every item says, in the order of the entries, once finished.
func get_texts() -> PackedStringArray:
	var texts := PackedStringArray()
	for item in _items:
		if item.has_meta(&"text"):
			texts.append(item.get_meta(&"text"))
			continue
		var shown: PackedStringArray = []
		for node in item.find_children("*", "Control", true, false):
			var text: String = node.get_plain() if node is CostLabel else node.text if node is Label else ""
			if node.visible and text != "":
				shown.append(text)
		texts.append(" ".join(shown))
	return texts


func get_portraits() -> Array:
	return find_children("*", "MonsterPortrait", true, false)


## The stars or the score shown over the scene, and every other item.
func get_items() -> Array[Control]:
	return _items


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and not event.pressed:
		finish()


func _progress(share: float, index: int) -> void:
	if _finishers[index].is_valid():
		_finishers[index].call(share)


func _add_to(box: Control, item: Control) -> void:
	box.add_child(item)
	box.show()


## An icon, a big number beside it (over it in a `narrow` tile) and at most a word under them.
## Returns [tile, finisher].
func _tile(entry: Dictionary, narrow := false) -> Array:
	var tile := PanelContainer.new()
	tile.theme_type_variation = &"Card"
	tile.custom_minimum_size = TILE_SIZE
	var box := _column(tile)
	var top := BoxContainer.new()
	top.vertical = narrow
	top.alignment = BoxContainer.ALIGNMENT_CENTER
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(top)
	var value := _label(box, "", &"SectionLabel")
	var finisher := Callable()
	var amount := ""  # the key of the number that counts up
	var caption := ""
	match entry["kind"]:
		"currency":
			_icon(top, UiIcons.texture("currency_" + entry["id"], 24))
			tile.tooltip_text = tr(Glossary.title_key(entry["id"]))
			caption = tile.tooltip_text
			amount = "amount"
		"essence":
			var badge := ElementBadge.new()
			badge.custom_minimum_size = ICON_SIZE
			badge.element_id = entry["element"]
			badge.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			top.add_child(badge)
			tile.tooltip_text = tr("element.%s.name" % entry["element"])
			amount = "amount"
		"fragments":
			_portrait(top, entry["monster_id"], SMALL_PORTRAIT)
			_icon(top, UiIcons.texture("currency_fragments"))
			amount = "amount"
		"storyteller":
			_icon(top, UiIcons.texture("xp_storyteller", 24))
			amount = "amount"
			caption = tr("ui.reward.storyteller")
			if entry["rank_up"] > 0:
				caption = tr("ui.reward.rank_up") % entry["rank"]
		"floor":
			value.text = str(entry["value"])
			caption = tr("ui.reward.floor")
		"tier":
			value.text = str(entry["value"])
			caption = tr("ui.reward.tier")
		"score":
			value.text = NumberFormat.compact(entry["value"])
			caption = tr("ui.reward.best") % NumberFormat.compact(entry["best"])
	# A tap on a tile of resources names it.
	var term: String = {"currency": entry.get("id", ""), "essence": "essences",
			"fragments": "fragments", "storyteller": "xp_storyteller"}.get(entry["kind"], "")
	if IconTap.term_of(term) != "":
		IconTap.attach(tile, func() -> String: return IconTap.term_of(term))
	# The number goes beside the icon.
	box.remove_child(value)
	top.add_child(value)
	if caption != "":
		var under := _label(box, caption, &"SmallLabel")
		if entry["kind"] == "storyteller" and entry["rank_up"] > 0:
			under.add_theme_color_override("font_color", UiPalette.GOLD)
	if amount != "":
		var total: int = entry[amount]
		finisher = func(share: float) -> void:
			value.text = "+" + NumberFormat.compact(roundi(total * share))
	return [tile, finisher]


## A monster that escaped: its silhouette, its name and its Fil du Destin.
func _miss_card(entry: Dictionary, narrow := false) -> Control:
	var card := PanelContainer.new()
	card.theme_type_variation = &"Card"
	card.custom_minimum_size.x = NARROW_MISS if narrow else MISS_WIDTH
	card.tooltip_text = tr("ui.reward.missed")
	var row := BoxContainer.new()
	row.vertical = narrow
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(row)
	var portrait := MonsterPortrait.new()
	portrait.custom_minimum_size = NARROW_MISS_PORTRAIT if narrow else MISS_PORTRAIT
	portrait.modulate = MISS_LIGHT
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(portrait)
	portrait.show_monster(entry["monster_id"], _catalog.get_def(entry["monster_id"]).element, false)
	var box := _column(row)
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var name_label := _label(box, _short_name_of(entry["monster_id"]), &"SmallLabel")
	var thread := _label(box, tr("ui.reward.thread") % [entry["thread"], entry["guaranteed_at"]],
			&"SmallLabel")
	for label: Label in [name_label, thread]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if narrow \
				else HORIZONTAL_ALIGNMENT_LEFT
	if is_near_miss(entry):
		thread.add_theme_color_override("font_color", UiPalette.GOLD)
	_thread_bar(box, entry)
	return card


## True when a missed capture's Fil du Destin is close to its sure capture.
static func is_near_miss(entry: Dictionary) -> bool:
	var at: int = entry["guaranteed_at"]
	return at > 0 and at - int(entry["thread"]) <= ceili(at * NEAR_MISS_SHARE)


## The Fil du Destin of a miss as a thin bar, filled gold when it is a near miss.
func _thread_bar(box: Container, entry: Dictionary) -> void:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 4)
	bar.theme_type_variation = &"EnergyBar"
	bar.max_value = maxi(int(entry["guaranteed_at"]), 1)
	bar.value = entry["thread"] if entry["thread"] >= bar.max_value * MIN_BAR_SHARE else 0.0
	if is_near_miss(entry):
		var fill := StyleBoxFlat.new()
		fill.bg_color = UiPalette.GOLD
		bar.add_theme_stylebox_override(&"fill", fill)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(bar)
	box.set_meta(&"thread_bar", bar)


## A monster of the team: portrait, XP bar and XP gained, "Niv +1" when it can level up. Returns
## [item, finisher].
func _member(entry: Dictionary) -> Array:
	var box := VBoxContainer.new()
	box.custom_minimum_size.x = MEMBER_WIDTH
	box.add_theme_constant_override(&"separation", 2)
	box.tooltip_text = _name_of(entry["monster_id"])
	var badge := _label(box, tr("ui.reward.level_up"), &"SmallLabel")
	badge.add_theme_color_override("font_color", UiPalette.GOLD)
	# Keeps its line when hidden, so that the portraits stay level.
	if not entry["ready"]:
		badge.text = " "
	_portrait(box, entry["monster_id"], PORTRAIT)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 8)
	bar.max_value = maxi(entry["cost"], 1)
	box.add_child(bar)
	var gained := _label(box, "", &"SmallLabel")
	var finisher := func(share: float) -> void:
		bar.value = lerpf(entry["from"], entry["to"], share)
		gained.text = "+%d XP" % roundi(entry["amount"] * share)
	return [box, finisher]


## The featured card of a captured monster, new or not; `narrow` puts its words under it.
func _capture_card(entry: Dictionary, narrow := false) -> Control:
	var card := PanelContainer.new()
	var row := BoxContainer.new()
	row.vertical = narrow
	row.alignment = BoxContainer.ALIGNMENT_BEGIN if narrow else BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override(&"separation", 2 if narrow else 16)
	card.add_child(row)
	var definition := _catalog.get_def(entry["monster_id"])
	var monster := MonsterCard.new()
	monster.custom_minimum_size = NARROW_CARD_SIZE if narrow else CARD_SIZE
	monster.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	monster.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(monster)
	monster.show_monster(definition.id, definition.element, definition.rarity,
			{"level": 1, "stars": 0})
	monster.set_display_only()
	var box := _column(row)
	if entry["new"]:
		var headline := _label(box, tr("ui.reward.new"), &"SectionLabel")
		headline.add_theme_color_override("font_color", UiPalette.GOLD)
	else:
		var gain := CostLabel.new()
		gain.add_theme_font_size_override(&"normal_font_size", get_theme_font_size(&"font_size", &"SectionLabel"))
		gain.add_theme_color_override(&"default_color", UiPalette.GOLD)
		if narrow:
			gain.add_theme_font_size_override(&"normal_font_size",
					get_theme_font_size(&"font_size", &"SmallLabel"))
		gain.show_cost(tr("ui.reward.duplicate") % entry["fragments"])
		box.add_child(gain)
	var name_label := _label(box, _name_of(definition.id), &"SmallLabel" if narrow else &"")
	var rarity := tr("rarity.%s.name" % definition.rarity)
	if not narrow:
		_label(box, rarity if entry["new"]
				else "%s · %s" % [rarity, tr("ui.reward.duplicate_reason")], &"SmallLabel")
		return card
	# Narrow: the frame of the card says the rarity, the gain that it was owned.
	box.custom_minimum_size.x = NARROW_WIDTH
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tight := StyleBoxFlat.new()
	tight.bg_color = UiPalette.PANEL
	tight.set_corner_radius_all(10)
	tight.set_content_margin_all(NARROW_PADDING)
	card.add_theme_stylebox_override(&"panel", tight)
	return card


func _column(parent: Control) -> VBoxContainer:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override(&"separation", 0)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	return box


func _label(parent: Control, text: String, variation: StringName) -> Label:
	var label := Label.new()
	label.theme_type_variation = variation
	label.text = text
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	parent.add_child(label)
	return label


func _icon(parent: Control, texture: Texture2D) -> void:
	var icon := TextureRect.new()
	icon.texture = texture
	icon.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(icon)


func _portrait(parent: Control, monster_id: String, portrait_size: Vector2) -> void:
	var portrait := MonsterPortrait.new()
	portrait.custom_minimum_size = portrait_size
	portrait.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	parent.add_child(portrait)
	portrait.show_monster(monster_id, _catalog.get_def(monster_id).element, true)


## `monster.<id>.short` where the name is too long for one line of a card.
func _short_name_of(monster_id: String) -> String:
	var key := "monster.%s.short" % monster_id
	var short := tr(key)
	return _name_of(monster_id) if short == key else short


func _name_of(monster_id: String) -> String:
	return tr("monster.%s.name" % monster_id)

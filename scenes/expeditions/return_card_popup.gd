class_name ReturnCardPopup
extends GamePopup
## "Ils sont rentrés !" (#875): three monsters of the bench by the chest, the totals in four tiles,
## one short line per source and one button that takes it all. A tap outside closes it and takes
## nothing. The expedition recap alone is the same panel (`ExpeditionPopup`). Display only.

signal take_requested
signal dismissed

const SECONDS_PER_HOUR := 3600
const MAX_TILES := 4
const MAX_MONSTERS := 3
const SCENE_HEIGHT := 112.0
const PORTRAIT := Vector2(64, 64)
const CHEST := Vector2(48, 48)
const TILE := Vector2(68, 64)
## The part of the camp picture behind the monsters, from its top, in picture pixels.
const BACKDROP_TOP := 120.0
## The order of the tiles; what is left over comes after, then only its source line tells it.
const ORDER: Array[String] = ["gold", "essences", "souls", "cloth"]

var _scene := HBoxContainer.new()
var _backdrop := TextureRect.new()
var _duration := GamePopup.make_line(&"SmallLabel")
var _tiles := HBoxContainer.new()
var _sources := VBoxContainer.new()
var _take: Button
var _tile_texts := {}
var _lines := PackedStringArray()


func _init() -> void:
	super(Place.BOTTOM)
	var band := Control.new()
	band.custom_minimum_size.y = SCENE_HEIGHT
	band.clip_contents = true
	_backdrop.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	band.add_child(_backdrop)
	_scene.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_scene.alignment = BoxContainer.ALIGNMENT_CENTER
	_scene.add_theme_constant_override("separation", 8)
	band.add_child(_scene)
	_tiles.alignment = BoxContainer.ALIGNMENT_CENTER
	_tiles.add_theme_constant_override("separation", 6)
	_sources.add_theme_constant_override("separation", 4)
	for control: Control in [band, _duration, _tiles, _sources]:
		add_content(control)
	_take = add_button("", true)


func _ready() -> void:
	_take.text = tr("ui.return.take")
	_take.pressed.connect(func() -> void: take_requested.emit())
	gui_input.connect(_on_outside)
	hide()


## `found` as returned by `ReturnCard.contents`, after `away` seconds; `bench` is who was away.
func show_contents(away: int, found: Dictionary, bench := PackedStringArray(),
		catalog: MonsterCatalog = null) -> void:
	set_title(tr("ui.return.title"))
	var time := tr("ui.return.time") % [floori(away / float(SECONDS_PER_HOUR)),
			floori((away % SECONDS_PER_HOUR) / 60.0)]
	if not bench.is_empty():
		time += " · " + (tr("ui.return.one_monster") if bench.size() == 1
				else tr("ui.return.monsters") % bench.size())
	_duration.text = time
	_show_scene(bench, catalog)
	_show_tiles(_totals(found))
	_show_sources(found)
	show()


## The line under the pictures.
func get_duration_text() -> String:
	return _duration.text


## currency -> the text of its tile, in the order shown.
func get_tile_texts() -> Dictionary:
	return _tile_texts


## "source : what it brought", one per line shown.
func get_lines() -> PackedStringArray:
	return _lines


func get_take_button() -> Button:
	return _take


func close() -> void:
	hide()
	dismissed.emit()


func _totals(found: Dictionary) -> Dictionary:
	var totals := {}
	var add := func(currency: String, amount: int) -> void:
		if amount > 0:
			totals[currency] = totals.get(currency, 0) + amount
	var gains: Dictionary = found["expeditions"]
	if not gains.is_empty():
		add.call("gold", gains["gold"])
		add.call("cloth", gains.get("cloth", 0))
		for amount: int in gains["essences"].values():
			add.call("essences", amount)
		for amount: int in gains["xp"].values():
			add.call("souls", amount)
	for currency: String in found["plants"]:
		add.call(currency, found["plants"][currency])
	var chest: Dictionary = found["chest"]
	for currency: String in chest:
		add.call(currency, chest[currency])
	return totals


func _show_scene(bench: PackedStringArray, catalog: MonsterCatalog) -> void:
	_backdrop.texture = _backdrop_texture()
	_clear(_scene)
	for id in bench.slice(0, MAX_MONSTERS):
		if catalog == null or not catalog.has(id):
			continue
		var portrait := MonsterPortrait.new()
		portrait.custom_minimum_size = PORTRAIT
		portrait.size_flags_vertical = SIZE_SHRINK_END
		_scene.add_child(portrait)
		portrait.show_monster(id, catalog.get_def(id).element, true)
	var chest := _icon("mine_chest", 24, CHEST)
	chest.size_flags_vertical = SIZE_SHRINK_END
	_scene.add_child(chest)


func _backdrop_texture() -> Texture2D:
	var camp := AtlasTexture.new()
	camp.atlas = CampArt.ground_of(CampArt.current_hour())
	camp.region = Rect2(0, BACKDROP_TOP, CampArt.GROUND_SIZE.x, SCENE_HEIGHT / CampArt.SCALE)
	return camp


func _show_tiles(totals: Dictionary) -> void:
	_clear(_tiles)
	_tile_texts = {}
	var currencies := ORDER.duplicate()
	currencies.append_array(totals.keys().filter(
			func(currency: String) -> bool: return not currency in ORDER))
	for currency: String in currencies:
		if not totals.has(currency) or _tile_texts.size() == MAX_TILES:
			continue
		var tile := PanelContainer.new()
		tile.custom_minimum_size = TILE
		var column := VBoxContainer.new()
		column.alignment = BoxContainer.ALIGNMENT_CENTER
		column.add_child(_icon("currency_%s" % currency, 24, Vector2(24, 24)))
		var amount := GamePopup.make_line()
		amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		amount.text = "+%s" % NumberFormat.compact(totals[currency])
		column.add_child(amount)
		tile.add_child(column)
		_tiles.add_child(tile)
		_tile_texts[currency] = amount.text


func _show_sources(found: Dictionary) -> void:
	_clear(_sources)
	_lines.clear()
	var gains: Dictionary = found["expeditions"]
	if not gains.is_empty():
		var kinds := PackedStringArray()
		for kind: Array in [["gold", gains["gold"] > 0], ["cloth", gains.get("cloth", 0) > 0],
				["essences", not gains["essences"].is_empty()], ["xp", not gains["xp"].is_empty()]]:
			if kind[1]:
				kinds.append(tr("ui.return.kind_%s" % kind[0]))
		_add_source("mode_expeditions", tr("ui.return.expeditions"), ", ".join(kinds))
	if not found["plants"].is_empty():
		var ripe: int = found.get("ripe", 1)
		_add_source("mode_garden", tr("ui.return.plants"), tr("ui.return.one_ripe") if ripe == 1
				else tr("ui.return.ripe") % ripe)
	var chest: Dictionary = found["chest"]
	if not chest.is_empty():
		var kinds := PackedStringArray()
		for kind: String in ["scales", "awakening_shards"]:
			if chest.get(kind, 0) > 0:
				kinds.append(tr("ui.return.kind_%s" % kind))
		_add_source("mine_chest", tr("ui.return.chest"), ", ".join(kinds))


func _add_source(icon: String, source: String, what: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_icon(icon, 16, Vector2(16, 16)))
	var title := Label.new()
	title.theme_type_variation = &"SmallLabel"
	title.text = source
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(title)
	var detail := Label.new()
	detail.theme_type_variation = &"SmallLabel"
	detail.text = what
	row.add_child(detail)
	_sources.add_child(row)
	_lines.append("%s : %s" % [source, what])


func _icon(id: String, size: int, box: Vector2) -> TextureRect:
	var picture := TextureRect.new()
	picture.texture = UiIcons.texture(id, size)
	picture.custom_minimum_size = box
	picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	picture.texture_filter = TEXTURE_FILTER_NEAREST
	picture.mouse_filter = MOUSE_FILTER_IGNORE
	return picture


func _clear(box: Container) -> void:
	for child in box.get_children():
		box.remove_child(child)
		child.queue_free()


func _on_outside(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and not click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		close()

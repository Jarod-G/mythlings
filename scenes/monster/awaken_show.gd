class_name AwakenShow
extends Control
## A star gained (#851): the view centres on the monster in its landscape, fragments leave the
## button, circle it and go in, a ring lights on the islet, a column of light comes down and the
## monster rises as a pale shape; a burst, it lands with a hop, then the star flies to its plate and
## the stats count up. `skip` goes straight to that result, as does "reduce motion"; "Continuer"
## closes it. No full-screen flash. Drawn from existing pictures. Display only.

## "Continuer" was pressed.
signal done

const LANDSCAPE := "res://assets/sprites/ambiance/el_%s.png"
const STATS: Array[String] = ["hp", "atk", "def", "spd"]
const STAGE_SCALE := 2.0
const FRAGMENTS := 10
const ORBIT := 96.0
const GATHER_SECONDS := 0.6
const ORBIT_SECONDS := 0.5
const ENTER_SECONDS := 0.3
const RISE_SECONDS := 0.9
const BURST_SECONDS := 0.5
const STAR_SECONDS := 0.45
const COUNT_SECONDS := 0.8
const RISE_PIXELS := 20.0
const COLUMN_WIDTH := 72.0
## The column is wider at its foot, and fades to its sides in steps.
const COLUMN_FOOT := 1.5
const COLUMN_BANDS: Array[float] = [1.0, 0.76, 0.52, 0.28]
const COLUMN_ALPHA := 0.26
## The ground behind the result cards.
const RESULT_SHADE := 0.6
## Over 1: the sprite's colours wash out to a pale shape.
const PALE := Color(2.2, 2.2, 1.9)
const PLATE_STAR := Vector2(40, 40)
const EMPTY_TINT := Color(0, 0, 0, 0.55)
const SPARKS := 24
const STAYING_SPARKS := 14
const RESULT_HEIGHT := 408.0
## The new stats, readable on a card.
const GAIN_COLOR := Color("a6e57a")

var _fragment_icon: Texture2D = UiIcons.texture("currency_fragments", 24)
var _star_icon: Texture2D = UiIcons.texture("currency_awakening_shards", 24)
var _landscape := TextureRect.new()
var _shade := ColorRect.new()
var _column := Control.new()
var _result_shade := ColorRect.new()
var _stage := ElementIslet.new()
var _fx := Control.new()
var _result := VBoxContainer.new()
var _plate := PanelContainer.new()
var _stars := HBoxContainer.new()
var _title := Label.new()
var _rows := {}  # stat -> [old Label, new Label]
var _bonus := Label.new()
var _next := CostLabel.new()
var _continue := Button.new()
var _audio: AudioDirector
var _tween: Tween
var _element := ""
var _monster_id := ""
var _info := {}
var _star_count := 0
var _maxed := false
var _showing_result := false
## What `_fx` draws: fragments (0 to 1 along their path), the ring on the islet, the burst.
var _from := Vector2.ZERO
var _fragments := -1.0
var _ring := 0.0
var _burst := -1.0
var _flying := -1.0


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_audio = AudioDirector.of(self)
	_landscape.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_landscape.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_landscape.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_shade.color = Color(0, 0, 0, 0.35)
	_column.modulate.a = 0.0
	_column.draw.connect(_draw_column)
	_result_shade.color = Color(0, 0, 0, RESULT_SHADE)
	_result_shade.hide()
	_stage.scale = Vector2.ONE * STAGE_SCALE
	_stage.size = ElementIslet.SIZE
	for node: Control in [_landscape, _shade, _column, _result_shade, _stage, _fx, _result]:
		node.mouse_filter = MOUSE_FILTER_IGNORE
		add_child(node)
	_landscape.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shade.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_fx.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_fx.draw.connect(_draw_fx)
	_build_result()


## `info`: {name, before, after (stat -> int), bonus (percent text), next_cost (CostLabel markup),
## from (global position of the button)}; every key may be missing.
func play(monster_id: String, element_id: String, stars: int, max_stars: int,
		info: Dictionary) -> void:
	_stop()
	_element = element_id
	_monster_id = monster_id
	_info = info
	_star_count = stars
	_maxed = stars >= max_stars
	_showing_result = false
	_landscape.texture = load(LANDSCAPE % element_id) \
			if ResourceLoader.exists(LANDSCAPE % element_id) else null
	_stage.element_id = element_id
	# The new form comes with the burst, not before.
	_stage.get_portrait().form_preview = AwakenedForm.Stage.RING if _maxed else -1
	_stage.show_monster(monster_id, element_id, true)
	_stage.get_portrait().modulate = Color.WHITE
	_fill_result(max_stars)
	_result.hide()
	_result_shade.hide()
	_fragments = -1.0
	_burst = -1.0
	_flying = -1.0
	_ring = 0.0
	_column.modulate.a = 0.0
	_stage.position = _stage_place(size.y * 0.36)
	show()
	if Motion.is_reduced():
		show_result()
		return
	_from = info.get("from", global_position + Vector2(size.x / 2.0, size.y - 80.0)) - global_position
	modulate.a = 0.0
	_play_sfx(&"awaken_rise")
	_tween = create_tween()
	_tween.tween_property(self, "modulate:a", 1.0, 0.2)
	_tween.tween_method(_set_fragments, 0.0, 1.0, GATHER_SECONDS + ORBIT_SECONDS + ENTER_SECONDS)
	_tween.tween_method(_set_ring, 0.0, 1.0, 0.25)
	var feet := _stage.position.y
	_tween.tween_method(_set_column, 0.0, 1.0, RISE_SECONDS * 0.6)
	_tween.parallel().tween_property(_stage.get_portrait(), "modulate", PALE, RISE_SECONDS * 0.6)
	_tween.parallel().tween_property(_stage, "position:y", feet - RISE_PIXELS, RISE_SECONDS)
	# Started early so that the burst's loudest moment is the burst.
	_tween.parallel().tween_callback(_play_burst).set_delay(
			maxf(RISE_SECONDS - AudioCues.PEAKS[&"awaken_burst"], 0.0))
	_tween.tween_callback(_burst_out)
	_tween.tween_method(_set_burst, 0.0, 1.0, BURST_SECONDS)
	_tween.parallel().tween_method(_set_column, 1.0, 0.0, BURST_SECONDS)
	_tween.parallel().tween_property(_stage.get_portrait(), "modulate", Color.WHITE, 0.2)
	_tween.parallel().tween_property(_stage, "position:y", feet, 0.2)
	_tween.tween_callback(_show_panel)
	_tween.tween_method(_set_flying, 0.0, 1.0, STAR_SECONDS)
	if _star_count > 0:
		_tween.parallel().tween_callback(_play_sfx.bind(&"awaken_star")).set_delay(
				maxf(STAR_SECONDS - AudioCues.PEAKS[&"awaken_star"], 0.0))
	_tween.tween_callback(_land_star)
	_tween.tween_method(_count, 0.0, 1.0, COUNT_SECONDS)
	_tween.tween_callback(func() -> void: _showing_result = true)


## The end of the show at once: the star in place, the new stats.
func show_result() -> void:
	var skipped := _tween != null and _tween.is_running()
	_stop()
	if skipped and _audio:
		_audio.stop_sfx(&"awaken_rise")
		if _star_count > 0:
			_play_sfx(&"awaken_star")
	modulate.a = 1.0
	_fragments = -1.0
	_burst = -1.0
	_column.modulate.a = 0.0
	_ring = 1.0
	_stage.get_portrait().modulate = Color.WHITE
	_show_panel()
	_land_star()
	_count(1.0)
	_showing_result = true


func is_showing_result() -> bool:
	return _showing_result


func get_star_icons() -> Array[TextureRect]:
	var icons: Array[TextureRect] = []
	for child in _stars.get_children():
		icons.append(child)
	return icons


func get_title() -> String:
	return _title.text


func get_stat_texts(stat: String) -> PackedStringArray:
	return PackedStringArray([_rows[stat][0].text, _rows[stat][1].text])


func get_next_text() -> String:
	return _next.get_plain()


func get_continue_button() -> Button:
	return _continue


func _stop() -> void:
	if _tween:
		_tween.kill()
	_flying = -1.0
	_fx.queue_redraw()


func _play_sfx(cue: StringName) -> void:
	if _audio:
		_audio.play_sfx(cue)


func _stage_place(centre: float) -> Vector2:
	return Vector2((size.x - ElementIslet.SIZE.x * STAGE_SCALE) / 2.0,
			centre - ElementIslet.SIZE.y * STAGE_SCALE / 2.0)


func _middle() -> Vector2:
	var portrait := _stage.get_portrait()
	return _stage.position + (portrait.position + portrait.size / 2.0) * STAGE_SCALE


func _ground() -> Vector2:
	return _stage.position + Vector2(ElementIslet.SIZE.x / 2.0, ElementIslet.FEET) * STAGE_SCALE


func _set_fragments(value: float) -> void:
	_fragments = value
	_fx.queue_redraw()


func _set_ring(value: float) -> void:
	_ring = value
	_fx.queue_redraw()


func _set_column(value: float) -> void:
	_column.modulate.a = value
	_column.size = Vector2(COLUMN_WIDTH * COLUMN_FOOT * (0.35 + 0.65 * value), _ground().y)
	_column.position = Vector2((size.x - _column.size.x) / 2.0, 0.0)
	_column.queue_redraw()
	_fx.queue_redraw()


## Bands of light, one inside the other: soft steps on the sides, wider at the foot.
func _draw_column() -> void:
	var middle := _column.size.x / 2.0
	var height := _column.size.y
	for band in COLUMN_BANDS:
		var foot := middle * band
		var head := foot / COLUMN_FOOT
		_column.draw_colored_polygon(PackedVector2Array([Vector2(middle - head, 0),
				Vector2(middle + head, 0), Vector2(middle + foot, height),
				Vector2(middle - foot, height)]), Color(UiPalette.GOLD, COLUMN_ALPHA))


func _play_burst() -> void:
	_play_sfx(&"awaken_burst")
	if _audio:
		_audio.stop_sfx(&"awaken_rise", AudioCues.PEAKS[&"awaken_burst"])


func _burst_out() -> void:
	_fragments = -1.0
	if _audio:
		_audio.vibrate(60 if _maxed else 30)


func _set_burst(value: float) -> void:
	_burst = value
	_fx.queue_redraw()


func _show_panel() -> void:
	_burst = -1.0
	if _stage.get_portrait().form_preview >= 0:
		_stage.get_portrait().form_preview = -1
		_stage.show_monster(_monster_id, _element, true)
	_result.show()
	_result.position = Vector2(12.0, size.y - RESULT_HEIGHT - 8.0)
	_result.size = Vector2(size.x - 24.0, RESULT_HEIGHT)
	_result_shade.position = Vector2(0.0, _result.position.y - 8.0)
	_result_shade.size = Vector2(size.x, size.y - _result_shade.position.y)
	_result_shade.show()
	_stage.position = _stage_place((size.y - RESULT_HEIGHT) / 2.0 + 8.0)
	_light_stars(_star_count - 1)
	_count(0.0)
	_fx.queue_redraw()


func _set_flying(value: float) -> void:
	_flying = value
	_fx.queue_redraw()


func _land_star() -> void:
	_flying = -1.0
	_light_stars(_star_count)
	_fx.queue_redraw()
	if _star_count > 0 and not Motion.is_reduced():
		var gained: Control = _stars.get_child(_star_count - 1)
		Motion.pop_in(gained)
		Motion.sparkle(gained)


func _light_stars(count: int) -> void:
	for i in _stars.get_child_count():
		(_stars.get_child(i) as Control).modulate = Color.WHITE if i < count else EMPTY_TINT


func _count(share: float) -> void:
	var before: Dictionary = _info.get("before", {})
	var after: Dictionary = _info.get("after", {})
	for stat: String in STATS:
		var old := float(before.get(stat, 0))
		var value := roundi(lerpf(old, float(after.get(stat, old)), share))
		_rows[stat][1].text = NumberFormat.compact(value)


func _draw_fx() -> void:
	if _ring > 0.0:
		for i in 24:
			var at := _ground() + Vector2(cos(TAU * i / 24.0) * 76.0, sin(TAU * i / 24.0) * 22.0)
			_fx.draw_rect(Rect2(at - Vector2(2, 2), Vector2(4, 4)),
					Color(UiPalette.GOLD, _ring))
	if _fragments >= 0.0:
		_draw_fragments()
	if _burst >= 0.0:
		var middle := _middle()
		var fade := 1.0 - _burst
		_fx.draw_arc(middle, 20.0 + 140.0 * _burst, 0.0, TAU, 48, Color(UiPalette.GOLD, fade), 3.0)
		for i in SPARKS:
			var at := middle + Vector2.from_angle(TAU * i / SPARKS) * (30.0 + _burst * (70 + 25 * (i % 3)))
			_fx.draw_rect(Rect2(at, Vector2(5, 5)), Color(UiPalette.GOLD, fade))
	if _maxed and _result.visible:
		# Golden sparks that stay on the islet after the last star.
		for i in STAYING_SPARKS:
			var angle := TAU * i / STAYING_SPARKS
			var at := _ground() + Vector2(cos(angle) * (50 + 9 * (i % 4)), sin(angle) * 16.0
					- 14.0 * (i % 3))
			_fx.draw_rect(Rect2(at, Vector2(4, 4)), UiPalette.GLOW)
	if _flying >= 0.0:
		var target: Control = _stars.get_child(_star_count - 1)
		var to := target.global_position + target.size / 2.0 - global_position
		var side := (96.0 if _maxed else 64.0) * (1.0 - 0.6 * _flying)
		var at := _middle().lerp(to, _flying)
		_fx.draw_texture_rect(_star_icon,
				Rect2(at - Vector2.ONE * side / 2.0, Vector2.ONE * side), false)


## From the button to a circle around the monster, around it, then in.
func _draw_fragments() -> void:
	var total := GATHER_SECONDS + ORBIT_SECONDS + ENTER_SECONDS
	var time := _fragments * total
	var middle := _middle()
	for i in FRAGMENTS:
		var angle := TAU * i / FRAGMENTS + maxf(time - GATHER_SECONDS, 0.0) * 3.0
		var circle := middle + Vector2.from_angle(angle) * ORBIT
		var at := circle
		if time < GATHER_SECONDS:
			var share := clampf(time / GATHER_SECONDS * 1.4 - 0.04 * i, 0.0, 1.0)
			at = _from.lerp(circle, ease(share, 0.5))
		elif time > GATHER_SECONDS + ORBIT_SECONDS:
			at = circle.lerp(middle, (time - GATHER_SECONDS - ORBIT_SECONDS) / ENTER_SECONDS)
		_fx.draw_texture_rect(_fragment_icon, Rect2(at - Vector2(12, 12), Vector2(24, 24)), false)


func _build_result() -> void:
	_result.add_theme_constant_override("separation", 8)
	_plate.theme_type_variation = &"Card"
	_plate.size_flags_horizontal = SIZE_SHRINK_CENTER
	_plate.mouse_filter = MOUSE_FILTER_IGNORE
	_stars.add_theme_constant_override("separation", 8)
	_plate.add_child(_stars)
	_result.add_child(_plate)
	_title.theme_type_variation = &"TitleLabel"
	_title.add_theme_font_size_override("font_size", 24)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result.add_child(_title)
	var grid := GridContainer.new()
	grid.columns = 4
	grid.add_theme_constant_override("h_separation", 8)
	for stat: String in STATS:
		var stat_name := Label.new()
		stat_name.text = tr("ui.monster.stat_%s" % stat)
		stat_name.size_flags_horizontal = SIZE_EXPAND_FILL
		grid.add_child(stat_name)
		var old := Label.new()
		old.theme_type_variation = &"SmallLabel"
		old.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		grid.add_child(old)
		var arrow := Label.new()
		arrow.text = "›"
		grid.add_child(arrow)
		var new := Label.new()
		new.custom_minimum_size.x = 64
		new.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		new.add_theme_color_override("font_color", GAIN_COLOR)
		grid.add_child(new)
		_rows[stat] = [old, new]
	var stats := PanelContainer.new()
	stats.theme_type_variation = &"Card"
	stats.add_child(grid)
	_result.add_child(stats)
	var words := VBoxContainer.new()
	words.add_theme_constant_override("separation", 0)
	_bonus.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_bonus.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.add_child(_bonus)
	words.add_child(_next)
	var bonus := PanelContainer.new()
	bonus.theme_type_variation = &"Card"
	bonus.add_child(words)
	_result.add_child(bonus)
	for card: Control in [stats, bonus]:
		card.mouse_filter = MOUSE_FILTER_IGNORE
	_continue.text = tr("ui.show.continue")
	_continue.theme_type_variation = &"PrimaryButton"
	_continue.custom_minimum_size = Vector2(0, 56)
	_continue.pressed.connect(func() -> void: done.emit())
	_result.add_child(_continue)
	_next.add_theme_font_size_override(&"normal_font_size", UiThemeBuilder.FONT_SIZE_SMALL)


func _fill_result(max_stars: int) -> void:
	for child in _stars.get_children():
		_stars.remove_child(child)
		child.queue_free()
	for i in max_stars:
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture("currency_awakening_shards", 24)
		icon.custom_minimum_size = PLATE_STAR
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = MOUSE_FILTER_IGNORE
		_stars.add_child(icon)
	_light_stars(_star_count - 1)
	_title.text = tr("ui.show.awaken_max") if _maxed \
			else tr("ui.show.awakens") % _info.get("name", "")
	var before: Dictionary = _info.get("before", {})
	for stat: String in STATS:
		_rows[stat][0].text = NumberFormat.compact(before.get(stat, 0))
	_bonus.text = _info.get("bonus", "")
	_next.visible = not _maxed
	_next.show_cost(_info.get("next_cost", ""))

class_name ProgressionShow
extends ColorRect
## The short shows of the monster sheet (E10-68): forging a relic (an anvil, three hammer hits, the
## result on a card), gaining a star, and the max awakening. Display only: the core has already
## decided the result, the show only tells it. A tap skips; "Réduire les animations" gives the short
## version (the card or banner at once). No full-screen flash: the burst stays on the anvil or the
## portrait, and nothing flashes more than three times a second (DECISIONS, #291).

signal finished

const DIM := Color(0, 0, 0, 0.78)
const HITS := 3
const HIT_SECONDS := 0.32
const SWING_ANGLE := -55.0
const STAR_SECONDS := 1.2
const MAX_SECONDS := 3.0
const CARD_SECONDS := 1.5
const SHAKE_PIXELS := 3.0
const CONFETTI := 24
## Awakening stars: the shard icon at twice 24 px, the empty ones dimmed.
const STAR_SIZE := Vector2(48, 48)
const EMPTY_TINT := Color(1, 1, 1, 0.25)
const ANVIL_SIZE := Vector2(140, 90)

var _playing := false
var _anvil := Control.new()
var _hammer := Control.new()
var _card := PanelContainer.new()
var _card_label := Label.new()
var _card_old := Label.new()
var _ok := Button.new()
var _portrait := MonsterPortrait.new()
var _stars := HBoxContainer.new()
var _gain := Label.new()
var _banner := Label.new()
var _pillar := ColorRect.new()
var _tween: Tween
var _audio: AudioDirector


func _ready() -> void:
	color = DIM
	top_level = true
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_audio = AudioDirector.of(self)
	_anvil.custom_minimum_size = ANVIL_SIZE
	_anvil.size = ANVIL_SIZE
	_anvil.draw.connect(_draw_anvil)
	add_child(_anvil)
	_hammer.size = Vector2(24, 80)
	_hammer.pivot_offset = Vector2(12, 76)
	_hammer.draw.connect(_draw_hammer)
	add_child(_hammer)
	_card_label.add_theme_font_size_override("font_size", 24)
	_card_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_card_old.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := VBoxContainer.new()
	box.add_child(_card_old)
	box.add_child(_card_label)
	_ok.text = tr("ui.show.ok")
	_ok.custom_minimum_size = Vector2(120, 48)
	_ok.pressed.connect(skip)
	box.add_child(_ok)
	_card.add_child(box)
	add_child(_card)
	_pillar.color = Color(UiPalette.GOLD, 0.0)
	_pillar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pillar)
	_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_portrait)
	_stars.alignment = BoxContainer.ALIGNMENT_CENTER
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.add_theme_constant_override("separation", 4)
	add_child(_stars)
	for label: Label in [_gain, _banner]:
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(label)
	_gain.add_theme_font_size_override("font_size", 20)
	_banner.add_theme_font_size_override("font_size", 28)
	_banner.add_theme_color_override("font_color", UiPalette.GOLD)
	_hide_all()
	hide()


## Forges a relic of `stat`; `bonus_text` is what it now gives ("ATQ +12 %"), `old_text` the value it
## replaces ("" for a new relic).
func play_forge(stat: String, bonus_text: String, old_text := "") -> void:
	_begin()
	_card_label.text = bonus_text
	_card_old.text = old_text
	_card_old.visible = old_text != ""
	_card_old.add_theme_color_override("font_color", UiPalette.TEXT_DIM)
	_anvil.show()
	_hammer.show()
	_place(_anvil, Vector2(0, 40))
	_hammer.position = _anvil.position + Vector2(ANVIL_SIZE.x / 2.0 - 12.0, -70.0)
	_hammer.rotation_degrees = 0.0
	_card.hide()
	if Motion.is_reduced():
		_show_card()
		return
	_tween = create_tween()
	for hit in HITS:
		_tween.tween_property(_hammer, "rotation_degrees", SWING_ANGLE, HIT_SECONDS * 0.6)
		_tween.tween_property(_hammer, "rotation_degrees", 12.0, HIT_SECONDS * 0.4) \
				.set_ease(Tween.EASE_IN)
		_tween.tween_callback(_on_hit.bind(hit))
	_tween.tween_callback(_show_card)


## A star gained: `stars` of `max_stars` now, `gain_text` what it adds ("PV, ATQ et DÉF +5 %").
## At the last star the max awakening show plays instead.
func play_awaken(monster_id: String, element_id: String, stars: int, max_stars: int,
		gain_text: String) -> void:
	_begin()
	var maxed := stars >= max_stars
	_portrait.show_monster(monster_id, element_id, true)
	_portrait.size = MonsterPortrait.LARGE
	_portrait.show()
	_place(_portrait, Vector2(0, -60))
	_fill_stars(stars, max_stars)
	_stars.show()
	_place(_stars, Vector2(0, 40), Vector2(size.x, 48))
	_gain.text = gain_text
	_gain.show()
	_place(_gain, Vector2(0, 90), Vector2(size.x, 28))
	if maxed:
		_banner.text = tr("ui.show.awaken_max")
		_banner.show()
		_place(_banner, Vector2(0, 130), Vector2(size.x, 40))
		_pillar.show()
		_pillar.size = Vector2(MonsterPortrait.LARGE.x, size.y)
		_pillar.position = Vector2((size.x - _pillar.size.x) / 2.0, 0.0)
	_audio.play_sfx(&"ultimate")
	_audio.vibrate(60 if maxed else 30)
	if Motion.is_reduced():
		_end_after(0.6)
		return
	Motion.sparkle(_portrait)
	Motion.pop_in(_stars)
	if stars > 0:
		# The new star pops and sparkles on its own once the row has its place.
		var gained: Control = _stars.get_child(stars - 1)
		_stars.sort_children.connect(func() -> void:
			Motion.pop_in(gained)
			Motion.sparkle(gained), CONNECT_ONE_SHOT)
	_tween = create_tween().set_parallel()
	_gain.modulate.a = 0.0
	_tween.tween_property(_gain, "modulate:a", 1.0, 0.3)
	_tween.tween_property(_gain, "position:y", _gain.position.y - 16.0, 0.8)
	if maxed:
		_pillar.color = Color(UiPalette.GOLD, 0.0)
		_tween.tween_property(_pillar, "color:a", 0.18, 0.8)
		_confetti(UiPalette.element(element_id))
	_tween.chain().tween_interval(MAX_SECONDS if maxed else STAR_SECONDS)
	_tween.chain().tween_callback(_finish)


## Ends the show now.
func skip() -> void:
	if _playing:
		_finish()


func is_playing() -> bool:
	return _playing


func get_card_text() -> String:
	return _card_label.text if _card.visible else ""


## The star icons shown, in order; [] when the show has none up.
func get_star_icons() -> Array[TextureRect]:
	var icons: Array[TextureRect] = []
	if _stars.visible:
		for child in _stars.get_children():
			icons.append(child)
	return icons


## How many of them are lit.
func get_filled_stars() -> int:
	return get_star_icons().filter(
			func(icon: TextureRect) -> bool: return icon.modulate == Color.WHITE).size()


func get_banner_text() -> String:
	return _banner.text if _banner.visible else ""


func _gui_input(event: InputEvent) -> void:
	if _playing and event is InputEventMouseButton and event.pressed:
		skip()
		accept_event()


func _begin() -> void:
	if _tween:
		_tween.kill()
	_hide_all()
	_playing = true
	show()
	move_to_front()


func _hide_all() -> void:
	for node: CanvasItem in [_anvil, _hammer, _card, _portrait, _stars, _gain, _banner, _pillar]:
		node.hide()
	for child in get_children():
		if child.has_meta(&"confetti"):
			child.queue_free()


func _fill_stars(stars: int, max_stars: int) -> void:
	for child in _stars.get_children():
		_stars.remove_child(child)
		child.queue_free()
	for i in max_stars:
		var icon := TextureRect.new()
		icon.texture = UiIcons.texture("currency_awakening_shards", 24)
		icon.custom_minimum_size = STAR_SIZE
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		icon.modulate = Color.WHITE if i < stars else EMPTY_TINT
		_stars.add_child(icon)


func _place(node: Control, offset: Vector2, node_size := Vector2.ZERO) -> void:
	if node_size != Vector2.ZERO:
		node.size = node_size
	node.position = (size - node.size) / 2.0 + offset


func _on_hit(hit: int) -> void:
	var last := hit == HITS - 1
	_audio.play_sfx(&"hit", 0.9 + 0.05 * hit)
	_audio.vibrate(25)
	Motion.sparkle(_anvil)
	var rest := _anvil.position
	var shake := create_tween()
	shake.tween_property(_anvil, "position:x", rest.x + SHAKE_PIXELS, 0.04)
	shake.tween_property(_anvil, "position:x", rest.x - SHAKE_PIXELS, 0.04)
	shake.tween_property(_anvil, "position:x", rest.x, 0.04)
	if last:
		_audio.play_sfx(&"capture")


func _show_card() -> void:
	_hammer.hide()
	_card.show()
	_card.reset_size()
	_place(_card, Vector2(0, -90))
	Motion.pop_in(_card)
	_end_after(CARD_SECONDS)


func _end_after(seconds: float) -> void:
	if _tween:
		_tween.kill()
	_tween = create_tween()
	_tween.tween_interval(seconds)
	_tween.tween_callback(_finish)


func _finish() -> void:
	if not _playing:
		return
	_playing = false
	if _tween:
		_tween.kill()
	_hide_all()
	hide()
	finished.emit()


## Squares in the element color falling over the portrait, no two at the same time.
func _confetti(tint: Color) -> void:
	for i in CONFETTI:
		var piece := ColorRect.new()
		piece.set_meta(&"confetti", true)
		piece.color = tint.lightened(0.15 * (i % 3))
		piece.size = Vector2(6, 6)
		piece.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(piece)
		var x := size.x * (i + 0.5) / CONFETTI
		piece.position = Vector2(x, -10.0)
		_tween.tween_property(piece, "position:y", size.y + 10.0, 1.6 + 0.04 * (i % 7)) \
				.set_delay(0.05 * (i % 8))


func _draw_anvil() -> void:
	var top := Rect2(0, 0, ANVIL_SIZE.x, 30)
	_anvil.draw_rect(top, UiPalette.MUTED)
	_anvil.draw_rect(Rect2(ANVIL_SIZE.x * 0.3, 30, ANVIL_SIZE.x * 0.4, 30), UiPalette.PANEL_LIGHT)
	_anvil.draw_rect(Rect2(ANVIL_SIZE.x * 0.15, 60, ANVIL_SIZE.x * 0.7, 30), UiPalette.PANEL)
	_anvil.draw_rect(top, UiPalette.OUTLINE, false, 2.0)


func _draw_hammer() -> void:
	_hammer.draw_rect(Rect2(8, 24, 8, 56), UiPalette.PRIMARY_EDGE)
	_hammer.draw_rect(Rect2(0, 0, 24, 26), UiPalette.TEXT_DIM)
	_hammer.draw_rect(Rect2(0, 0, 24, 26), UiPalette.OUTLINE, false, 2.0)
